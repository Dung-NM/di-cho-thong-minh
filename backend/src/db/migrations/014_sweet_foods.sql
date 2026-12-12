-- Vài thứ mà nhiều món chè, sinh tố, bánh quen thuộc phải có. Ký hiệu nguồn như trong 003_catalog.sql và 010_nutrition.sql.
INSERT INTO foods (name, art, category_id, unit_id, default_location, own_days, needs_expiry, days_cool, days_freezer, days_pantry)
SELECT v.name, v.art, c.id, u.id, v.loc, v.own, CASE WHEN v.own THEN TRUE END, v.cool, NULL, v.pantry
  FROM (VALUES
    (1, 'Sữa đặc',    'sua',   'Gạo, mì, đồ khô', 'g',   'pantry', TRUE,  14,   180),       -- [ƯL], hộp chưa mở để kệ
    (2, 'Sữa chua',   'sua',   'Trứng, sữa, đậu', 'hộp', 'cool',   TRUE,  7,    NULL),      -- [ƯL]
    (3, 'Bột năng',   NULL,    'Gạo, mì, đồ khô', 'g',   'pantry', FALSE, NULL::int, NULL::int),
    (4, 'Chuối xanh', 'chuoi', 'Rau củ',          'g',   'pantry', TRUE,  7,    4)          -- [ƯL]
  ) AS v(pos, name, art, category, unit, loc, own, cool, pantry)
  JOIN categories c ON c.name = v.category
  JOIN units u ON u.name = v.unit
 ORDER BY v.pos
ON CONFLICT DO NOTHING;

INSERT INTO food_nutrition (food_id, fdc_id, kcal, protein, fat, carb, edible, unit_grams)
SELECT f.id, v.fdc_id, v.kcal, v.protein, v.fat, v.carb, v.edible, v.unit_grams
  FROM (VALUES
    ('Sữa đặc', 171275, 321, 7.91, 8.7, 54.4, 1, NULL::numeric),    -- Milk, canned, condensed, sweetened
    ('Sữa chua', 171284, 61, 3.47, 3.25, 4.66, 1, 100),             -- Yogurt, plain, whole milk
    ('Bột năng', 169717, 358, 0.19, 0.02, 88.7, 1, NULL),           -- Tapioca, pearl, dry; cùng là tinh bột sắn
    ('Chuối xanh', 168215, 152, 1.25, 0.07, 36.7, 0.65, NULL)       -- Plantains, green, raw; dùng số của chuối nấu; trừ vỏ
  ) AS v(name, fdc_id, kcal, protein, fat, carb, edible, unit_grams)
  JOIN foods f ON f.name = v.name AND f.household_id IS NULL
ON CONFLICT DO NOTHING;
