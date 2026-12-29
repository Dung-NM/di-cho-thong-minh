import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'catalog.dart';
import 'dates.dart';
import 'eating.dart';
import 'fridge.dart';
import 'local_store.dart';
import 'meals.dart';
import 'models.dart';
import 'plan_needs.dart';
import 'request_id.dart';
import 'shopping.dart';
import 'stats.dart';
import 'suggest.dart';
import 'text.dart';

/// Danh mục, tủ lạnh, danh sách mua và bữa ăn của nhà. Mỗi thay đổi xong, máy chủ gửi lại tất cả.
///
/// Đánh dấu đã mua thì khác: hiện ngay trên máy, xếp vào hàng chờ được lưu lại, rồi gửi khi có mạng (NFR-05).
class HomeStore extends ChangeNotifier {
  HomeStore(this._api, this._local, {required this.owner, this.onLeftHousehold, this.onOthersChanged});

  final ApiClient _api;
  final LocalStore _local;

  /// Dữ liệu lưu trên máy là của người nào, ở nhà nào. Không khớp thì bỏ.
  final String owner;

  /// Gọi khi máy chủ nói người này không còn trong gia đình.
  final VoidCallback? onLeftHousehold;

  /// Gọi khi người khác trong nhà vừa đổi gì đó, sau khi đã lấy dữ liệu mới.
  final VoidCallback? onOthersChanged;

  Fridge? fridge;
  List<ShoppingList> _saved = const [];

  /// Danh sách mua đã tính cả các việc còn chờ gửi.
  List<ShoppingList> lists = const [];

  /// Công thức của nhà, xếp theo tên.
  List<Recipe> recipes = const [];

  /// Công thức có sẵn. Cái đang ẩn chỉ còn ở đây vì nhà đã xếp vào kế hoạch.
  List<Recipe> library = const [];

  /// Mọi món chọn được, của nhà lẫn có sẵn, xếp theo tên.
  List<Recipe> dishes = const [];

  /// Mã các công thức người này yêu thích.
  Set<int> favourites = const {};

  /// Món nấu được từ tủ, hợp nhất đứng trước, theo mã công thức.
  Map<int, Suggestion> suggestions = const {};

  /// Ăn uống của từng người trong nhà, và những công thức có người không ăn được.
  List<Eater> eaters = const [];
  Map<int, List<Clash>> _clashes = const {};

  /// Mã của người đang dùng máy này, và người đó có phải chủ hộ không.
  int? myId;
  bool isOwner = false;

  /// "Bạn" hoặc tên người trong nhà; null khi người đó đã rời nhà.
  String? nameOf(int? userId) => userId == null ? null : userId == myId ? 'Bạn' : eaters.where((e) => e.userId == userId).firstOrNull?.name;

  /// Máy chủ đã bật gợi ý bằng AI chưa.
  bool hasAi = false;

  /// AI nào nhận dữ liệu khi hỏi gợi ý, để nói rõ cho người dùng.
  String aiName = 'AI';

  /// "Minh dị ứng tôm, cua, mực." Null là cả nhà ăn được món này.
  String? warningOf(int recipeId) => clashText(_clashes[recipeId] ?? const [], eaters, fridge!.catalog);
  bool isRisky(int recipeId) => (_clashes[recipeId] ?? const []).any((c) => c.isAllergy);

  /// Kế hoạch bữa ăn, xếp theo ngày rồi tới bữa. Công thức của mỗi bữa luôn có trong [recipes] hoặc [library].
  List<Meal> meals = const [];

  /// Lần gần nhất không tới được máy chủ; đồ đang hiện là đồ tải từ trước.
  String? error;

  /// Những việc đã đánh dấu nhưng máy chủ không nhận, giữ tới khi người dùng đọc xong.
  List<String> notices = const [];

  /// Việc chờ gửi, theo đúng thứ tự đã bấm.
  final _marks = <Mark>[];

