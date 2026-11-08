-- Danh mục có sẵn (FR-16): 12 đơn vị, 7 loại, 32 món.

-- g và ml là gốc của mọi phép quy đổi nên không sửa, ẩn hay xóa được.
ALTER TABLE units ADD COLUMN is_base BOOLEAN NOT NULL DEFAULT FALSE CHECK (NOT is_base OR (factor = 1 AND hidden_at IS NULL));

INSERT INTO units (name, kind, factor, is_base) VALUES
  ('g', 'mass', 1, TRUE), ('kg', 'mass', 1000, FALSE), ('ml', 'volume', 1, TRUE), ('lít', 'volume', 1000, FALSE),
  ('quả', 'count', NULL, FALSE), ('củ', 'count', NULL, FALSE), ('bó', 'count', NULL, FALSE), ('hộp', 'count', NULL, FALSE),
  ('miếng', 'count', NULL, FALSE), ('nải', 'count', NULL, FALSE), ('gói', 'count', NULL, FALSE), ('chai', 'count', NULL, FALSE);

-- Số ngày bảo quản lấy đầu thấp của khoảng được khuyên, để nhắc sớm còn hơn muộn. Nguồn:
--   [VT]   Virginia Cooperative Extension, Food Storage Guidelines for Consumers, 348-960
--   [ACES] Alabama Cooperative Extension, Better Safe Food Charts, ACES-2243
--   [TAMU] Texas A&M AgriLife Extension, Safe Home Food Storage, EB-5031
--   [VDH]  Virginia Department of Health, Cold Food Storage Chart
--   [ƯL]   không thấy trong các nguồn trên, ước lượng dè dặt
-- Để trống nghĩa là app không gợi ý, người dùng tự nhập hạn.
INSERT INTO categories (name, art, needs_expiry, days_cool, days_freezer, days_pantry) VALUES
  ('Rau củ',          'carot',  TRUE,  3,    300,  1),    -- mát: rau lá 3-7 ngày [VT]; đá: 10-12 tháng [VT]; kệ [ƯL]
  ('Thịt',            'thitbo', TRUE,  3,    120,  NULL), -- mát 3-5 ngày [VT, VDH]; đá 4-12 tháng [VDH]
  ('Cá, hải sản',     'caloc',  TRUE,  1,    60,   NULL), -- mát 1-2 ngày [VT, TAMU]; đá 2-3 tháng [VT, TAMU]
  ('Trứng, sữa, đậu', 'trung',  TRUE,  5,    30,   NULL), -- theo sữa: mát 5-7 ngày khi đã mở [VT]; đá 1 tháng [TAMU]
  ('Trái cây',        'tao',    TRUE,  3,    300,  3),    -- mát: quả mọng 3-6 ngày [VT]; đá 10-12 tháng [VT]; kệ [ƯL]
  ('Gạo, mì, đồ khô', 'gao',    TRUE,  NULL, NULL, 365),  -- gạo trắng, mì đã mở: 1 năm [VT]
  ('Gia vị',          'muoi',   FALSE, NULL, NULL, NULL); -- BR-10

