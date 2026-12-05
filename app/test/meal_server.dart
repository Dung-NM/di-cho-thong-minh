import 'dart:io';

import 'package:http/http.dart' as http;

import 'support.dart';

Map<String, dynamic> recipeJson(int id, String name, List<(int, num, int)> ingredients, {int servings = 4, String steps = '', int version = 1}) => {
  'id': id, 'name': name, 'servings': servings, 'steps': steps, 'version': version, //
  'ingredients': [for (final (food, quantity, unit) in ingredients) {'foodId': food, 'quantity': quantity, 'unitId': unit}],
};

Map<String, dynamic> mealJson(int id, String date, String meal, int recipeId, {int servings = 4, int version = 1}) => {'id': id, 'date': date, 'meal': meal, 'recipeId': recipeId, 'servings': servings, 'version': version};

/// Công thức có sẵn cho mọi nhà.
Map<String, dynamic> sharedJson(int id, String name, List<(int, num, int)> ingredients, {String kind = 'main', int homes = 0, bool hidden = false, bool inUse = false, int servings = 4, String steps = 'Nấu chín.'}) =>
    {...recipeJson(id, name, ingredients, servings: servings, steps: steps), 'kind': kind, 'homes': homes, 'hidden': hidden, 'inUse': inUse};

List<Map<String, dynamic>> someLibrary() => [
  sharedJson(501, 'Phở bò', [(1, 400, 1), (9, 1, 6)], kind: 'onebowl', homes: 3, inUse: true, steps: 'Ninh xương lấy nước dùng.\nTrụng bánh phở.\nXếp thịt bò, chan nước dùng đang sôi.'),
  sharedJson(502, 'Gà kho gừng', [(4, 1, 2), (9, 1, 6)], homes: 1),
  sharedJson(503, 'Canh trứng cà chua', [(7, 2, 5), (10, 250, 1)], kind: 'soup'),
];

/// Các món trong bản thiết kế, theo danh mục rút gọn của kiểm thử.
List<Map<String, dynamic>> homeRecipes() => [
  recipeJson(1, 'Canh chua cá lóc', [(6, 800, 1), (10, 200, 1)], steps: 'Làm sạch cá, cắt khúc, ướp muối 10 phút.\nNấu me với nước, lọc lấy nước chua.\nCho cá vào nấu chín, thêm dứa và cà chua.\nNêm vừa ăn, rắc hành lá rồi tắt bếp.'),
  recipeJson(2, 'Thịt bò xào hành tây', [(1, 500, 1), (9, 2, 6)], steps: 'Thái bò lát mỏng, ướp tỏi và nước mắm 15 phút.\nXào bò lửa lớn 2 phút, trút ra đĩa.\nXào hành tây vừa chín, cho bò vào đảo nhanh.'),
  recipeJson(3, 'Trứng chiên cà chua', [(7, 4, 5), (10, 150, 1)], servings: 2),
  recipeJson(4, 'Ba chỉ rang', [(2, 400, 1)]),
];

Map<String, dynamic> suggestJson(int recipeId, {List<int> missing = const [], List<int> spices = const [], List<int> expiring = const []}) => {'recipeId': recipeId, 'missing': missing, 'spices': spices, 'expiring': expiring};

Map<String, dynamic> ideaJson(int recipeId, [String why = '']) => {'recipeId': recipeId, 'dish': null, 'why': why};

/// Món AI mới soạn, chưa có trong nhà.
Map<String, dynamic> newDishJson() => {
  'recipeId': null, 'why': 'Dùng hết thịt bò sắp hết hạn, vị chua nhẹ như bạn muốn.', //
  'dish': {
    'name': 'Bò hầm cà chua', 'kind': 'main', 'servings': 4, 'steps': 'Thái thịt bò miếng vừa ăn, ướp muối 10 phút.\nXào cà chua cho mềm rồi cho thịt vào đảo săn.\nĐổ nước ngập thịt, hầm nhỏ lửa 40 phút.',
    'ingredients': [{'foodId': 1, 'quantity': 200, 'unitId': 1}, {'foodId': 10, 'quantity': 300, 'unitId': 1}],
  },
};

Map<String, dynamic> dishJson(String date, String meal, int recipeId, [List<int> others = const []]) => {'date': date, 'meal': meal, 'recipeId': recipeId, 'others': others};

Map<String, dynamic> needJson(int foodId, int unitId, {required num need, num have = 0, required num buy, num? full, num? stock, num late = 0, List<(num, int)> other = const [], bool check = false}) => {
  'foodId': foodId, 'unitId': unitId, 'need': need, 'have': have, 'buy': buy, 'full': full ?? need, 'stock': stock ?? have, 'late': late, 'check': check, //
  'other': [for (final (quantity, unit) in other) {'quantity': quantity, 'unitId': unit}],
};

Map<String, dynamic> needsJson(List<Map<String, dynamic>> rows, {int? meals, int earlier = 0, String stamp = 'lan-1'}) => {'startsOn': '2026-12-27', 'endsOn': '2027-01-02', 'meals': meals ?? (rows.isEmpty ? 0 : 4), 'earlier': earlier, 'stamp': stamp, 'rows': rows};

