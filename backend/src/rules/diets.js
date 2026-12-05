// Món này có hợp với người ăn không: dị ứng, chế độ ăn, món không ăn.
// Danh mục không ghi thành phần nên phải nhận ra qua tên. Không chắc thì coi là có, vì ăn nhầm thứ gây dị ứng nguy hiểm hơn bỏ lỡ một món.
//
// eater = { userId, allergies: [nhóm], diet, avoid: [foodId] }

/** Nhóm thức ăn và những chữ cho biết có nhóm đó. */
const WORDS = {
  beef: ['bò', 'bê', 'nạm', 'bắp bò'],
  pork: ['heo', 'lợn', 'ba chỉ', 'ba rọi', 'sườn', 'giò', 'chả', 'nem', 'lạp xưởng', 'xúc xích', 'giăm bông', 'thịt nguội', 'mỡ', 'tóp mỡ'],
  meat: ['thịt', 'gà', 'vịt', 'ngan', 'ngỗng', 'chim', 'cút', 'dê', 'cừu', 'thỏ', 'ếch', 'pa tê', 'hạt nêm'],
  fish: ['cá', 'mắm', 'lươn', 'hải sản', 'surimi'],
  shellfish: ['tôm', 'tép', 'cua', 'ghẹ', 'mực', 'bạch tuộc', 'nghêu', 'ngao', 'sò', 'ốc', 'hến', 'hàu', 'trai', 'bề bề', 'dầu hào', 'hải sản'],
  egg: ['trứng', 'mayonnaise', 'mayo', 'sốt mai'],
  milk: ['sữa', 'phô mai', 'bơ', 'váng sữa', 'kem tươi', 'kem béo'],
  soy: ['đậu phụ', 'đậu hũ', 'tàu hũ', 'đậu nành', 'đậu tương', 'nước tương', 'xì dầu', 'tương', 'chao', 'miso'],
  peanut: ['lạc', 'đậu phộng'],
  sesame: ['vừng', 'mè'],
  wheat: ['mì', 'nui', 'bánh bao', 'hoành thánh', 'há cảo', 'nước tương', 'xì dầu', 'bột chiên', 'mì căn'],
};

/** Cụm có chữ ở trên nhưng nghĩa khác, bỏ đi trước khi dò. */
const NOT = [
  'cá nhân', 'mực nước', 'mức nước', 'bột ngọt', 'mì chính', 'lạc đà', 'trứng cá', 'quả bơ', 'trái bơ', 'bơ sáp', 'bơ thực vật', 'tương ớt', 'tương cà', 'nấm đùi gà', 'rau má', 'mắm chay',
  'sữa đậu nành', 'sữa dừa', 'sữa hạt', 'sữa gạo', 'sữa hạnh nhân', 'bơ đậu phộng', 'bơ lạc', 'trứng gà', 'trứng vịt', 'trứng cút',
];
/** Cụm bị bỏ mà vẫn cho biết một nhóm khác. */
const KEEP = { 'sữa đậu nành': 'soy', 'bơ đậu phộng': 'peanut', 'bơ lạc': 'peanut', 'trứng cá': 'fish', 'trứng gà': 'egg', 'trứng vịt': 'egg', 'trứng cút': 'egg' };

const PARENTS = { beef: 'meat', pork: 'meat' };

const words = (text) => ` ${text.normalize('NFC').toLowerCase().replace(/[^\p{L}\p{N}]+/gu, ' ').trim()} `;

/** Các nhóm nhận ra được trong một đoạn chữ. So cả tiếng, còn dấu: "cà chua" không phải "cá". */
export function groupsIn(text) {
  const found = new Set();
  let t = words(text);
  for (const phrase of NOT) {
    if (!t.includes(` ${phrase} `)) continue;
    if (KEEP[phrase]) found.add(KEEP[phrase]);
    t = t.replaceAll(` ${phrase} `, '  ');
  }
  for (const [group, list] of Object.entries(WORDS)) {
    for (const w of list) {
      // "chả chay", "giò chay" là đồ chay.
      if (t.replaceAll(` ${w} chay `, ' ').includes(` ${w} `)) {
        found.add(group);
        if (PARENTS[group]) found.add(PARENTS[group]);
        break;
      }
    }
  }
  return found;
}

const ANIMAL = ['meat', 'fish', 'shellfish'];

/** Nhóm của một thực phẩm. Tên không nói lên gì thì xem loại: "Đồ hộp Hạ Long" trong loại Cá, hải sản vẫn là cá. */
export function groupsOf(food, categoryName) {
  const own = groupsIn(food.name);
  if (own.size) return own;
  const byCategory = [...groupsIn(categoryName ?? '')].filter((g) => g !== 'wheat');
  // Rau củ, trái cây, gạo và gia vị thì tên loại không có chữ nào ở trên.
  if (byCategory.includes('fish') || byCategory.includes('shellfish')) return new Set(['fish', 'shellfish']);
  return new Set(byCategory);
}

const DIETS = { vegetarian: ANIMAL, vegan: [...ANIMAL, 'egg', 'milk'], no_beef: ['beef'], no_pork: ['pork'] };

/**
 * Những chỗ một món không hợp với từng người: [{ userId, kind: 'allergy' | 'diet' | 'avoid', what }].
 * `what` là nhóm gây dị ứng, chế độ ăn, hoặc mã món không ăn. Dò cả tên món và cách nấu, vì nước mắm thường chỉ được nhắc ở đó.
 * recipe = { name, steps, ingredients: [{ foodId }] }, foods: Map id -> { groups: Set }
 */
export function conflictsOf(recipe, eaters, foods) {
  if (!eaters.length) return [];
  const groups = new Set(groupsIn(`${recipe.name}\n${recipe.steps ?? ''}`));
  for (const i of recipe.ingredients) for (const g of foods.get(i.foodId)?.groups ?? []) groups.add(g);
  const out = [];
  for (const e of eaters) {
    for (const a of e.allergies) if (groups.has(a)) out.push({ userId: e.userId, kind: 'allergy', what: a });
    if (e.diet && DIETS[e.diet].some((g) => groups.has(g))) out.push({ userId: e.userId, kind: 'diet', what: e.diet });
    for (const id of e.avoid) if (recipe.ingredients.some((i) => i.foodId === id)) out.push({ userId: e.userId, kind: 'avoid', what: id });
  }
  return out;
}