  /// Số món có việc còn chờ gửi.
  int get waiting => {for (final m in _marks) m.itemId}.length;

  /// [_epoch] tăng khi một thay đổi được gửi đi và khi nó xong.
  int _reads = 0, _epoch = 0, _running = 0;
  bool _overlapped = false, _closed = false;

  ShoppingList? listOf(int id) => lists.where((l) => l.id == id).firstOrNull;
  Recipe? recipeOf(int id) => recipes.where((r) => r.id == id).firstOrNull ?? library.where((r) => r.id == id).firstOrNull;
  Meal? mealOf(int id) => meals.where((m) => m.id == id).firstOrNull;

  /// Số người của lần xếp gần nhất, để khỏi chỉnh lại mỗi lần.
  int get usualServings => meals.isEmpty ? kUsualServings : meals.reduce((a, b) => a.id > b.id ? a : b).servings;

  // ---------- Mở app ----------

  /// Hiện ngay đồ đã lưu trên máy rồi mới hỏi máy chủ.
  Future<void> start() async {
    final marks = await _read(Saved.marks), home = await _read(Saved.home);
    if (_closed) return;
    try {
      if (marks != null) {
        _marks.addAll([for (final m in (marks['marks'] as List).cast<Json>()) Mark.fromJson(m)]);
        notices = (marks['notices'] as List).cast<String>();
      }
      if (home != null) _take(home['data']);
    } on Object catch (e) {
      debugPrint('Bỏ dữ liệu cũ trên máy không đọc được: $e'); // ví dụ app đã đổi cách ghi
    }
    await refreshQuietly();
  }

  Future<Json?> _read(String name) async {
    try {
      final text = await _local.read(name);
      final json = text == null ? null : jsonDecode(text) as Json;
      return json?['owner'] == owner ? json : null;
    } on Object {
      return null;
    }
  }

  void _write(String name, Json json) {
    if (_closed || _api.token == null) return; // vừa đăng xuất: không để lại gì trên máy
    _local.write(name, jsonEncode({'owner': owner, ...json})).ignore();
  }

  // ---------- Lấy dữ liệu ----------

  /// Gửi hết việc đang chờ rồi lấy dữ liệu mới.
  Future<void> refresh() => _marks.isEmpty ? _load() : _flush();

  Future<void> refreshQuietly() => refresh().onError<ApiException>((_, _) {});

  /// Lượt tải mới nhất.
  Future<void>? _newest;

  Future<void> _load() => _newest = _ask();

  Future<void> _ask() async {
    final (epoch, turn) = (_epoch, ++_reads);
    // Có thay đổi gửi đi trong lúc chờ thì câu trả lời này có thể đã cũ.
    bool outdated() => _closed || epoch != _epoch || turn != _reads;
    try {
      final data = await _api.get('/household/data');
      if (!outdated()) return _receive(data);
    } on ApiException catch (e) {
      if (!outdated()) {
        _failed(e);
        rethrow;
      }
    }
    // Bị lượt sau thay thì chờ lượt đó, để ai gọi xong cũng có dữ liệu mới nhất.
    if (!_closed && turn != _reads) await _newest;
  }

  void _receive(Object? data) {
    if (_closed) return;
    _take(data);
    _write(Saved.home, {'data': data});
  }

