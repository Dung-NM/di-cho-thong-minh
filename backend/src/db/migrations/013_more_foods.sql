-- Thêm thực phẩm vào danh mục có sẵn: đồ cay, rau củ, gia vị... để món gợi ý đa dạng hơn.

-- Số ngày để trống là theo loại. Ký hiệu nguồn như trong 003_catalog.sql.
INSERT INTO foods (name, art, category_id, unit_id, default_location, own_days, needs_expiry, days_cool, days_freezer, days_pantry)
SELECT v.name, v.art, c.id, u.id, v.loc, v.own, CASE WHEN v.own THEN TRUE END, v.cool, v.freezer, v.pantry
  FROM (VALUES
    (1,  'Bắp bò',         'thitbo',    'Thịt',            'g',    'cool',   FALSE, NULL::int, NULL::int, NULL::int),
    (2,  'Ức gà',          'canhga',    'Thịt',            'g',    'cool',   TRUE,  1,    120,  NULL), -- như thịt gà [VDH, TAMU]
    (3,  'Cánh gà',        'canhga',    'Thịt',            'g',    'cool',   TRUE,  1,    120,  NULL),
    (4,  'Thịt vịt',       'canhga',    'Thịt',            'kg',   'freezer', TRUE, 1,    120,  NULL),
    (5,  'Xúc xích',       'xucxich',   'Thịt',            'g',    'cool',   TRUE,  7,    30,   NULL), -- xúc xích hun khói: mát 1 tuần, đá 1-2 tháng [VT]
    (6,  'Cá hồi',         'caloc',     'Cá, hải sản',     'g',    'freezer', FALSE, NULL, NULL, NULL),
    (7,  'Cá rô phi',      'caloc',     'Cá, hải sản',     'g',    'cool',   FALSE, NULL, NULL, NULL),
    (8,  'Nghêu',          'ngheu',     'Cá, hải sản',     'g',    'cool',   FALSE, NULL, NULL, NULL),
    (9,  'Cua biển',       'cua',       'Cá, hải sản',     'g',    'cool',   FALSE, NULL, NULL, NULL),
    (10, 'Trứng vịt',      'trung',     'Trứng, sữa, đậu', 'quả',  'cool',   TRUE,  21,   NULL, NULL), -- như trứng gà [VDH]
    (11, 'Trứng cút',      'trung',     'Trứng, sữa, đậu', 'quả',  'cool',   TRUE,  14,   NULL, NULL), -- [ƯL]
    (12, 'Phô mai',        'phomai',    'Trứng, sữa, đậu', 'g',    'cool',   TRUE,  10,   180,  NULL), -- [TAMU]
    (13, 'Bơ lạt',         'bo',        'Trứng, sữa, đậu', 'g',    'cool',   TRUE,  30,   180,  NULL), -- [VT]
    (14, 'Ớt',             'ot',        'Rau củ',          'g',    'cool',   TRUE,  4,    180,  1),    -- mát 4-14 ngày, đá 6-8 tháng [VT]; kệ [ƯL]
    (15, 'Ớt chuông',      'otchuong',  'Rau củ',          'g',    'cool',   TRUE,  4,    180,  1),
    (16, 'Sả',             'hanhla',    'Rau củ',          'g',    'cool',   TRUE,  14,   180,  3),    -- [ƯL]
    (17, 'Cà tím',         'catim',     'Rau củ',          'g',    'cool',   TRUE,  4,    180,  1),    -- [VT]
    (18, 'Mướp đắng',      'duachuot',  'Rau củ',          'g',    'cool',   TRUE,  4,    300,  1),    -- như bí ngòi [VT]
    (19, 'Bí xanh',        'duachuot',  'Rau củ',          'g',    'cool',   TRUE,  4,    300,  1),
    (20, 'Mướp',           'duachuot',  'Rau củ',          'g',    'cool',   TRUE,  4,    300,  1),
    (21, 'Su su',          'caingot',   'Rau củ',          'g',    'cool',   TRUE,  4,    300,  1),
    (22, 'Đậu bắp',        'dauque',    'Rau củ',          'g',    'cool',   TRUE,  2,    300,  1),    -- mát 2-3 ngày [TAMU]; đá, kệ [ƯL]
    (23, 'Đậu Hà Lan',     'dauque',    'Rau củ',          'g',    'cool',   TRUE,  3,    240,  NULL), -- [VT]
    (24, 'Khoai lang',     'khoailang', 'Rau củ',          'g',    'pantry', TRUE,  NULL, NULL, 14),   -- 2-3 tuần [VT]
    (25, 'Khoai môn',      'khoaitay',  'Rau củ',          'g',    'pantry', TRUE,  NULL, NULL, 7),    -- [ƯL]
    (26, 'Củ cải trắng',   'carot',     'Rau củ',          'g',    'cool',   TRUE,  10,   NULL, 1),    -- 10-14 ngày [VT]; kệ [ƯL]
    (27, 'Ngô ngọt',       'ngo',       'Rau củ',          'quả',  'cool',   TRUE,  1,    240,  NULL), -- [VT]
    (28, 'Cần tây',        'caingot',   'Rau củ',          'g',    'cool',   TRUE,  7,    300,  NULL), -- [VT]
    (29, 'Rau dền',        'caingot',   'Rau củ',          'bó',   'cool',   FALSE, NULL, NULL, NULL),
    (30, 'Cải xanh',       'caingot',   'Rau củ',          'bó',   'cool',   FALSE, NULL, NULL, NULL),
    (31, 'Cải bó xôi',     'caingot',   'Rau củ',          'bó',   'cool',   FALSE, NULL, NULL, NULL),
    (32, 'Rau mùi',        'rauthom',   'Rau củ',          'g',    'cool',   FALSE, NULL, NULL, NULL),
    (33, 'Thì là',         'rauthom',   'Rau củ',          'g',    'cool',   FALSE, NULL, NULL, NULL),
    (34, 'Húng quế',       'rauthom',   'Rau củ',          'g',    'cool',   FALSE, NULL, NULL, NULL),
    (35, 'Nấm hương tươi', 'nam',       'Rau củ',          'g',    'cool',   TRUE,  3,    300,  NULL), -- [VT]
    (36, 'Nấm kim châm',   'nam',       'Rau củ',          'g',    'cool',   TRUE,  3,    300,  NULL),
    (37, 'Nấm sò',         'nam',       'Rau củ',          'g',    'cool',   TRUE,  3,    300,  NULL),
    (38, 'Dưa cải chua',   'caingot',   'Rau củ',          'g',    'cool',   TRUE,  7,    NULL, NULL), -- [ƯL]
    (39, 'Xoài',           'xoai',      'Trái cây',        'kg',   'cool',   TRUE,  5,    NULL, 3),    -- mát 5 ngày [TAMU]; kệ [ƯL]
    (40, 'Dưa hấu',        'duahau',    'Trái cây',        'kg',   'cool',   TRUE,  7,    30,   3),    -- mát tới 2 tuần, đá 1 tháng [VT]; kệ [ƯL]
    (41, 'Gạo nếp',        'gao',       'Gạo, mì, đồ khô', 'kg',   'pantry', FALSE, NULL, NULL, NULL),
    (42, 'Bún tươi',       'pho',       'Gạo, mì, đồ khô', 'g',    'pantry', TRUE,  1,    NULL, 1),    -- [ƯL]
    (43, 'Mì ăn liền',     'mi',        'Gạo, mì, đồ khô', 'gói',  'pantry', TRUE,  NULL, NULL, 150),  -- [ƯL]
    (44, 'Bột mì',         NULL,        'Gạo, mì, đồ khô', 'g',    'pantry', TRUE,  NULL, NULL, 180),  -- 6-12 tháng [VT]
    (45, 'Mộc nhĩ khô',    'nam',       'Gạo, mì, đồ khô', 'g',    'pantry', FALSE, NULL, NULL, NULL),
    (46, 'Đậu đen',        NULL,        'Gạo, mì, đồ khô', 'g',    'pantry', FALSE, NULL, NULL, NULL),
    (47, 'Vừng',           NULL,        'Gạo, mì, đồ khô', 'g',    'pantry', TRUE,  NULL, NULL, 30),   -- [ƯL]
    (48, 'Nước cốt dừa',   'cotdua',    'Gạo, mì, đồ khô', 'hộp',  'pantry', FALSE, NULL, NULL, NULL),
    (49, 'Hạt tiêu',       NULL,        'Gia vị',          'g',    'pantry', FALSE, NULL, NULL, NULL),
    (50, 'Ớt bột',         'ot',        'Gia vị',          'g',    'pantry', FALSE, NULL, NULL, NULL),
    (51, 'Sa tế',          'ot',        'Gia vị',          'hộp',  'pantry', FALSE, NULL, NULL, NULL),
    (52, 'Tương ớt',       'ot',        'Gia vị',          'chai', 'pantry', FALSE, NULL, NULL, NULL),
    (53, 'Dầu hào',        'nuocmam',   'Gia vị',          'chai', 'pantry', FALSE, NULL, NULL, NULL),
    (54, 'Giấm',           'nuocmam',   'Gia vị',          'chai', 'pantry', FALSE, NULL, NULL, NULL),
    (55, 'Bột cà ri',      NULL,        'Gia vị',          'g',    'pantry', FALSE, NULL, NULL, NULL)
  ) AS v(pos, name, art, category, unit, loc, own, cool, freezer, pantry)
  JOIN categories c ON c.name = v.category
  JOIN units u ON u.name = v.unit
 ORDER BY v.pos