INSERT INTO foods (name, art, category_id, unit_id, default_location, needs_expiry, own_days, days_cool, days_freezer, days_pantry)
SELECT v.name, v.art, c.id, u.id, v.loc, v.needs, v.needs IS NOT NULL, v.cool, v.freezer, v.pantry
  FROM (VALUES
    (1,  'Thịt bò thăn',         'thitbo',   'Thịt',            'g',     'cool',   NULL::boolean, NULL::int, NULL::int, NULL::int),
    (2,  'Thịt ba chỉ',          'bachi',    'Thịt',            'g',     'cool',   NULL, NULL, NULL, NULL),
    (3,  'Sườn non',             'suon',     'Thịt',            'g',     'cool',   NULL, NULL, NULL, NULL),
    (4,  'Thịt gà ta',           'ga',       'Thịt',            'kg',    'freezer', TRUE, 1,    120,  NULL), -- mát 1-2 ngày [VDH]; đá 4-6 tháng [TAMU]
    (5,  'Tôm sú',               'tom',      'Cá, hải sản',     'g',     'freezer', NULL, NULL, NULL, NULL),
    (6,  'Cá lóc',               'caloc',    'Cá, hải sản',     'g',     'cool',   NULL, NULL, NULL, NULL),
    (7,  'Trứng gà',             'trung',    'Trứng, sữa, đậu', 'quả',   'cool',   TRUE, 21,   NULL, NULL), -- mát 3-5 tuần, không đông đá cả vỏ [VDH]
    (8,  'Sữa tươi không đường', 'sua',      'Trứng, sữa, đậu', 'hộp',   'cool',   NULL, NULL, NULL, NULL),
    (9,  'Đậu phụ',              'dauphu',   'Trứng, sữa, đậu', 'miếng', 'cool',   TRUE, 3,    NULL, NULL), -- [ƯL]
    (10, 'Rau muống',            'raumuong', 'Rau củ',          'bó',    'cool',   NULL, NULL, NULL, NULL),
    (11, 'Cà chua',              'cachua',   'Rau củ',          'g',     'cool',   TRUE, 7,    60,   3),    -- mát 1 tuần [ACES]; đá 2 tháng [VT]; kệ [ƯL]
    (12, 'Hành tây',             'hanhtay',  'Rau củ',          'củ',    'pantry', TRUE, 60,   300,  30),   -- [VT]
    (13, 'Hành lá',              'hanhla',   'Rau củ',          'g',     'cool',   TRUE, 5,    300,  1),    -- mát 5 ngày [ACES]; đá [VT]; kệ [ƯL]
    (14, 'Khoai tây',            'khoaitay', 'Rau củ',          'g',     'pantry', TRUE, 7,    NULL, 30),   -- [VT]
    (15, 'Cà rốt',               'carot',    'Rau củ',          'củ',    'cool',   TRUE, 14,   300,  3),    -- mát, đá [VT]; kệ [ƯL]
    (16, 'Bí đỏ',                'bido',     'Rau củ',          'g',     'pantry', TRUE, 30,   300,  14),   -- quả nguyên [VT]
    (17, 'Cải ngọt',             'caingot',  'Rau củ',          'bó',    'cool',   NULL, NULL, NULL, NULL),
    (18, 'Tỏi',                  'toi',      'Rau củ',          'củ',    'pantry', TRUE, NULL, NULL, 150),  -- 5-8 tháng [TAMU]
    (19, 'Gừng',                 'gung',     'Rau củ',          'g',     'pantry', TRUE, 14,   NULL, 5),    -- [ƯL]
    (20, 'Nấm rơm',              'nam',      'Rau củ',          'g',     'cool',   TRUE, 1,    300,  NULL), -- mát 1-2 ngày [TAMU]; đá [VT]
    (21, 'Chuối',                'chuoi',    'Trái cây',        'nải',   'pantry', TRUE, 3,    60,   4),    -- mát, đá [VT]; kệ [ƯL]
    (22, 'Cam sành',             'cam',      'Trái cây',        'kg',    'cool',   TRUE, 10,   NULL, 10),   -- [VT]
    (23, 'Táo',                  'tao',      'Trái cây',        'kg',    'cool',   TRUE, 30,   NULL, 21),   -- mát 1 tháng [ACES]; kệ 3 tuần [VT]
    (24, 'Dứa',                  'dua',      'Trái cây',        'quả',   'pantry', TRUE, 5,    300,  2),    -- mát, đá [VT]; kệ [ƯL]
    (25, 'Gạo ST25',             'gao',      'Gạo, mì, đồ khô', 'kg',    'pantry', NULL, NULL, NULL, NULL),
    (26, 'Mì trứng',             'mi',       'Gạo, mì, đồ khô', 'gói',   'pantry', NULL, NULL, NULL, NULL),
    (27, 'Bánh phở khô',         'pho',      'Gạo, mì, đồ khô', 'gói',   'pantry', NULL, NULL, NULL, NULL),
    (28, 'Nước mắm',             'nuocmam',  'Gia vị',          'chai',  'pantry', NULL, NULL, NULL, NULL),
    (29, 'Dầu ăn',               'dauan',    'Gia vị',          'chai',  'pantry', TRUE, NULL, NULL, 180),  -- chưa mở 6 tháng [VT]
    (30, 'Đường',                'duong',    'Gia vị',          'kg',    'pantry', NULL, NULL, NULL, NULL),
    (31, 'Muối i-ốt',            'muoi',     'Gia vị',          'gói',   'pantry', NULL, NULL, NULL, NULL),
    (32, 'Me chua',              'me',       'Gia vị',          'g',     'pantry', NULL, NULL, NULL, NULL)
  ) AS v(pos, name, art, category, unit, loc, needs, cool, freezer, pantry)
  JOIN categories c ON c.name = v.category
  JOIN units u ON u.name = v.unit
 ORDER BY v.pos;

-- Cân nặng trung bình của một củ, quản trị viên sửa được.
INSERT INTO food_conversions (food_id, unit_id, kind, factor)
SELECT f.id, f.unit_id, 'mass', v.grams
  FROM (VALUES ('Hành tây', 150), ('Cà rốt', 100), ('Tỏi', 40)) AS v(name, grams)
  JOIN foods f ON f.name = v.name;