  void _take(Object? data) {
    final j = data! as Json;
    fridge = Fridge.fromJson(j);
    _saved = [for (final l in (j['lists'] as List).cast<Json>()) ShoppingList.fromJson(l)];
    // Dữ liệu bản cũ của app lưu trên máy chưa có hai phần này.
    recipes = [for (final r in (j['recipes'] as List? ?? const []).cast<Json>()) Recipe.fromJson(r)]..sort((a, b) => plain(a.name).compareTo(plain(b.name)));
    library = [for (final r in (j['library'] as List? ?? const []).cast<Json>()) Recipe.fromJson(r, isShared: true)];
    dishes = [...recipes, for (final r in library) if (!r.hidden) r]..sort((a, b) => plain(a.name).compareTo(plain(b.name)));
    favourites = {...(j['favourites'] as List? ?? const []).cast<int>()};
    suggestions = {for (final s in (j['suggestions'] as List? ?? const []).cast<Json>()) s['recipeId'] as int: Suggestion.fromJson(s)};
    eaters = [for (final e in (j['eating'] as List? ?? const []).cast<Json>()) Eater.fromJson(e)];
    _clashes = {};
    for (final c in (j['conflicts'] as List? ?? const []).cast<Json>()) {
      (_clashes[c['recipeId'] as int] ??= []).add(Clash.fromJson(c));
    }
    hasAi = j['ai'] as bool? ?? false;
    aiName = j['aiName'] as String? ?? 'AI';
    final me = j['me'] as Json?;
    myId = me?['id'] as int?;
    isOwner = me?['isOwner'] as bool? ?? false;
    _rev = j['rev'] as String?;
    meals = [for (final m in (j['meals'] as List? ?? const []).cast<Json>()) Meal.fromJson(m)]
      ..sort((a, b) => [a.day.compareTo(b.day), a.time.index - b.time.index, a.id - b.id].firstWhere((n) => n != 0, orElse: () => 0));
    _online();
    _show();
  }

  void _show() {
    final last = {for (final m in _marks) m.itemId: m};
    lists = [for (final l in _saved) l.after(last)];
    notifyListeners();
  }

  // ---------- Người khác vừa đổi ----------

  /// Số lần thay đổi của dữ liệu đang có trên máy, do máy chủ đếm.
  String? _rev;

  /// Mỗi lần bật lại là một lượt mới, vòng chờ của lượt cũ tự dừng.
  int _watch = 0;

  static const _settle = Duration(milliseconds: 300), _pause = Duration(seconds: 5);

  /// Giữ một câu hỏi chờ sẵn ở máy chủ; người khác vừa đổi gì là lấy dữ liệu mới ngay.
  Future<void> watch() async {
    final turn = ++_watch;
    bool stopped() => _closed || turn != _watch || _api.token == null;
    while (!stopped()) {
      final asked = _rev;
      try {
        // Chưa có dữ liệu hoặc đang mất mạng thì đã có chỗ khác lo việc thử lại.
        if (asked == null || error != null) {
          await Future<void>.delayed(_pause);
          continue;
        }
        final data = (await _api.get('/household/changes', query: {'since': asked}, wait: const Duration(seconds: 40)))! as Json;
        // Đợi một nhịp: nếu chính máy này vừa đổi thì câu trả lời của lần đổi đó đã mang số mới.
        await Future<void>.delayed(_settle);
        if (stopped() || data['rev'] == _rev || data['rev'] == asked) continue;
        await refresh();
        if (!stopped()) onOthersChanged?.call();
      } on ApiException catch (e) {
        if (stopped()) return;
        if (e.code == 'no_household') return onLeftHousehold?.call();
        await Future<void>.delayed(_pause);
      }
    }
  }

  /// App vào nền thì thôi chờ cho đỡ tốn pin; mở lại thì [watch] tiếp.
  void stopWatching() => _watch++;

  // ---------- Mất mạng ----------

  static const _firstWait = Duration(seconds: 2), _longestWait = Duration(seconds: 30);
  Duration _wait = _firstWait;
  Timer? _retry;

  void _online() {
    error = null;
    _wait = _firstWait;
    _retry?.cancel();
  }

  void _failed(ApiException e) {
    if (e.code == 'no_household') return onLeftHousehold?.call();
    if (_closed || _api.token == null) return;
    error = e.message;
    notifyListeners();
    // Thử lại thưa dần: 2, 4, 8... tới 30 giây.
    _retry?.cancel();
    _retry = Timer(_wait, refreshQuietly);
    _wait = _wait * 2 > _longestWait ? _longestWait : _wait * 2;
  }

  // ---------- Thay đổi cần có mạng ----------