/// Đủ các kiểu dòng: khác đơn vị, thiếu, hết hạn trước ngày nấu, nhà không có, nhà đã đủ.
Map<String, dynamic> weekNeeds() => needsJson([
  needJson(10, 1, need: 300, buy: 300, other: [(2, 5)], check: true),
  needJson(1, 1, need: 750, have: 200, buy: 550), needJson(6, 1, need: 1600, have: 800, buy: 800, late: 300), needJson(2, 1, need: 400, buy: 400, late: 750), needJson(7, 5, need: 1.5, buy: 2, full: 2), //
  needJson(9, 6, need: 3, have: 3, buy: 0, full: 3, stock: 6), needJson(8, 8, need: 1, have: 1, buy: 0, full: 1),
]);

List<Map<String, dynamic>> weekMeals() => [
  mealJson(1, '2026-12-27', 'dinner', 1),
  mealJson(2, '2026-12-28', 'lunch', 3, servings: 2),
  mealJson(3, '2026-12-28', 'dinner', 2, servings: 6),
  mealJson(4, '2026-12-30', 'dinner', 1),
];

/// Máy chủ giả làm đúng luật của máy chủ thật ở phần bữa ăn.
class MealServer extends FakeServer {
  MealServer({List<Map<String, dynamic>>? recipes, List<Map<String, dynamic>>? meals, List<Map<String, dynamic>>? items, Map<String, dynamic>? catalog, this.library = const [], List<Map<String, dynamic>>? leftovers, this.suggestions = const []})
    : recipes = recipes ?? homeRecipes(), meals = meals ?? weekMeals(), items = items ?? [], catalog = catalog ?? catalogJson(), leftovers = leftovers ?? [], super() {
    on['GET /household/data'] = (_) => _reply();
    fallback = _handle;
  }

  final List<Map<String, dynamic>> recipes, meals, items, library, leftovers, suggestions;

  /// Thực đơn máy chủ sẽ gợi ý; null là mọi bữa đã có món.
  List<Map<String, dynamic>>? menu = const [];
  Eating eating = (eaters: const [], conflicts: const [], ai: false);

  /// Trả lời cho "Hôm nay nấu gì".
  Map<String, dynamic> ideas = {'by': 'rules', 'reason': 'off', 'ideas': <Object>[]};
  final favourites = <int>[];
  final Map<String, dynamic> catalog;
  final sent = <Map<String, dynamic>>[];
  final _deleted = <Map<String, dynamic>>[];
  final _done = <String, int>{};
  int _next = 100;

  /// Danh sách mua, và kết quả tính từ kế hoạch mà máy chủ thật đã trả cho tình huống đang thử.
  final lists = <Map<String, dynamic>>[];
  Map<String, dynamic> needs = needsJson([]);

  /// Lần gửi tới làm xong nhưng app không nghe được trả lời.
  bool dropNext = false;

  http.Response _reply([Map<String, dynamic> more = const {}]) {
    final alive = {for (final r in [...recipes, ...library]) r['id']};
    return jsonResponse({'data': {...fridgeJson(items: items, lists: lists, recipes: recipes, meals: [for (final m in meals) if (alive.contains(m['recipeId'])) m], catalog: catalog, library: library, favourites: favourites, leftovers: leftovers, suggestions: suggestions, eating: eating), ...more}});
  }

  Map<String, dynamic>? _find(List<Map<String, dynamic>> rows, int id) => rows.where((r) => r['id'] == id).firstOrNull;

  http.Response? _handle(String key, Map<String, dynamic> body) {
    if (key == 'POST /household/foods') {
      final food = {'id': ++_next, 'name': body['name'], 'art': null, 'categoryId': body['categoryId'], 'unitId': body['unitId'], 'location': 'cool', 'isPrivate': true, 'hidden': false, 'inUse': false, 'own': null, 'conversions': <Object>[]};
      (catalog['foods'] as List).add(food);
      return jsonResponse({'data': {'food': food, 'existed': false}}, 201);
    }
    if (key.contains('/household/cook') || key.contains('/household/leftovers') || key.contains('/household/fridge')) {
      sent.add({'call': key, ...body});
      return _reply({'cookedId': 900, 'undoId': 901});
    }
    if (key == 'PUT /household/eating') {
      sent.add({'call': key, ...body});
      eating = (eaters: [eaterJson(1, 'Lan', allergies: (body['allergies'] as List).cast(), diet: body['diet'] as String?, avoid: (body['avoid'] as List).cast(), taste: body['taste'] as String), eaterJson(2, 'Minh')], conflicts: eating.conflicts, ai: eating.ai);
      return _reply();
    }
    if (key == 'POST /household/ideas') {
      sent.add({'call': key, ...body});
      return jsonResponse({'data': ideas});
    }
    if (key.startsWith('POST /household/menu')) {
      sent.add({'call': key, ...body});
      if (key.endsWith('/save')) return _reply({'added': (body['items'] as List).length});
      return jsonResponse({'data': {'full': menu == null, 'dishes': menu ?? <Object>[]}});
    }
    if (key == 'POST /household/lists') {
      sent.add({'call': key, ...body});
      lists.add({'id': 700, 'name': body['name'], 'startsOn': body['startsOn'], 'endsOn': body['endsOn'], 'status': 'draft', 'fromPlan': false, 'items': <Map<String, dynamic>>[]});
      return _reply({'listId': 700});
    }
    if (key.startsWith('POST /household/lists/')) {
      sent.add({'call': key, ...body});
      return _reply();
    }
    if (!key.contains('/household/recipes') && !key.contains('/household/meals') && !key.contains('/household/plan')) return null;
    sent.add({'call': key, ...body});
    final reply = key.contains('/plan') ? _plan(key, body) : _run(key, body);
    if (dropNext) {
      dropNext = false;
      throw const SocketException('đứt sau');
    }
    return reply;
  }

