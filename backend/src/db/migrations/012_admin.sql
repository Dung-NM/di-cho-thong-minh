-- Quản trị viên duyệt thực phẩm riêng và công thức người dùng tự nhập.

-- 'new' là chưa xem. Ẩn hay không vẫn do hidden_at quyết định như ở danh mục chung.
ALTER TABLE foods ADD COLUMN review VARCHAR(10) NOT NULL DEFAULT 'new' CHECK (review IN ('new', 'ok', 'hidden'));
ALTER TABLE recipes ADD COLUMN review VARCHAR(10) NOT NULL DEFAULT 'new' CHECK (review IN ('new', 'ok', 'hidden'));
-- Lý do ẩn, hiện cho người trong nhà để họ sửa lại.
ALTER TABLE recipes ADD COLUMN review_note VARCHAR(200);
CREATE INDEX foods_review ON foods (review) WHERE household_id IS NOT NULL;
CREATE INDEX recipes_review ON recipes (review) WHERE household_id IS NOT NULL;