  /// Gửi một thay đổi, chưa hiện câu trả lời.
  Future<Json> _send(Future<Object?> Function() call) async {
    if (_running++ > 0) _overlapped = true;
    _epoch++;
    try {
      return (await call())! as Json;
    } finally {
      _epoch++;
      // Hai thay đổi chồng nhau thì không biết câu trả lời nào mới hơn: xong cả hai thì lấy lại.
      if (--_running == 0 && _overlapped) {
        _overlapped = false;
        scheduleMicrotask(() => _closed ? null : _load().ignore());
      }
    }
  }

  Future<Json> _change(Future<Object?> Function() call) async {
    try {
      final data = await _send(call);
      _receive(data);
      return data;
    } on ApiException catch (e) {
      if (e.code == 'no_household') onLeftHousehold?.call();
      // Bị từ chối thường vì người khác vừa đổi: lấy lại để thấy số mới.
      if (!e.offline && e.field == null) await _load().onError<ApiException>((_, _) {});
      rethrow;
    }
  }

  // Tủ lạnh. [requestId] giữ nguyên khi gửi lại, để mạng chập chờn không thành làm hai lần.

  Future<void> store(Map<int, Portion> picks, String requestId) => _change(
    () => _api.post('/household/fridge', {
      'requestId': requestId,
      'items': [for (final MapEntry(:key, :value) in picks.entries) {'foodId': key, 'quantity': value.quantity, 'unitId': value.unitId, 'location': value.place.name}],
    }),
  );

  Future<void> update(FridgeItem item, Portion portion, {required DateTime? expiresOn, required bool estimated}) => _change(
    () => _api.put('/household/fridge/${item.id}', {
      'version': item.version,
      'quantity': portion.quantity,
      'unitId': portion.unitId,
      'location': portion.place.name,
      'expiresOn': expiresOn == null ? null : formatDay(expiresOn),
      'estimated': estimated,
    }),
  );

  /// Trả về mã để hoàn tác.
  Future<int> takeOut(FridgeItem item, TakeOutReason reason, {double? quantity}) async =>
      (await _change(() => _api.post('/household/fridge/${item.id}/out', {'reason': reason.name, 'version': item.version, 'quantity': ?quantity})))['undoId'] as int;

  Future<void> undo(int undoId) => _change(() => _api.post('/household/fridge/undo/$undoId'));

  // Món đã nấu còn thừa.

  Future<void> updateLeftover(Leftover l, LeftoverDraft draft) => _change(() => _api.put('/household/leftovers/${l.id}', {'version': l.version, ...draft.toJson()}));

  /// Trả về mã để hoàn tác.
  Future<int> takeLeftover(Leftover l, TakeOutReason reason, int servings) async =>
      (await _change(() => _api.post('/household/leftovers/${l.id}/out', {'reason': reason.name, 'version': l.version, 'servings': servings})))['undoId'] as int;
  Future<void> undoLeftover(int undoId) => _change(() => _api.post('/household/leftovers/undo/$undoId'));

  /// BR-14: món riêng của nhà. Trùng tên với món đã có thì máy chủ trả về món đó.
  Future<({Food food, bool existed})> addFood(String name, int categoryId, int unitId) async {
    final data = (await _api.post('/household/foods', {'name': name, 'categoryId': categoryId, 'unitId': unitId}))! as Json;
    final food = Food.fromJson(data['food'] as Json);
    final foods = fridge!.catalog.foods;
    if (!foods.any((f) => f.id == food.id)) foods.add(food);
    if (!_closed) notifyListeners();
    return (food: food, existed: data['existed'] as bool);
  }

  // Danh sách mua.

  /// Trả về mã danh sách mới.
  Future<int> createList(String name, DateTime from, DateTime to, String requestId) async =>
      (await _change(() => _api.post('/household/lists', {'requestId': requestId, 'name': name, 'startsOn': formatDay(from), 'endsOn': formatDay(to)})))['listId'] as int;

