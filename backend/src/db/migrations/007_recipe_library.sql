-- Kho công thức có sẵn cho mọi nhà, công thức yêu thích, loại món.

-- NULL = công thức có sẵn, chỉ quản trị viên sửa; giống cách làm với thực phẩm (BR-14).
ALTER TABLE recipes ALTER COLUMN household_id DROP NOT NULL;
ALTER TABLE recipes ADD COLUMN hidden_at TIMESTAMPTZ; -- đang có nhà dùng thì chỉ ẩn, không xóa (BR-08)
ALTER TABLE recipes ADD COLUMN kind VARCHAR(10) CHECK (kind IN ('main', 'vegetable', 'soup', 'onebowl', 'light'));
DROP INDEX recipes_name;
CREATE UNIQUE INDEX recipes_name ON recipes (COALESCE(household_id, 0), lower(btrim(name))) WHERE deleted_at IS NULL;

-- Mỗi người một danh sách yêu thích riêng.
CREATE TABLE recipe_favourites (
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  recipe_id  BIGINT NOT NULL REFERENCES recipes(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, recipe_id)
);
CREATE INDEX recipe_favourites_recipe ON recipe_favourites (recipe_id);

-- ---------- Thêm thực phẩm cho các công thức có sẵn ----------
-- Số ngày để trống là theo loại. Ký hiệu nguồn như trong 003_catalog.sql.
INSERT INTO foods (name, category_id, unit_id, default_location, own_days, needs_expiry, days_cool, days_freezer, days_pantry)
SELECT v.name, c.id, u.id, v.loc, v.own, CASE WHEN v.own THEN TRUE END, v.cool, v.freezer, v.pantry
  FROM (VALUES
    (1,  'Thịt heo xay',  'Thịt',            'g',    'cool',   TRUE,  1,          90,         NULL::int), -- mát 1-2 ngày, đá 3-4 tháng [VDH]
    (2,  'Cá thu',        'Cá, hải sản',     'g',    'freezer', FALSE, NULL::int, NULL::int, NULL),
    (3,  'Mực ống',       'Cá, hải sản',     'g',    'freezer', FALSE, NULL,      NULL,      NULL),
    (4,  'Bắp cải',       'Rau củ',          'g',    'cool',   TRUE,  7,          300,        1),    -- [ƯL], đá [VT]
    (5,  'Cải thảo',      'Rau củ',          'g',    'cool',   TRUE,  7,          300,        1),    -- [ƯL], đá [VT]
    (6,  'Rau mồng tơi',  'Rau củ',          'bó',   'cool',   FALSE, NULL,       NULL,       NULL),
    (7,  'Súp lơ xanh',   'Rau củ',          'g',    'cool',   FALSE, NULL,       NULL,       NULL),
    (8,  'Đậu que',       'Rau củ',          'g',    'cool',   FALSE, NULL,       NULL,       NULL),
    (9,  'Dưa chuột',     'Rau củ',          'quả',  'cool',   TRUE,  5,          NULL,       1),    -- [ƯL]
    (10, 'Giá đỗ',        'Rau củ',          'g',    'cool',   TRUE,  2,          NULL,       NULL), -- [ƯL]
    (11, 'Xà lách',       'Rau củ',          'g',    'cool',   FALSE, NULL,       NULL,       NULL),
    (12, 'Hành khô',      'Rau củ',          'củ',   'pantry', TRUE,  NULL,       NULL,       30),   -- như hành tây [VT]
    (13, 'Chanh',         'Trái cây',        'quả',  'cool',   TRUE,  10,         NULL,       10),   -- như cam [VT]
    (14, 'Bún khô',       'Gạo, mì, đồ khô', 'gói',  'pantry', FALSE, NULL,       NULL,       NULL),
    (15, 'Miến',          'Gạo, mì, đồ khô', 'gói',  'pantry', FALSE, NULL,       NULL,       NULL),
    (16, 'Đậu xanh',      'Gạo, mì, đồ khô', 'g',    'pantry', FALSE, NULL,       NULL,       NULL),
    (17, 'Lạc',           'Gạo, mì, đồ khô', 'g',    'pantry', TRUE,  NULL,       NULL,       30),   -- [ƯL]
    (18, 'Nước tương',    'Gia vị',          'chai', 'pantry', FALSE, NULL,       NULL,       NULL)
  ) AS v(pos, name, category, unit, loc, own, cool, freezer, pantry)
  JOIN categories c ON c.name = v.category
  JOIN units u ON u.name = v.unit
 ORDER BY v.pos
ON CONFLICT DO NOTHING;

