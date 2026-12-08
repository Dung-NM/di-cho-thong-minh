import 'dart:io';

import 'package:http/http.dart' as http;

import 'support.dart';

/// Chỗ đường truyền bị đứt: trước khi tới máy chủ, hay sau khi máy chủ đã làm xong mà app chưa nghe được trả lời.
enum Cut { before, after }

Map<String, dynamic> shopItem(int id, int foodId, num quantity, int unitId, {Map<String, dynamic>? bought, int? to}) => {'id': id, 'assignedTo': to, 'foodId': foodId, 'quantity': quantity, 'unitId': unitId, 'version': 1, 'bought': bought};

Map<String, dynamic> boughtJson(num quantity, {String key = 'cua-minh', int? by, int? price, String? location = 'cool', String? expiresOn = '2026-12-30'}) => {'key': key, 'by': by, 'quantity': quantity, 'price': price, 'location': location, 'expiresOn': location == null ? null : expiresOn, 'estimated': location != null && expiresOn != null};

Map<String, dynamic> listJson(int id, String name, String status, List<Map<String, dynamic>> items, {String startsOn = '2026-12-27', String? endsOn}) => {'id': id, 'name': name, 'startsOn': startsOn, 'endsOn': endsOn ?? startsOn, 'status': status, 'items': items};

/// Danh sách đang mua có đủ kiểu: ba loại, một món đã mua.
Map<String, dynamic> weekendList() => listJson(1, 'Đi chợ cuối tuần', 'shopping', [
  shopItem(11, 10, 500, 1), shopItem(12, 9, 3, 6), shopItem(13, 1, 500, 1), shopItem(14, 4, 1.5, 2), //
  shopItem(15, 7, 10, 5, bought: boughtJson(12, price: 42000)),
]);

/// Máy chủ giả làm đúng luật của máy chủ thật ở phần đi chợ: cộng, trừ tủ, và mỗi mã lần gửi chỉ làm một lần.
class ShopServer extends FakeServer {
  ShopServer({List<Map<String, dynamic>>? lists, List<Map<String, dynamic>>? items, List<Map<String, dynamic>>? usual}) : lists = lists ?? [weekendList()], items = items ?? [], super() {
    this.usual = usual ?? [];
    on['GET /household/data'] = (_) => _reply();
    fallback = _handle;
  }

  final List<Map<String, dynamic>> lists;
  final List<Map<String, dynamic>> items;
  late final List<Map<String, dynamic>> usual;
  bool isOwner = true;
  String rev = 'so-1';
  final deleted = <Map<String, dynamic>>[];
  final sent = <Map<String, dynamic>>[];
  final _done = <String, Object?>{};
  int _next = 100;

  /// Đứt đúng một lần ở lần gửi tới.
  Cut? cut;

  http.Response _reply([Map<String, dynamic> more = const {}]) => jsonResponse({'data': {...fridgeJson(items: items, usual: usual, lists: lists, isOwner: isOwner, rev: rev), ...more}});

  Map<String, dynamic> list(int id) => lists.firstWhere((l) => l['id'] == id);
  List<Map<String, dynamic>> itemsOf(int listId) => (list(listId)['items'] as List).cast();

  /// Tổng một món trong tủ, tính theo đơn vị đang ghi.
  num total(int foodId) => items.where((i) => i['foodId'] == foodId).fold<num>(0, (n, i) => n + (i['quantity'] as num));

  Object? _once(String key, Object? Function() run) => _done.containsKey(key) ? _done[key] : _done[key] = run();

  http.Response? _handle(String key, Map<String, dynamic> body) {
    if (!key.contains('/household/lists') && !key.contains('/household/marks')) return null;
    final now = cut;
    cut = null;
    if (now == Cut.before) throw const SocketException('đứt trước');
    sent.add({'call': key, ...body});
    final reply = _run(key, body);
    if (now == Cut.after) throw const SocketException('đứt sau');
    return reply;
  }

  http.Response _run(String key, Map<String, dynamic> body) {
    final [method, path] = key.split(' ');
    if (path == '/household/marks') return _reply({'results': [for (final m in (body['marks'] as List).cast<Map<String, dynamic>>()) {'error': _mark(m)}]});
    final parts = path.split('/').skip(3).toList();
    if (parts.isEmpty) {
      final id = _once(body['requestId'] as String, () {
        lists.insert(0, listJson(++_next, body['name'] as String, 'draft', [], startsOn: body['startsOn'] as String, endsOn: body['endsOn'] as String));
        return _next;
      });
      return _reply({'listId': id});
    }
    final id = int.parse(parts[0]);
    switch ((method, parts.skip(1).firstOrNull)) {
      case ('DELETE', null):
        deleted.add(list(id));
        lists.removeWhere((l) => l['id'] == id);
      case ('POST', 'restore'):
        lists.insert(0, deleted.removeLast());
      case ('PUT', null):
        list(id)['name'] = body['name'];
      case ('PUT', 'status'):
        list(id)['status'] = body['status'];
      case ('POST', 'items'):
        _once(body['requestId'] as String, () {
          for (final l in (body['items'] as List).cast<Map<String, dynamic>>()) {
            itemsOf(id).add(shopItem(++_next, l['foodId'] as int, l['quantity'] as num, l['unitId'] as int));
          }
          return null;
        });
      case ('PUT', 'assign'):
        for (final l in (body['items'] as List).cast<Map<String, dynamic>>()) {
          itemsOf(id).firstWhere((i) => i['id'] == l['itemId'])['assignedTo'] = l['userId'];
        }
      case ('PUT', 'items'):
        final item = itemsOf(id).firstWhere((i) => i['id'] == int.parse(parts[2]));
        if (item['version'] != body['version']) return errorResponse(409, 'changed', 'Món này vừa được sửa ở máy khác.');
        item.addAll({'quantity': body['quantity'], 'unitId': body['unitId'], 'version': (item['version'] as int) + 1});
      case ('DELETE', 'items'):
        itemsOf(id).removeWhere((i) => i['id'] == int.parse(parts[2]));
    }
    return _reply();
  }

  Map<String, dynamic>? _mark(Map<String, dynamic> m) {
    final requestId = m['requestId'] as String;
    if (_done.containsKey(requestId)) return null;
    final from = lists.where((l) => (l['items'] as List).any((i) => (i as Map)['id'] == m['itemId'])).firstOrNull;
    if (from == null) return {'code': 'line_gone', 'message': 'Món này không còn trong danh sách'};
    if (from['status'] != 'shopping') return {'code': 'list_closed', 'message': 'Danh sách đã hoàn thành nên không sửa được nữa'};
    final item = (from['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == m['itemId']);
    final bought = item['bought'] as Map<String, dynamic>?;
    final mine = bought?['key'] == m['key'];
    if (!mine && bought != null && m['action'] != 'unbuy') return {'code': 'already_bought', 'message': 'Minh đã đánh dấu trước rồi, tủ chỉ cộng một lần'};
    _done[requestId] = null;
    if (m['action'] == 'unbuy') {
      if (!mine) return null;
      items.removeWhere((i) => i['shoppingItemId'] == item['id']);
      item['bought'] = null;
      return null;
    }
    items.removeWhere((i) => i['shoppingItemId'] == item['id']);
    items.add({...itemJson(++_next, item['foodId'] as int, m['quantity'] as num, item['unitId'] as int, location: m['location'] as String), 'expiresOn': m['expiresOn'], 'shoppingItemId': item['id']});
    item['bought'] = {for (final k in ['key', 'quantity', 'price', 'location', 'expiresOn', 'estimated']) k: m[k]};
    return null;
  }
}