  Future<void> renameList(int id, String name) => _change(() => _api.put('/household/lists/$id', {'name': name}));
  Future<void> deleteList(int id) => _change(() => _api.delete('/household/lists/$id'));
  Future<void> restoreList(int id) => _change(() => _api.post('/household/lists/$id/restore'));

  /// Đóng danh sách thì phải gửi xong các món đã đánh dấu trước, kẻo máy chủ không nhận nữa.
  Future<void> setStatus(int id, ListStatus status) async {
    if (_marks.isNotEmpty) await _flush();
    await _change(() => _api.put('/household/lists/$id/status', {'status': status.name}));
  }

  /// Chủ hộ giao món: mã dòng tới mã người mua, null là không giao ai.
  Future<void> assign(int listId, Map<int, int?> to) =>
      _change(() => _api.put('/household/lists/$listId/assign', {'items': [for (final MapEntry(:key, :value) in to.entries) {'itemId': key, 'userId': value}]}));

  Future<void> addToList(int id, List<({int foodId, double quantity, int unitId})> lines, String requestId) => _change(
    () => _api.post('/household/lists/$id/items', {
      'requestId': requestId,
      'items': [for (final l in lines) {'foodId': l.foodId, 'quantity': l.quantity, 'unitId': l.unitId}],
    }),
  );

  Future<void> updateLine(int listId, ShoppingItem item, double quantity, int unitId) =>
      _change(() => _api.put('/household/lists/$listId/items/${item.id}', {'version': item.version, 'quantity': quantity, 'unitId': unitId}));
  Future<void> removeLine(int listId, ShoppingItem item) => _change(() => _api.delete('/household/lists/$listId/items/${item.id}'));

  // Công thức và kế hoạch bữa ăn.

  /// [recipe] null là thêm mới. Trả về mã công thức.
  Future<int> saveRecipe(Recipe? recipe, RecipeDraft draft, RequestKey request) async {
    final body = draft.toJson();
    if (recipe == null) return (await _change(() => _api.post('/household/recipes', {'requestId': request.of(jsonEncode(body)), ...body})))['recipeId'] as int;
    await _change(() => _api.put('/household/recipes/${recipe.id}', {'version': recipe.version, ...body}));
    return recipe.id;
  }

  /// Các công thức trong một ngăn; phổ biến thì nhiều nhà nấu đứng trước.
  List<Recipe> dishesIn(RecipeShelf shelf) => switch (shelf) {
    RecipeShelf.all => dishes,
    RecipeShelf.fridge => [for (final id in suggestions.keys) ?recipeOf(id)],
    RecipeShelf.mine => recipes,
    RecipeShelf.shared => [for (final r in dishes) if (r.isShared) r],
    RecipeShelf.favourite => [for (final r in dishes) if (favourites.contains(r.id)) r],
    RecipeShelf.popular => [for (final r in dishes) if (r.homes > 0) r]..sort((a, b) => b.homes != a.homes ? b.homes - a.homes : plain(a.name).compareTo(plain(b.name))),
  };

  Future<void> setFavourite(int id, bool on) => _change(() => _api.put('/household/recipes/$id/favourite', {'favourite': on}));

  Future<void> deleteRecipe(int id) => _change(() => _api.delete('/household/recipes/$id'));
  Future<void> restoreRecipe(int id) => _change(() => _api.post('/household/recipes/$id/restore'));

  Future<void> addMeal({required DateTime day, required MealTime time, required int recipeId, required int servings, required String requestId}) =>
      _change(() => _api.post('/household/meals', {'requestId': requestId, 'date': formatDay(day), 'meal': time.name, 'recipeId': recipeId, 'servings': servings}));
  Future<void> updateMeal(Meal meal, {required DateTime day, required int servings}) =>
      _change(() => _api.put('/household/meals/${meal.id}', {'version': meal.version, 'date': formatDay(day), 'servings': servings}));
  Future<void> removeMeal(int id) => _change(() => _api.delete('/household/meals/$id'));

