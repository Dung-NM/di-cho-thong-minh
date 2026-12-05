-- Dinh dưỡng của thực phẩm có sẵn, tính trên 100 g phần ăn được, để ước tính cho mỗi người ăn.
-- Nguồn: USDA FoodData Central, bộ SR Legacy (4/2018), https://fdc.nal.usda.gov, thuộc phạm vi công cộng. fdc_id là mã để tra lại.
-- edible (phần ăn được sau khi bỏ xương, vỏ) và unit_grams (một quả, một bó, một gói nặng bao nhiêu gam) là số ước lượng, không có trong nguồn trên.
CREATE TABLE food_nutrition (
  food_id    BIGINT PRIMARY KEY REFERENCES foods(id) ON DELETE CASCADE,
  fdc_id     INTEGER NOT NULL,
  kcal       NUMERIC(6, 2) NOT NULL CHECK (kcal >= 0),
  protein    NUMERIC(6, 2) NOT NULL CHECK (protein >= 0),
  fat        NUMERIC(6, 2) NOT NULL CHECK (fat >= 0),
  carb       NUMERIC(6, 2) NOT NULL CHECK (carb >= 0),
  edible     NUMERIC(3, 2) NOT NULL DEFAULT 1 CHECK (edible > 0 AND edible <= 1),
  unit_grams NUMERIC(8, 2) CHECK (unit_grams > 0)
);