ON CONFLICT DO NOTHING;

-- Một bắp ngô khoảng 250 g kể cả lõi.
INSERT INTO food_conversions (food_id, unit_id, kind, factor)
SELECT f.id, f.unit_id, 'mass', 250 FROM foods f JOIN units u ON u.id = f.unit_id AND u.kind = 'count' WHERE f.name = 'Ngô ngọt' AND f.household_id IS NULL
ON CONFLICT DO NOTHING;

-- Hình riêng cho các món đang dùng hình chung của loại.
UPDATE foods f SET art = v.art FROM (VALUES
  ('Mực ống', 'muc'), ('Súp lơ xanh', 'suplo'), ('Đậu que', 'dauque'), ('Dưa chuột', 'duachuot'), ('Chanh', 'chanh'), ('Lạc', 'lac')
) AS v(name, art) WHERE f.name = v.name AND f.household_id IS NULL AND f.art IS NULL;

UPDATE foods f SET storage_tip = v.tip FROM (VALUES
  ('Ớt',         'Để khô, cho vào túi ở ngăn rau. Cấp đông cả quả thì để được lâu, lấy ra thái luôn.'),
  ('Sả',         'Bọc kín để ngăn mát, hoặc thái lát rồi cấp đông.'),
  ('Rau mùi',    'Quấn giấy hơi ẩm, cho vào hộp ở ngăn mát. Sắp ăn mới rửa.'),
  ('Khoai lang', 'Để nơi khô, tối và thoáng, không cất ngăn mát.'),
  ('Trứng vịt',  'Để nguyên trong hộp ở ngăn mát, không để ở cánh tủ. Không rửa trước khi cất.'),
  ('Nghêu',      'Để trong bát phủ khăn ẩm ở ngăn mát, không ngâm nước ngọt, không bọc kín. Con nào chết thì bỏ.')
) AS v(name, tip) WHERE f.name = v.name AND f.household_id IS NULL AND f.storage_tip IS NULL;

