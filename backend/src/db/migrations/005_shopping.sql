-- Đi chợ (FR-03, FR-05, BR-07, BR-13).

-- Danh sách nháp đã xóa còn giữ lại một lúc để hoàn tác.
ALTER TABLE shopping_lists ADD COLUMN deleted_at TIMESTAMPTZ;

ALTER TABLE shopping_items ADD COLUMN version INTEGER NOT NULL DEFAULT 1; -- chống hai người sửa đè lên nhau

-- Mã của lần đánh dấu, do điện thoại đặt. Sửa hay bỏ đánh dấu phải nêu đúng mã này,
-- nên việc gửi muộn của người này không đụng tới lần đánh dấu của người khác.
ALTER TABLE shopping_items ADD COLUMN bought_key VARCHAR(64);
UPDATE shopping_items SET bought_key = 'cu-' || lpad(id::text, 8, '0') WHERE bought_at IS NOT NULL;
ALTER TABLE shopping_items ADD CHECK ((bought_at IS NULL) = (bought_key IS NULL));

-- Kết quả của lần gửi, để gửi lại thì nhận đúng câu trả lời cũ (ví dụ mã danh sách vừa tạo).
ALTER TABLE done_requests ADD COLUMN result BIGINT;