  http.Response _plan(String key, Map<String, dynamic> body) {
    if (key.endsWith('needs')) return _reply({'needs': {...needs, 'startsOn': body['startsOn'], 'endsOn': body['endsOn']}});
    final again = _done[body['requestId']];
    if (again != null) return _reply({'listId': again});
    if (body['stamp'] != needs['stamp']) return errorResponse(409, 'plan_changed', 'Tủ hoặc kế hoạch vừa thay đổi nên app đã tính lại. Bạn xem lại rồi lưu nhé.');
    final id = _done[body['requestId'] as String] = ++_next;
    lists.insert(0, {
      'id': id, 'name': body['name'], 'startsOn': body['startsOn'], 'endsOn': body['endsOn'], 'status': 'draft', 'fromPlan': true, //
      'items': [for (final i in (body['items'] as List).cast<Map<String, dynamic>>()) {...i, 'id': ++_next, 'version': 1, 'bought': null}],
    });
    return _reply({'listId': id});
  }

  http.Response _run(String key, Map<String, dynamic> body) {
    final [method, path] = key.split(' ');
    final [_, _, kind, ...rest] = path.split('/');
    final id = rest.isEmpty ? 0 : int.parse(rest.first);
    final again = _done[body['requestId']];
    if (path.endsWith('/favourite')) {
      (body['favourite'] as bool) ? favourites.insert(0, id) : favourites.remove(id);
      return _reply();
    }
    if (kind == 'recipes') {
      if (again != null) return _reply({'recipeId': again});
      final old = _find(recipes, id);
      if (method == 'DELETE') {
        if (old != null) _deleted.add(old);
        recipes.remove(old);
        return _reply();
      }
      if (rest.length > 1) {
        recipes.add(_deleted.removeLast());
        return _reply();
      }
      if (recipes.any((r) => r['id'] != id && (r['name'] as String).toLowerCase() == (body['name'] as String).trim().toLowerCase())) return errorResponse(409, 'duplicate', 'Nhà mình đã có công thức “${body['name']}”', field: 'name');
      final hidden = {for (final f in (catalog['foods'] as List).cast<Map<String, dynamic>>()) if (f['hidden'] as bool) f['id']};
      if (method == 'POST' && (body['ingredients'] as List).any((i) => hidden.contains((i as Map)['foodId']))) return errorResponse(409, 'food_gone', 'Có món không còn trong danh mục. Bạn xem lại rồi lưu tiếp nhé.');
      final content = {for (final k in ['name', 'servings', 'steps', 'kind', 'ingredients']) k: body[k]};
      if (method == 'POST') {
        recipes.add({'id': ++_next, ...content, 'version': 1});
        _done[body['requestId'] as String] = _next;
        return _reply({'recipeId': _next});
      }
      if (old == null) return errorResponse(404, 'recipe_gone', 'Công thức này không còn nữa, có người vừa xóa rồi');
      if (old['version'] != body['version']) return errorResponse(409, 'changed', 'Công thức này vừa được sửa ở máy khác');
      old.addAll({...content, 'version': (old['version'] as int) + 1});
      return _reply();
    }
    if (again != null) return _reply();
    final old = _find(meals, id);
    if (method == 'DELETE') {
      meals.remove(old);
      return _reply();
    }
    if (method == 'PUT' && old == null) return errorResponse(404, 'meal_gone', 'Món này không còn trong kế hoạch, có người vừa bỏ ra rồi');
    if (method == 'PUT' && old!['version'] != body['version']) return errorResponse(409, 'changed', 'Bữa này vừa được đổi ở máy khác. Đây là kế hoạch mới, bạn xem lại nhé.');
    final now = {...?old, ...body}..removeWhere((k, _) => k == 'requestId');
    if (meals.any((m) => m['id'] != id && m['date'] == now['date'] && m['meal'] == now['meal'] && m['recipeId'] == now['recipeId'])) return errorResponse(409, 'meal_exists', 'Món này đã có trong bữa đó rồi');
    if (method == 'PUT') {
      old!.addAll({'date': body['date'], 'servings': body['servings'], 'version': (old['version'] as int) + 1});
    } else {
      meals.add({...now, 'id': ++_next, 'version': 1});
      _done[body['requestId'] as String] = _next;
    }
    return _reply();
  }
}