-- Dinh dưỡng: nguồn và cách ghi như trong 010_nutrition.sql.
INSERT INTO food_nutrition (food_id, fdc_id, kcal, protein, fat, carb, edible, unit_grams)
SELECT f.id, v.fdc_id, v.kcal, v.protein, v.fat, v.carb, v.edible, v.unit_grams
  FROM (VALUES
    ('Bắp bò', 169441, 128, 21.8, 3.85, 0, 1, NULL::numeric),       -- Beef, shank crosscuts, separable lean only, trimmed to 1/4" fat, choice, raw
    ('Ức gà', 171077, 120, 22.5, 2.62, 0, 1, NULL),                 -- Chicken, broiler or fryers, breast, skinless, boneless, meat only, raw
    ('Cánh gà', 172390, 191, 17.5, 12.8, 0, 0.55, NULL),            -- Chicken, broilers or fryers, wing, meat and skin, raw; trừ xương
    ('Thịt vịt', 172408, 404, 11.5, 39.3, 0, 0.68, NULL),           -- Duck, domesticated, meat and skin, raw; trừ xương
    ('Xúc xích', 172964, 269, 12.8, 23.7, 0.28, 1, NULL),           -- Frankfurter, pork
    ('Cá hồi', 175167, 208, 20.4, 13.4, 0, 1, NULL),                -- Fish, salmon, Atlantic, farmed, raw
    ('Cá rô phi', 175176, 96, 20.1, 1.7, 0, 0.5, NULL),             -- Fish, tilapia, raw; trừ đầu, xương
    ('Nghêu', 174214, 86, 14.7, 0.96, 3.57, 0.25, NULL),            -- Mollusks, clam, mixed species, raw; trừ vỏ
    ('Cua biển', 174204, 87, 18.1, 1.08, 0.04, 0.35, NULL),         -- Crustaceans, crab, blue, raw; trừ vỏ
    ('Trứng vịt', 172189, 185, 12.8, 13.8, 1.45, 1, 65),            -- Egg, duck, whole, fresh, raw
    ('Trứng cút', 172191, 158, 13, 11.1, 0.41, 1, 9),               -- Egg, quail, whole, fresh, raw
    ('Phô mai', 170845, 299, 22.2, 22.1, 2.4, 1, NULL),             -- Cheese, mozzarella, whole milk
    ('Bơ lạt', 173430, 717, 0.85, 81.1, 0.06, 1, NULL),             -- Butter, without salt
    ('Ớt', 170106, 40, 1.87, 0.44, 8.81, 1, NULL),                  -- Peppers, hot chili, red, raw
    ('Ớt chuông', 170108, 26, 0.99, 0.3, 6.03, 0.85, NULL),         -- Peppers, sweet, red, raw; trừ ruột
    ('Sả', 168573, 99, 1.82, 0.49, 25.3, 0.65, NULL),               -- Lemon grass (citronella), raw
    ('Cà tím', 169228, 25, 0.98, 0.18, 5.88, 1, NULL),              -- Eggplant, raw
    ('Mướp đắng', 168393, 17, 1, 0.17, 3.7, 0.85, NULL),            -- Balsam-pear (bitter gourd), pods, raw; trừ ruột
    ('Bí xanh', 170069, 13, 0.4, 0.2, 3, 0.75, NULL),               -- Waxgourd, (chinese preserving melon), raw; trừ vỏ, ruột
    ('Mướp', 168414, 20, 1.2, 0.2, 4.35, 0.8, NULL),                -- Gourd, dishcloth (towelgourd), raw; trừ vỏ
    ('Su su', 170402, 19, 0.82, 0.13, 4.51, 0.85, NULL),            -- Chayote, fruit, raw; trừ vỏ
    ('Đậu bắp', 169260, 33, 1.93, 0.19, 7.45, 1, NULL),             -- Okra, raw
    ('Đậu Hà Lan', 170010, 42, 2.8, 0.2, 7.55, 1, NULL),            -- Peas, edible-podded, raw
    ('Khoai lang', 168482, 86, 1.57, 0.05, 20.1, 0.85, NULL),       -- Sweet potato, raw, unprepared; trừ vỏ
    ('Khoai môn', 169308, 112, 1.5, 0.2, 26.5, 0.85, NULL),         -- Taro, raw; trừ vỏ
    ('Củ cải trắng', 168451, 18, 0.6, 0.1, 4.1, 0.85, NULL),        -- Radishes, oriental, raw; trừ vỏ
    ('Ngô ngọt', 169998, 86, 3.27, 1.35, 18.7, 0.5, NULL),          -- Corn, sweet, yellow, raw; trừ lõi
    ('Cần tây', 169988, 14, 0.69, 0.17, 2.97, 1, NULL),             -- Celery, raw
    ('Rau dền', 168385, 23, 2.46, 0.33, 4.02, 1, 300),              -- Amaranth leaves, raw
    ('Cải xanh', 169256, 27, 2.86, 0.42, 4.67, 1, 300),             -- Mustard greens, raw
    ('Cải bó xôi', 168462, 23, 2.86, 0.39, 3.63, 1, 300),           -- Spinach, raw
    ('Rau mùi', 169997, 23, 2.13, 0.52, 3.67, 1, NULL),             -- Coriander (cilantro) leaves, raw
    ('Thì là', 172233, 43, 3.46, 1.12, 7.02, 1, NULL),              -- Dill weed, fresh
    ('Húng quế', 172232, 23, 3.15, 0.64, 2.65, 1, NULL),            -- Basil, fresh
    ('Nấm hương tươi', 169242, 34, 2.24, 0.49, 6.79, 1, NULL),      -- Mushrooms, shiitake, raw
    ('Nấm kim châm', 169382, 37, 2.66, 0.29, 7.81, 1, NULL),        -- Mushrooms, enoki, raw
    ('Nấm sò', 168580, 33, 3.31, 0.41, 6.09, 1, NULL),              -- Mushrooms, oyster, raw
    ('Dưa cải chua', 169279, 19, 0.91, 0.14, 4.28, 1, NULL),        -- Sauerkraut, canned, solids and liquids; dùng số của bắp cải muối chua
    ('Xoài', 169910, 60, 0.82, 0.38, 15, 0.7, NULL),                -- Mangos, raw; trừ vỏ, hạt
    ('Dưa hấu', 167765, 30, 0.61, 0.15, 7.55, 0.6, NULL),           -- Watermelon, raw; trừ vỏ
    ('Gạo nếp', 168883, 370, 6.81, 0.55, 81.7, 1, NULL),            -- Rice, white, glutinous, unenriched, uncooked
    ('Bún tươi', 168914, 108, 1.79, 0.2, 24, 1, NULL),              -- Rice noodles, cooked
    ('Mì ăn liền', 171177, 440, 10.2, 17.6, 60.3, 1, 75),           -- Soup, ramen noodle, any flavor, dry
    ('Bột mì', 169761, 364, 10.3, 0.98, 76.3, 1, NULL),             -- Wheat flour, white, all-purpose, unenriched
    ('Mộc nhĩ khô', 168581, 284, 9.25, 0.73, 73, 1, NULL),          -- Fungi, Cloud ears, dried
    ('Đậu đen', 173734, 341, 21.6, 1.42, 62.4, 1, NULL),            -- Beans, black, mature seeds, raw
    ('Vừng', 170150, 573, 17.7, 49.7, 23.4, 1, NULL),               -- Seeds, sesame seeds, whole, dried
    ('Nước cốt dừa', 170173, 197, 2.02, 21.3, 2.81, 1, 400),        -- Nuts, coconut milk, canned
    ('Hạt tiêu', 170931, 251, 10.4, 3.26, 64, 1, NULL),             -- Spices, pepper, black
    ('Ớt bột', 170932, 318, 12, 17.3, 56.6, 1, NULL),               -- Spices, pepper, red or cayenne
    ('Sa tế', 171411, 884, 0, 100, 0, 1, 100),                      -- Oil, soybean; nguồn không có sa tế, dùng số của dầu ăn vì phần lớn là dầu
    ('Tương ớt', 171186, 93, 1.93, 0.93, 19.2, 1, 250),             -- Sauce, hot chile, sriracha
    ('Dầu hào', 174529, 51, 1.35, 0.25, 10.9, 1, 500),              -- Sauce, oyster, ready-to-serve
    ('Giấm', 172237, 18, 0, 0, 0.04, 1, 500),                       -- Vinegar, distilled
    ('Bột cà ri', 170924, 325, 14.3, 14, 55.8, 1, NULL)             -- Spices, curry powder
  ) AS v(name, fdc_id, kcal, protein, fat, carb, edible, unit_grams)
  JOIN foods f ON f.name = v.name AND f.household_id IS NULL
ON CONFLICT DO NOTHING;