INSERT INTO food_conversions (food_id, unit_id, kind, factor)
SELECT f.id, f.unit_id, 'mass', v.grams
  FROM (VALUES ('Dưa chuột', 200), ('Hành khô', 15)) AS v(name, grams)
  JOIN foods f ON f.name = v.name AND f.household_id IS NULL
  JOIN units u ON u.id = f.unit_id AND u.kind = 'count'
ON CONFLICT DO NOTHING;

-- ---------- 30 công thức có sẵn ----------
CREATE TEMP TABLE new_recipes (pos INT, kind TEXT, servings INT, name TEXT, steps TEXT) ON COMMIT DROP;
CREATE TEMP TABLE new_lines (pos INT, food TEXT, quantity NUMERIC, unit TEXT, line INT GENERATED ALWAYS AS IDENTITY) ON COMMIT DROP;

INSERT INTO new_recipes VALUES
(1, 'main', 4, 'Thịt kho trứng', 'Thịt ba chỉ cắt miếng vuông, ướp nước mắm, đường và hành khô băm 20 phút.
Trứng luộc chín, bóc vỏ.
Đun ít đường tới màu cánh gián, cho thịt vào đảo săn.
Đổ nước ngập thịt, kho lửa nhỏ 40 phút.
Thả trứng vào, kho thêm 15 phút cho ngấm.'),
(2, 'main', 4, 'Cá thu sốt cà chua', 'Cá rửa sạch, thấm khô, rán vàng hai mặt.
Phi thơm hành khô, xào cà chua với chút muối tới khi nhừ.
Thêm nửa bát nước và nước mắm, đun sôi.
Cho cá vào, đun lửa nhỏ 10 phút rồi rắc hành lá.'),
(3, 'main', 4, 'Gà kho gừng', 'Thịt gà chặt miếng vừa ăn, ướp nước mắm và chút đường 20 phút.
Gừng gọt vỏ, thái sợi.
Phi thơm tỏi và nửa chỗ gừng, cho gà vào đảo săn.
Thêm một bát nước, kho lửa nhỏ 25 phút.
Cho nốt gừng, kho tới khi nước sánh lại.'),
(4, 'main', 4, 'Tôm rim thịt ba chỉ', 'Tôm cắt râu, rửa sạch. Thịt thái miếng mỏng.
Xào thịt tới khi ra bớt mỡ và hơi vàng.
Cho tôm và hành khô băm vào đảo cùng.
Nêm nước mắm, đường, rim lửa nhỏ 10 phút cho cạn nước.'),
(5, 'main', 4, 'Đậu phụ nhồi thịt sốt cà chua', 'Trộn thịt xay với hành lá thái nhỏ và chút muối.
Đậu cắt đôi, khoét giữa, nhồi thịt vào.
Rán đậu vàng đều các mặt.
Xào cà chua thành sốt, nêm nước mắm.
Cho đậu vào sốt, đun nhỏ lửa 10 phút.'),
(6, 'main', 3, 'Trứng chiên thịt xay', 'Đánh tan trứng với thịt xay, hành lá và chút nước mắm.
Đun nóng ít dầu, đổ trứng vào dàn đều.
Chiên lửa nhỏ 5 phút, lật mặt, chiên thêm 3 phút tới khi thịt chín.'),
(7, 'main', 4, 'Sườn rim mặn ngọt', 'Chần sườn qua nước sôi 3 phút, rửa sạch.
Ướp sườn với nước mắm, đường và tỏi băm 30 phút.
Rán sơ sườn cho vàng mặt.
Đổ nước ướp và một bát nước vào, rim lửa nhỏ 30 phút tới khi sánh.'),
(8, 'main', 4, 'Mực xào dưa chuột', 'Mực làm sạch, khía vảy rồng, cắt miếng.
Dưa chuột bỏ ruột, thái lát dày.
Xào mực trên lửa lớn 2 phút rồi trút ra.
Xào dưa chuột và hành tây 2 phút, cho mực vào đảo nhanh, nêm vừa ăn.'),
(9, 'main', 4, 'Thịt bò xào súp lơ', 'Thái thịt bò mỏng ngang thớ, ướp tỏi băm và nước mắm 15 phút.
Chần súp lơ 1 phút, vớt ra để ráo.
Xào thịt bò trên lửa lớn 2 phút, trút ra.
Xào súp lơ 3 phút, cho thịt vào đảo đều rồi tắt bếp.'),
(10, 'main', 4, 'Bò lúc lắc khoai tây', 'Thịt bò cắt khối vuông, ướp nước tương và tỏi băm 20 phút.
Khoai tây cắt thanh, rán vàng.
Áp chảo thịt bò trên lửa lớn 3 phút.
Cho hành tây vào đảo 2 phút, trộn với khoai rồi dọn ra.'),
(11, 'main', 3, 'Đậu phụ kho nấm rơm', 'Đậu phụ cắt miếng, rán vàng.
Nấm rơm cắt đôi, rửa sạch với nước muối loãng.
Xếp đậu và nấm vào nồi, thêm nước tương, chút đường và nửa bát nước.
Kho lửa nhỏ 15 phút tới khi còn ít nước.'),
(12, 'vegetable', 4, 'Rau muống luộc', 'Nhặt rau, rửa sạch, để ráo.
Đun sôi nồi nước với chút muối.
Cho rau vào luộc 2 đến 3 phút, lật đều.
Vớt ra đĩa; vắt chanh vào nước luộc để làm canh.'),
(13, 'vegetable', 4, 'Cải ngọt xào nấm', 'Cải rửa sạch, cắt khúc. Nấm cắt đôi.
Phi thơm tỏi, xào nấm 3 phút.
Cho cải vào xào lửa lớn 3 phút, nêm muối vừa ăn.'),
(14, 'vegetable', 4, 'Bắp cải xào cà chua', 'Bắp cải thái sợi, rửa sạch. Cà chua bổ múi.
Phi thơm tỏi, xào cà chua cho mềm.
Cho bắp cải vào xào 5 phút, nêm muối vừa ăn.'),
(15, 'vegetable', 4, 'Đậu que xào tỏi', 'Đậu que tước xơ, cắt khúc, chần 2 phút.
Phi thơm tỏi băm.
Cho đậu vào xào lửa lớn 4 phút, nêm muối vừa ăn.'),
(16, 'vegetable', 4, 'Súp lơ luộc', 'Súp lơ tách bông nhỏ, ngâm nước muối loãng 10 phút, rửa lại.
Cà rốt gọt vỏ, cắt miếng.
Luộc cà rốt 4 phút, cho súp lơ vào luộc thêm 3 phút.
Vớt ra, chấm muối hoặc nước tương.'),
(17, 'vegetable', 4, 'Nộm dưa chuột cà rốt', 'Dưa chuột và cà rốt thái sợi, bóp chút muối 10 phút, vắt nhẹ.
Pha nước cốt chanh với đường và chút muối.
Trộn rau với nước pha, để 10 phút cho ngấm.
Rắc lạc rang giã dập.'),
(18, 'soup', 4, 'Canh mồng tơi nấu tôm', 'Tôm bóc vỏ, giã sơ.
Xào tôm với chút muối cho săn, đổ 1,2 lít nước vào đun sôi.
Cho rau vào nấu 3 phút, nêm vừa ăn.'),
(19, 'soup', 4, 'Canh sườn khoai tây cà rốt', 'Chần sườn qua nước sôi, rửa sạch.
Ninh sườn với 1,5 lít nước 30 phút, hớt bọt.
Cho khoai tây và cà rốt cắt miếng vào nấu 15 phút.
Nêm vừa ăn, rắc hành lá.'),
(20, 'soup', 4, 'Canh cải thảo thịt xay', 'Vo thịt xay thành viên nhỏ với chút muối.
Đun sôi 1,2 lít nước, thả thịt vào nấu 5 phút, hớt bọt.
Cho cải thảo cắt khúc vào nấu 5 phút, nêm vừa ăn rồi rắc hành lá.'),
(21, 'soup', 4, 'Canh chua tôm', 'Đun sôi 1,2 lít nước với me, lọc bỏ hạt.
Cho dứa và cà chua vào nấu 5 phút.
Thả tôm vào nấu 3 phút tới khi đỏ.
Thêm giá đỗ, nêm vừa ăn, rắc hành lá rồi tắt bếp.'),
(22, 'soup', 3, 'Canh trứng cà chua', 'Xào cà chua cho mềm, đổ 1 lít nước vào đun sôi.
Đánh tan trứng, rót từ từ vào nồi, khuấy nhẹ.
Nêm vừa ăn, rắc hành lá.'),
(23, 'soup', 4, 'Canh bí đỏ thịt xay', 'Xào thịt xay cho săn, đổ 1,2 lít nước vào đun sôi, hớt bọt.
Cho bí đỏ cắt miếng vào nấu 10 phút tới khi mềm.
Nêm vừa ăn, rắc hành lá.'),
(24, 'soup', 3, 'Canh nấm đậu phụ', 'Nấm rơm cắt đôi, rửa sạch.
Đun sôi 1 lít nước, cho nấm và cà chua vào nấu 5 phút.
Thả đậu phụ cắt miếng vào nấu 3 phút, nêm muối rồi rắc hành lá.'),
(25, 'onebowl', 4, 'Phở bò', 'Nướng sơ gừng và hành tây, cho vào 2 lít nước cùng sườn non, ninh 1 giờ, hớt bọt.
Nêm nước mắm và muối.
Ngâm bánh phở nước ấm 15 phút rồi trụng nước sôi.
Xếp bánh phở, thịt bò thái mỏng và hành lá vào bát, chan nước dùng đang sôi.'),
(26, 'onebowl', 2, 'Mì xào bò rau cải', 'Luộc mì 2 phút, xả nước lạnh, để ráo.
Ướp thịt bò thái mỏng với tỏi băm và nước tương 10 phút.
Xào bò trên lửa lớn 2 phút, trút ra.
Xào cải 2 phút, cho mì và bò vào đảo đều, nêm vừa ăn.'),
(27, 'onebowl', 3, 'Cơm chiên trứng', 'Nấu cơm hơi khô, để nguội.
Cà rốt thái hạt lựu, xào chín.
Đánh trứng, chiên sơ rồi cho cơm vào đảo tơi.
Thêm cà rốt và hành lá, nêm nước tương, đảo 3 phút.'),
(28, 'onebowl', 4, 'Miến gà', 'Luộc gà với 2 lít nước, gừng và chút muối 25 phút, xé thịt.
Ngâm miến nước ấm 10 phút, cắt ngắn.
Trụng miến trong nước dùng 1 phút, cho ra bát.
Xếp gà và hành lá lên, chan nước dùng.'),
(29, 'onebowl', 4, 'Cháo gà đậu xanh', 'Vo gạo và đậu xanh, ngâm 30 phút.
Luộc gà với 2 lít nước 25 phút, vớt ra xé thịt.
Cho gạo và đậu vào nước luộc gà, nấu nhỏ lửa 40 phút, khuấy đều.
Nêm vừa ăn, cho thịt gà và hành lá vào.'),
(30, 'light', 2, 'Sinh tố chuối sữa', 'Chuối bóc vỏ, cắt khúc, để ngăn đá 30 phút.
Xay chuối với sữa tới khi mịn.
Rót ra cốc, dùng ngay.');

INSERT INTO new_lines (pos, food, quantity, unit) VALUES
(1, 'Thịt ba chỉ', 600, 'g'), (1, 'Trứng gà', 6, 'quả'), (1, 'Hành khô', 3, 'củ'), (1, 'Đường', 40, 'g'),
(2, 'Cá thu', 600, 'g'), (2, 'Cà chua', 300, 'g'), (2, 'Hành khô', 2, 'củ'), (2, 'Hành lá', 10, 'g'),
(3, 'Thịt gà ta', 1, 'kg'), (3, 'Gừng', 50, 'g'), (3, 'Tỏi', 1, 'củ'), (3, 'Đường', 20, 'g'),
(4, 'Tôm sú', 300, 'g'), (4, 'Thịt ba chỉ', 300, 'g'), (4, 'Hành khô', 2, 'củ'), (4, 'Đường', 20, 'g'),
(5, 'Đậu phụ', 4, 'miếng'), (5, 'Thịt heo xay', 200, 'g'), (5, 'Cà chua', 300, 'g'), (5, 'Hành lá', 15, 'g'),
(6, 'Trứng gà', 4, 'quả'), (6, 'Thịt heo xay', 150, 'g'), (6, 'Hành lá', 15, 'g'),
(7, 'Sườn non', 700, 'g'), (7, 'Tỏi', 1, 'củ'), (7, 'Đường', 40, 'g'),
(8, 'Mực ống', 500, 'g'), (8, 'Dưa chuột', 2, 'quả'), (8, 'Hành tây', 1, 'củ'), (8, 'Tỏi', 1, 'củ'),
(9, 'Thịt bò thăn', 300, 'g'), (9, 'Súp lơ xanh', 400, 'g'), (9, 'Tỏi', 1, 'củ'),
(10, 'Thịt bò thăn', 500, 'g'), (10, 'Khoai tây', 500, 'g'), (10, 'Hành tây', 1, 'củ'), (10, 'Tỏi', 1, 'củ'),
(11, 'Đậu phụ', 4, 'miếng'), (11, 'Nấm rơm', 200, 'g'), (11, 'Đường', 10, 'g'),
(12, 'Rau muống', 1, 'bó'), (12, 'Chanh', 1, 'quả'),
(13, 'Cải ngọt', 1, 'bó'), (13, 'Nấm rơm', 200, 'g'), (13, 'Tỏi', 1, 'củ'),
(14, 'Bắp cải', 500, 'g'), (14, 'Cà chua', 150, 'g'), (14, 'Tỏi', 1, 'củ'),
(15, 'Đậu que', 400, 'g'), (15, 'Tỏi', 1, 'củ'),
(16, 'Súp lơ xanh', 400, 'g'), (16, 'Cà rốt', 1, 'củ'),
(17, 'Dưa chuột', 2, 'quả'), (17, 'Cà rốt', 1, 'củ'), (17, 'Chanh', 1, 'quả'), (17, 'Lạc', 50, 'g'), (17, 'Đường', 20, 'g'),
(18, 'Rau mồng tơi', 1, 'bó'), (18, 'Tôm sú', 150, 'g'),
(19, 'Sườn non', 400, 'g'), (19, 'Khoai tây', 300, 'g'), (19, 'Cà rốt', 2, 'củ'), (19, 'Hành lá', 10, 'g'),
(20, 'Cải thảo', 400, 'g'), (20, 'Thịt heo xay', 150, 'g'), (20, 'Hành lá', 10, 'g'),
(21, 'Tôm sú', 300, 'g'), (21, 'Dứa', 0.5, 'quả'), (21, 'Cà chua', 200, 'g'), (21, 'Giá đỗ', 100, 'g'), (21, 'Me chua', 40, 'g'), (21, 'Hành lá', 10, 'g'),
(22, 'Trứng gà', 2, 'quả'), (22, 'Cà chua', 250, 'g'), (22, 'Hành lá', 10, 'g'),
(23, 'Bí đỏ', 500, 'g'), (23, 'Thịt heo xay', 150, 'g'), (23, 'Hành lá', 10, 'g'),
(24, 'Nấm rơm', 200, 'g'), (24, 'Đậu phụ', 2, 'miếng'), (24, 'Cà chua', 100, 'g'), (24, 'Hành lá', 10, 'g'),
(25, 'Bánh phở khô', 2, 'gói'), (25, 'Thịt bò thăn', 400, 'g'), (25, 'Sườn non', 500, 'g'), (25, 'Hành tây', 1, 'củ'), (25, 'Gừng', 30, 'g'), (25, 'Hành lá', 30, 'g'),
(26, 'Mì trứng', 2, 'gói'), (26, 'Thịt bò thăn', 200, 'g'), (26, 'Cải ngọt', 1, 'bó'), (26, 'Tỏi', 1, 'củ'),
(27, 'Gạo ST25', 0.3, 'kg'), (27, 'Trứng gà', 3, 'quả'), (27, 'Cà rốt', 1, 'củ'), (27, 'Hành lá', 20, 'g'),
(28, 'Miến', 1, 'gói'), (28, 'Thịt gà ta', 0.8, 'kg'), (28, 'Gừng', 20, 'g'), (28, 'Hành lá', 30, 'g'),
(29, 'Gạo ST25', 0.2, 'kg'), (29, 'Đậu xanh', 80, 'g'), (29, 'Thịt gà ta', 0.6, 'kg'), (29, 'Hành lá', 20, 'g'),
(30, 'Chuối', 0.25, 'nải'), (30, 'Sữa tươi không đường', 2, 'hộp');

-- Quản trị viên có thể đã đổi tên hay xóa thực phẩm: công thức nào thiếu nguyên liệu thì không đưa vào.
CREATE TEMP TABLE ready_lines ON COMMIT DROP AS
SELECT l.pos, l.line, l.quantity, f.id AS food_id, u.id AS unit_id
  FROM new_lines l LEFT JOIN foods f ON f.name = l.food AND f.household_id IS NULL LEFT JOIN units u ON u.name = l.unit;
DELETE FROM new_recipes WHERE pos IN (SELECT pos FROM ready_lines WHERE food_id IS NULL OR unit_id IS NULL);

INSERT INTO recipes (household_id, name, servings, steps, kind) SELECT NULL, name, servings, steps, kind FROM new_recipes ORDER BY pos;
INSERT INTO recipe_ingredients (recipe_id, position, food_id, quantity, unit_id)
SELECT r.id, row_number() OVER (PARTITION BY l.pos ORDER BY l.line), l.food_id, l.quantity, l.unit_id
  FROM ready_lines l JOIN new_recipes n ON n.pos = l.pos JOIN recipes r ON r.household_id IS NULL AND r.name = n.name;
