-- Cùng nhau đi chợ: chủ hộ giao từng món cho người mua; cách bảo quản.

ALTER TABLE shopping_items ADD COLUMN assigned_to BIGINT REFERENCES users(id) ON DELETE SET NULL;

-- Để trống ở món thì dùng câu của loại. Quản trị viên sửa được trong Danh mục.
-- Viết lại ngắn gọn theo các tài liệu đã dẫn ở 003_catalog.sql; số ngày không nhắc ở đây vì đã có cột riêng.
ALTER TABLE categories ADD COLUMN storage_tip VARCHAR(300) CHECK (btrim(storage_tip) <> '');
ALTER TABLE foods ADD COLUMN storage_tip VARCHAR(300) CHECK (btrim(storage_tip) <> '');

UPDATE categories c SET storage_tip = v.tip FROM (VALUES
  ('Rau củ',          'Nhặt bỏ lá dập, để khô rồi cho vào túi hở miệng ở ngăn rau. Sắp nấu mới rửa.'),
  ('Thịt',            'Bọc kín, để tầng dưới cùng của ngăn mát cho nước không nhỏ sang món khác. Chưa ăn trong vài ngày thì chia từng bữa rồi cấp đông.'),
  ('Cá, hải sản',     'Làm sạch, thấm khô, đựng hộp kín ở chỗ lạnh nhất của ngăn mát. Không nấu ngay hôm sau thì cấp đông.'),
  ('Trứng, sữa, đậu', 'Để sâu bên trong ngăn mát, không để ở cánh tủ vì mỗi lần mở tủ lại ấm lên. Mở ra rồi thì đậy kín.'),
  ('Trái cây',        'Quả chưa chín để ngoài cho chín, chín rồi mới cất ngăn mát. Quả đã gọt thì đậy kín và để ngăn mát.'),
  ('Gạo, mì, đồ khô', 'Đựng hộp kín, để nơi khô và mát, tránh chỗ gần bếp. Dùng hết túi cũ rồi mới mở túi mới.'),
  ('Gia vị',          'Đậy kín, để nơi khô, tránh nắng và hơi nóng của bếp.')
) AS v(name, tip) WHERE c.name = v.name;

UPDATE foods f SET storage_tip = v.tip FROM (VALUES
  ('Trứng gà',             'Để nguyên trong hộp ở ngăn mát, đầu to lên trên, không để ở cánh tủ. Không rửa trước khi cất.'),
  ('Đậu phụ',              'Ngâm ngập nước sạch trong hộp đậy kín ở ngăn mát, thay nước mỗi ngày.'),
  ('Sữa tươi không đường', 'Để sâu bên trong ngăn mát, không để ở cánh tủ. Mở hộp rồi thì đậy kín.'),
  ('Rau muống',            'Quấn giấy hơi ẩm rồi cho vào túi hở miệng ở ngăn rau. Sắp nấu mới rửa.'),
  ('Cà chua',              'Quả còn cứng để ngoài cho chín, cuống úp xuống. Chín mềm rồi mới cất ngăn mát.'),
  ('Hành tây',             'Để nơi khô, thoáng và tối. Không để chung với khoai tây vì cả hai nhanh hỏng hơn.'),
  ('Hành lá',              'Để khô, quấn giấy rồi cho vào hộp ở ngăn mát. Thái nhỏ rồi cấp đông thì để được lâu.'),
  ('Khoai tây',            'Để nơi tối, mát và thoáng, không để chung với hành tây. Củ đã mọc mầm hoặc ngả xanh thì bỏ.'),
  ('Cà rốt',               'Cắt bỏ phần lá, cho vào túi ở ngăn rau.'),
  ('Bí đỏ',                'Quả nguyên để nơi khô thoáng. Đã cắt thì bỏ ruột, bọc kín và để ngăn mát.'),
  ('Tỏi',                  'Để nguyên củ nơi khô và thoáng, không bọc túi kín.'),
  ('Gừng',                 'Để khô, bọc giấy rồi cho vào túi ở ngăn mát.'),
  ('Nấm rơm',              'Đựng trong túi giấy ở ngăn mát, không rửa trước khi cất. Nấu càng sớm càng tốt.'),
  ('Chuối',                'Để ngoài, tránh xa các quả khác vì chuối chín làm chúng chín nhanh theo.'),
  ('Táo',                  'Cho vào túi riêng ở ngăn mát, vì táo làm rau quả để cạnh nhanh chín và nhanh úa.'),
  ('Dứa',                  'Quả nguyên để ngoài một hai ngày. Đã gọt thì đựng hộp kín ở ngăn mát.'),
  ('Dầu ăn',               'Đậy kín, để nơi tối và mát, không để cạnh bếp.'),
  ('Giá đỗ',               'Để ráo, đựng hộp kín ở ngăn mát và nấu sớm.'),
  ('Xà lách',              'Quấn giấy cho hút ẩm rồi cho vào hộp ở ngăn rau.'),
  ('Hành khô',             'Để nơi khô và thoáng, không bọc túi kín.'),
  ('Bắp cải',              'Để nguyên bắp trong túi ở ngăn rau. Dùng tới đâu tách lá tới đó thì tươi lâu hơn cắt đôi.')
) AS v(name, tip) WHERE f.name = v.name AND f.household_id IS NULL;
