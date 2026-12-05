import 'catalog.dart';
import 'meals.dart';
import 'models.dart';
import 'text.dart';

/// Nhóm thức ăn gây dị ứng. [name] là giá trị máy chủ dùng (backend/src/rules/diets.js).
enum Allergen {
  shellfish('Tôm, cua, mực'),
  fish('Cá, nước mắm'),
  egg('Trứng'),
  milk('Sữa'),
  soy('Đậu nành'),
  peanut('Lạc'),
  sesame('Vừng'),
  wheat('Lúa mì');

  const Allergen(this.label);

  final String label;
}

enum Diet {
  vegetarian('vegetarian', 'Ăn chay'),
  vegan('vegan', 'Chay không trứng sữa'),
  noBeef('no_beef', 'Không thịt bò'),
  noPork('no_pork', 'Không thịt heo');

  const Diet(this.code, this.label);

  final String code, label;

  static Diet? of(Object? code) => values.where((d) => d.code == code).firstOrNull;
}

/// Ăn uống của một người trong nhà.
class Eater {
  Eater.fromJson(Json j)
    : userId = j['userId'] as int,
      name = j['name'] as String,
      allergies = {for (final a in (j['allergies'] as List).cast<String>()) Allergen.values.byName(a)},
      diet = Diet.of(j['diet']),
      avoid = {...(j['avoid'] as List).cast<int>()},
      taste = j['taste'] as String;

  final int userId;
  final String name;
  final Set<Allergen> allergies;
  final Diet? diet;

  /// Mã những món không ăn.
  final Set<int> avoid;
  final String taste;

  bool get hasRules => allergies.isNotEmpty || diet != null || avoid.isNotEmpty;

  /// "Dị ứng tôm, cua, mực · Ăn chay · Không ăn hành tây".
  String? summary(Catalog catalog) {
    final foods = [for (final id in avoid) midSentence(catalog.foodOf(id).name)];
    final parts = [
      if (allergies.isNotEmpty) 'Dị ứng ${[for (final a in allergies) midSentence(a.label)].join(', ')}',
      ?diet?.label,
      if (foods.isNotEmpty) 'Không ăn ${foods.take(3).join(', ')}${foods.length > 3 ? ' và ${foods.length - 3} món nữa' : ''}',
      if (taste.isNotEmpty) taste,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

/// Phần một người tự ghi được.
typedef EatingDraft = ({Set<Allergen> allergies, Diet? diet, Set<int> avoid, String taste});

extension EatingDraftJson on EatingDraft {
  Json toJson() => {'allergies': [for (final a in allergies) a.name], 'diet': diet?.code, 'avoid': [...avoid], 'taste': taste};
}

/// Một công thức có thứ mà một người trong nhà không ăn được.
class Clash {
  Clash.fromJson(Json j) : recipeId = j['recipeId'] as int, userId = j['userId'] as int, isAllergy = j['kind'] == 'allergy', _kind = j['kind'] as String, _what = j['what'] as Object;

  final int recipeId, userId;
  final bool isAllergy;
  final String _kind;
  final Object _what;

  String text(Catalog catalog) => switch (_kind) {
    'allergy' => 'dị ứng ${midSentence(Allergen.values.byName(_what as String).label)}',
    'diet' => midSentence(Diet.of(_what)!.label),
    _ => 'không ăn ${midSentence(catalog.foodOf(_what as int).name)}',
  };
}

/// "Minh dị ứng tôm, cua, mực. Lan không ăn hành tây." Null là cả nhà ăn được.
String? clashText(List<Clash> clashes, List<Eater> eaters, Catalog catalog) {
  if (clashes.isEmpty) return null;
  return [
    for (final e in eaters)
      if ([for (final c in clashes) if (c.userId == e.userId) c.text(catalog)] case final list when list.isNotEmpty) '${e.name} ${list.join(', ')}.',
  ].join(' ');
}

/// Một món gợi ý: công thức nhà đã có, hoặc món mới chưa lưu.
class Idea {
  Idea.fromJson(Json j)
    : why = j['why'] as String,
      recipeId = j['recipeId'] as int?,
      dish = j['dish'] == null ? null : Recipe.fromJson({...j['dish'] as Json, 'id': 0, 'version': 0});

  /// Vì sao hợp với nhà mình, trống nếu app xếp theo luật.
  final String why;
  final int? recipeId;
  final Recipe? dish;
}

/// [byAi] sai thì [reason] là lý do: off, limit, failed.
typedef Ideas = ({bool byAi, String? reason, List<Idea> list});