  /// Thực đơn gợi ý cho các bữa còn trống, chưa lưu gì. Null là mọi bữa đã có món.
  Future<List<MenuDish>?> suggestMenu({required DateTime from, required int days, required Set<MealTime> times, required int dishes, required int servings, Set<int>? eaters}) async {
    if (_marks.isNotEmpty) await _flush();
    final data = (await _api.post('/household/menu', {'eaters': ?eaters?.toList(), 'startsOn': formatDay(from), 'days': days, 'meals': [for (final t in times) t.name], 'dishes': dishes, 'servings': servings}))! as Json;
    return data['full'] as bool ? null : [for (final d in (data['dishes'] as List).cast<Json>()) MenuDish.fromJson(d)];
  }

  Future<void> saveEating(EatingDraft draft) => _change(() => _api.put('/household/eating', draft.toJson()));

  /// Món vừa đánh dấu mua mà chưa gửi thì gửi trước cho đủ số.
  Future<Stats> stats(StatsBy by) async {
    if (_marks.isNotEmpty) await _flush();
    return Stats.fromJson((await _api.get('/household/stats', query: {'by': by.name}))! as Json, by);
  }

  /// Hỏi "hôm nay nấu gì". AI có thể nghĩ khá lâu nên chờ lâu hơn các việc khác.
  Future<Ideas> askIdeas({required String wish, required int servings, Set<int>? eaters}) async {
    if (_marks.isNotEmpty) await _flush();
    final data = (await _api.post('/household/ideas', {'wish': wish, 'servings': servings, 'eaters': ?eaters?.toList()}, const Duration(seconds: 170)))! as Json;
    return (byAi: data['by'] == 'ai', reason: data['reason'] as String?, list: [for (final i in (data['ideas'] as List).cast<Json>()) Idea.fromJson(i)]);
  }

  /// Trả về số món đã xếp; món có sẵn trong đúng bữa đó thì máy chủ bỏ qua.
  Future<int> saveMenu(List<MenuDish> dishes, int servings, RequestKey request) async {
    final items = [for (final d in dishes) {'date': formatDay(d.day), 'meal': d.time.name, 'recipeId': d.recipeId}];
    return (await _change(() => _api.post('/household/menu/save', {'requestId': request.of('$servings $items'), 'servings': servings, 'items': items})))['added'] as int;
  }

  /// Nấu xong: trừ [lines] khỏi tủ, cất phần thừa. Trả về mã lần nấu để hoàn tác. Món đã đánh dấu mua mà chưa gửi thì gửi trước, kẻo tủ thiếu đồ.
  Future<int> cook({required int recipeId, Meal? meal, required int servings, required List<Ingredient> lines, LeftoverDraft? leftover, required RequestKey request}) async {
    if (_marks.isNotEmpty) await _flush();
    final body = {'mealId': ?meal?.id, 'recipeId': recipeId, 'servings': servings, 'items': [for (final l in lines) l.toJson()], 'leftover': ?leftover?.toJson()};
    return (await _change(() => _api.post('/household/cook', {'requestId': request.of(jsonEncode(body)), ...body})))['cookedId'] as int;
  }

  Future<void> undoCook(int cookedId) => _change(() => _api.post('/household/cook/$cookedId/undo'));

  /// Đồ cần mua cho các bữa từ [from] đến [to]. Món đã đánh dấu mua mà chưa gửi thì gửi trước, kẻo tính thiếu đồ trong tủ.
  Future<PlanNeeds> planNeeds(DateTime from, DateTime to) async {
    if (_marks.isNotEmpty) await _flush();
    final data = await _change(() => _api.post('/household/plan/needs', {'startsOn': formatDay(from), 'endsOn': formatDay(to)}));
    return PlanNeeds.fromJson(data['needs'] as Json);
  }

