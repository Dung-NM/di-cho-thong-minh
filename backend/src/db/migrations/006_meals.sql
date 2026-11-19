-- Bữa ăn (FR-10, FR-11).

-- Công thức đã xóa còn giữ lại một lúc để hoàn tác; các bữa của nó ẩn theo và hiện lại theo.
ALTER TABLE recipes ADD COLUMN deleted_at TIMESTAMPTZ;
ALTER TABLE recipes ADD COLUMN version INTEGER NOT NULL DEFAULT 1; -- chống hai người sửa đè lên nhau
CREATE UNIQUE INDEX recipes_name ON recipes (household_id, lower(btrim(name))) WHERE deleted_at IS NULL;

ALTER TABLE recipe_ingredients ADD UNIQUE (recipe_id, food_id); -- mỗi thực phẩm một dòng

ALTER TABLE meal_plans ADD COLUMN version INTEGER NOT NULL DEFAULT 1;
ALTER TABLE meal_plans ADD UNIQUE (household_id, plan_date, meal, recipe_id); -- xếp trùng thì báo, không thành hai món
CREATE INDEX meal_plans_recipe ON meal_plans (recipe_id);
CREATE INDEX recipe_ingredients_food ON recipe_ingredients (food_id);