INSERT INTO food_nutrition (food_id, fdc_id, kcal, protein, fat, carb, edible, unit_grams)
SELECT f.id, v.fdc_id, v.kcal, v.protein, v.fat, v.carb, v.edible, v.unit_grams
  FROM (VALUES
    ('Thịt bò thăn', 174055, 131, 22.1, 4.08, 0, 1, NULL::numeric), -- Beef, top sirloin, steak, separable lean only, trimmed to 1/8" fat, all grades, raw
    ('Thịt ba chỉ', 167812, 518, 9.34, 53, 0, 1, NULL),             -- Pork, fresh, belly, raw
    ('Sườn non', 167853, 277, 15.5, 23.4, 0, 0.7, NULL),            -- Pork, fresh, spareribs, separable lean and fat, raw; trừ xương
    ('Thịt gà ta', 171447, 215, 18.6, 15.1, 0, 0.68, NULL),         -- Chicken, broilers or fryers, meat and skin, raw; trừ xương
    ('Tôm sú', 175179, 85, 20.1, 0.51, 0, 0.8, NULL),               -- Crustaceans, shrimp, raw; trừ vỏ
    ('Cá lóc', 174186, 95, 16.4, 2.82, 0, 0.6, NULL),               -- Fish, catfish, channel, wild, raw; dùng số của cá da trơn; trừ xương
    ('Trứng gà', 171287, 143, 12.6, 9.51, 0.72, 1, 50),             -- Egg, whole, raw, fresh
    ('Sữa tươi không đường', 171265, 61, 3.15, 3.25, 4.8, 1, 180),  -- Milk, whole, 3.25% milkfat, with added vitamin D
    ('Đậu phụ', 172475, 144, 17.3, 8.72, 2.78, 1, 100),             -- Tofu, raw, firm, prepared with calcium sulfate
    ('Rau muống', 169301, 19, 2.6, 0.2, 3.13, 1, 300),              -- Water convolvulus,raw
    ('Cà chua', 170457, 18, 0.88, 0.2, 3.89, 1, NULL),              -- Tomatoes, red, ripe, raw, year round average
    ('Hành tây', 170000, 40, 1.1, 0.1, 9.34, 1, NULL),              -- Onions, raw
    ('Hành lá', 170005, 32, 1.83, 0.19, 7.34, 1, NULL),             -- Onions, spring or scallions (includes tops and bulb), raw
    ('Khoai tây', 170026, 77, 2.05, 0.09, 17.5, 1, NULL),           -- Potatoes, flesh and skin, raw
    ('Cà rốt', 170393, 41, 0.93, 0.24, 9.58, 1, NULL),              -- Carrots, raw
    ('Bí đỏ', 168448, 26, 1, 0.1, 6.5, 1, NULL),                    -- Pumpkin, raw
    ('Cải ngọt', 170390, 13, 1.5, 0.2, 2.18, 1, 300),               -- Cabbage, chinese (pak-choi), raw; dùng số của cải thìa
    ('Tỏi', 169230, 149, 6.36, 0.5, 33.1, 1, NULL),                 -- Garlic, raw
    ('Gừng', 169231, 80, 1.82, 0.75, 17.8, 1, NULL),                -- Ginger root, raw
    ('Nấm rơm', 168582, 32, 3.83, 0.68, 4.64, 1, NULL),             -- Mushrooms, straw, canned, drained solids; dùng số của nấm rơm hộp
    ('Chuối', 173944, 89, 1.09, 0.33, 22.8, 0.65, 1500),            -- Bananas, raw; trừ vỏ
    ('Cam sành', 169097, 47, 0.94, 0.12, 11.8, 0.73, NULL),         -- Oranges, raw, all commercial varieties; trừ vỏ
    ('Táo', 171688, 52, 0.26, 0.17, 13.8, 0.9, NULL),               -- Apples, raw, with skin (Includes foods for USDA's Food Distribution Program); trừ lõi
    ('Dứa', 169124, 50, 0.54, 0.12, 13.1, 0.5, 1000),               -- Pineapple, raw, all varieties; trừ vỏ
    ('Gạo ST25', 169756, 365, 7.13, 0.66, 80, 1, NULL),             -- Rice, white, long-grain, regular, raw, unenriched
    ('Mì trứng', 169755, 384, 14.2, 4.44, 71.3, 1, 80),             -- Noodles, egg, dry, unenriched
    ('Bánh phở khô', 169742, 364, 5.95, 0.56, 80.2, 1, 200),        -- Rice noodles, dry
    ('Nước mắm', 174531, 35, 5.06, 0.01, 3.64, 1, NULL),            -- Sauce, fish, ready-to-serve
    ('Dầu ăn', 171411, 884, 0, 100, 0, 1, NULL),                    -- Oil, soybean, salad or cooking
    ('Đường', 169655, 387, 0, 0, 100, 1, NULL),                     -- Sugars, granulated
    ('Muối i-ốt', 173468, 0, 0, 0, 0, 1, NULL),                     -- Salt, table
    ('Me chua', 167763, 239, 2.8, 0.6, 62.5, 1, NULL),              -- Tamarinds, raw
    ('Thịt heo xay', 167902, 263, 16.9, 21.2, 0, 1, NULL),          -- Pork, fresh, ground, raw
    ('Cá thu', 173673, 139, 19.3, 6.3, 0, 0.75, NULL),              -- Fish, mackerel, spanish, raw; trừ xương
    ('Mực ống', 174223, 92, 15.6, 1.38, 3.08, 1, NULL),             -- Mollusks, squid, mixed species, raw
    ('Bắp cải', 169975, 25, 1.28, 0.1, 5.8, 1, NULL),               -- Cabbage, raw
    ('Cải thảo', 169979, 16, 1.2, 0.2, 3.23, 1, NULL),              -- Cabbage, chinese (pe-tsai), raw
    ('Rau mồng tơi', 170474, 19, 1.8, 0.3, 3.4, 1, 300),            -- Vinespinach, (basella), raw
    ('Súp lơ xanh', 170379, 34, 2.82, 0.37, 6.64, 1, NULL),         -- Broccoli, raw
    ('Đậu que', 169961, 31, 1.83, 0.22, 6.97, 1, NULL),             -- Beans, snap, green, raw
    ('Dưa chuột', 168409, 15, 0.65, 0.11, 3.63, 1, NULL),           -- Cucumber, with peel, raw
    ('Giá đỗ', 169957, 30, 3.04, 0.18, 5.94, 1, NULL),              -- Mung beans, mature seeds, sprouted, raw
    ('Xà lách', 169249, 15, 1.36, 0.15, 2.87, 1, NULL),             -- Lettuce, green leaf, raw
    ('Hành khô', 170499, 72, 2.5, 0.1, 16.8, 1, NULL),              -- Shallots, raw
    ('Chanh', 168155, 30, 0.7, 0.2, 10.5, 1, 50),                   -- Limes, raw
    ('Bún khô', 169742, 364, 5.95, 0.56, 80.2, 1, 200),             -- Rice noodles, dry; dùng số của bánh phở khô
    ('Miến', 174258, 351, 0.16, 0.06, 86.1, 1, 200),                -- Noodles, chinese, cellophane or long rice (mung beans), dehydrated
    ('Đậu xanh', 174256, 347, 23.9, 1.15, 62.6, 1, NULL),           -- Mung beans, mature seeds, raw
    ('Lạc', 172430, 567, 25.8, 49.2, 16.1, 1, NULL),                -- Peanuts, all types, raw
    ('Nước tương', 174277, 53, 8.14, 0.57, 4.93, 1, NULL)           -- Soy sauce made from soy and wheat (shoyu)
  ) AS v(name, fdc_id, kcal, protein, fat, carb, edible, unit_grams)
  JOIN foods f ON f.name = v.name AND f.household_id IS NULL;
