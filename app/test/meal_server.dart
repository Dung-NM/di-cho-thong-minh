import 'dart:io';

import 'package:http/http.dart' as http;

import 'support.dart';

Map<String, dynamic> recipeJson(int id, String name, List<(int, num, int)> ingredients, {int servings = 4, String steps = '', int version = 1}) => {
  'id': id, 'name': name, 'servings': servings, 'steps': steps, 'version': version, //
  'ingredients': [for (final (food, quantity, unit) in ingredients) {'foodId': food, 'quantity': quantity, 'unitId': unit}],
};

Map<String, dynamic> mealJson(int id, String date, String meal, int recipeId, {int servings = 4, int version = 1}) => {'id': id, 'date': date, 'meal': meal, 'recipeId': recipeId, 'servings': servings, 'version': version};

/// Các món trong bản thiết kế, theo danh mục rút gọn của kiểm thử.
List<Map<String, dynamic>> homeRecipes() => [
  recipeJson(1, 'Canh chua cá lóc', [(6, 800, 1), (10, 200, 1)], steps: 'Làm sạch cá, cắt khúc, ướp muối 10 phút.\nNấu me với nước, lọc lấy nước chua.\nCho cá vào nấu chín, thêm dứa và cà chua.\nNêm vừa ăn, rắc hành lá rồi tắt bếp.'),
  recipeJson(2, 'Thịt bò xào hành tây', [(1, 500, 1), (9, 2, 6)], steps: 'Thái bò lát mỏng, ướp tỏi và nước mắm 15 phút.\nXào bò lửa lớn 2 phút, trút ra đĩa.\nXào hành tây vừa chín, cho bò vào đảo nhanh.'),
  recipeJson(3, 'Trứng chiên cà chua', [(7, 4, 5), (10, 150, 1)], servings: 2),
  recipeJson(4, 'Ba chỉ rang', [(2, 400, 1)]),
];

List<Map<String, dynamic>> weekMeals() => [
  mealJson(1, '2026-12-27', 'dinner', 1),
  mealJson(2, '2026-12-28', 'lunch', 3, servings: 2),
  mealJson(3, '2026-12-28', 'dinner', 2, servings: 6),
  mealJson(4, '2026-12-30', 'dinner', 1),
];

/// Máy chủ giả làm đúng luật của máy chủ thật ở phần bữa ăn.
class MealServer extends FakeServer {
  MealServer({List<Map<String, dynamic>>? recipes, List<Map<String, dynamic>>? meals, List<Map<String, dynamic>>? items, Map<String, dynamic>? catalog})
    : recipes = recipes ?? homeRecipes(), meals = meals ?? weekMeals(), items = items ?? [], catalog = catalog ?? catalogJson(), super() {
    on['GET /household/data'] = (_) => _reply();
    fallback = _handle;
  }

  final List<Map<String, dynamic>> recipes, meals, items;
  final Map<String, dynamic> catalog;
  final sent = <Map<String, dynamic>>[];
  final _deleted = <Map<String, dynamic>>[];
  final _done = <String, int>{};
  int _next = 100;

  /// Lần gửi tới làm xong nhưng app không nghe được trả lời.
  bool dropNext = false;

  http.Response _reply([Map<String, dynamic> more = const {}]) {
    final alive = {for (final r in recipes) r['id']};
    return jsonResponse({'data': {...fridgeJson(items: items, recipes: recipes, meals: [for (final m in meals) if (alive.contains(m['recipeId'])) m], catalog: catalog), ...more}});
  }

  Map<String, dynamic>? _find(List<Map<String, dynamic>> rows, int id) => rows.where((r) => r['id'] == id).firstOrNull;

  http.Response? _handle(String key, Map<String, dynamic> body) {
    if (key == 'POST /household/foods') {
      final food = {'id': ++_next, 'name': body['name'], 'art': null, 'categoryId': body['categoryId'], 'unitId': body['unitId'], 'location': 'cool', 'isPrivate': true, 'hidden': false, 'inUse': false, 'own': null, 'conversions': <Object>[]};
      (catalog['foods'] as List).add(food);
      return jsonResponse({'data': {'food': food, 'existed': false}}, 201);
    }
    if (!key.contains('/household/recipes') && !key.contains('/household/meals')) return null;
    sent.add({'call': key, ...body});
    final reply = _run(key, body);
    if (dropNext) {
      dropNext = false;
      throw const SocketException('đứt sau');
    }
    return reply;
  }

  http.Response _run(String key, Map<String, dynamic> body) {
    final [method, path] = key.split(' ');
    final [_, _, kind, ...rest] = path.split('/');
    final id = rest.isEmpty ? 0 : int.parse(rest.first);
    final again = _done[body['requestId']];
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
      final content = {for (final k in ['name', 'servings', 'steps', 'ingredients']) k: body[k]};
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