  /// Trả về mã danh sách nháp vừa lưu.
  Future<int> savePlanList(PlanNeeds needs, String name, List<({int foodId, double quantity, int unitId})> lines, String requestId) async =>
      (await _change(
        () => _api.post('/household/plan/list', {
          'requestId': requestId,
          'name': name,
          'startsOn': formatDay(needs.startsOn),
          'endsOn': formatDay(needs.endsOn),
          'stamp': needs.stamp,
          'items': [for (final l in lines) {'foodId': l.foodId, 'quantity': l.quantity, 'unitId': l.unitId}],
        }),
      ))['listId'] as int;

  // ---------- Đánh dấu đã mua: không cần mạng ----------

  /// Lần mua điền sẵn: đủ số cần mua, cất chỗ lần trước, hạn gợi ý theo chỗ đó.
  Purchase usualPurchase(ShoppingItem item, DateTime today) {
    final f = fridge!, food = f.catalog.foodOf(item.foodId), place = f.startOf(food).place;
    final expiresOn = estimateExpiry(f.catalog.shelfLifeOf(food), place, today);
    return Purchase(quantity: item.quantity, place: place, expiresOn: expiresOn, estimated: expiresOn != null);
  }

  void buy(ShoppingItem item, Purchase purchase, DateTime today) => _mark(MarkAction.buy, item, newRequestId(), purchase, today);
  void editPurchase(ShoppingItem item, Purchase purchase, DateTime today) => _mark(MarkAction.edit, item, item.markKey!, purchase, today);
  void unbuy(ShoppingItem item, DateTime today) => _mark(MarkAction.unbuy, item, item.markKey!, null, today);

  void _mark(MarkAction action, ShoppingItem item, String key, Purchase? purchase, DateTime today) {
    _marks.add(Mark(action: action, requestId: newRequestId(), key: key, itemId: item.id, name: fridge!.catalog.foodOf(item.foodId).name, day: today, purchase: purchase));
    _saveMarks();
    _show();
    _flush().ignore();
  }

  void _saveMarks() => _write(Saved.marks, {'marks': [for (final m in _marks) m.toJson()], 'notices': notices});

  void clearNotices() {
    notices = const [];
    _saveMarks();
    notifyListeners();
  }

  static const _batch = 50;
  Future<void>? _flushing;

  /// Mỗi lúc chỉ gửi một loạt. Không nhận được trả lời thì giữ nguyên hàng chờ để gửi lại đúng loạt đó.
  Future<void> _flush() => _flushing ??= _sendMarks().whenComplete(() => _flushing = null);

  Future<void> _sendMarks() async {
    try {
      while (_marks.isNotEmpty && !_closed) {
        final sent = _marks.take(_batch).toList();
        final data = await _send(() => _api.post('/household/marks', {'marks': [for (final m in sent) m.toJson()]}));
        if (_closed) return;
        final results = (data['results'] as List).cast<Json>();
        _marks.removeRange(0, sent.length);
        _note(sent, results);
        _saveMarks();
        _receive(data);
      }
    } on ApiException catch (e) {
      _failed(e);
      rethrow;
    }
  }

  void _note(List<Mark> sent, List<Json> results) {
    final refused = <String>{}; // lần đánh dấu không được nhận thì các việc sau của nó cũng vậy, chỉ báo một lần
    for (final (i, m) in sent.indexed) {
      final e = results[i]['error'] as Json?;
      if (e == null || !refused.add(m.key)) continue;
      if (m.action == MarkAction.buy && [...sent.skip(i), ..._marks].any((x) => x.key == m.key && x.action == MarkAction.unbuy)) continue; // tự bỏ đánh dấu rồi
      final lost = m.action == MarkAction.buy && e['code'] != 'already_bought';
      final text = '${m.name}: ${e['message']}.${lost ? ' Nếu đã mua thì bạn cất món này vào tủ nhé.' : ''}';
      if (!notices.contains(text)) notices = [...notices, text];
    }
  }

  @override
  void dispose() {
    _closed = true;
    _retry?.cancel();
    super.dispose();
  }
}
