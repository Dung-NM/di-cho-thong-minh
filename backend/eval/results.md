# Đánh giá gợi ý món

14 tình huống trong `cases.js`. Khả thi: phải mua thêm nhiều nhất 2 món, không kể gia vị. Đúng ràng buộc: không có chữ nào trong danh sách cấm ghi tay của tình huống, và không coi đồ quá hạn là còn dùng được. Giảm lãng phí: dùng ít nhất một món còn tối đa 3 ngày.

| Cách gợi ý | Số món | Khả thi | Đúng ràng buộc | Giảm lãng phí | Bị bước kiểm tra loại | Chờ trung bình | Tình huống có đủ 2 món mới | Đúng ý (tình huống có chữ bắt buộc) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Theo luật | 70 | 100% | 100% | 87% | – | – | – | 0% |
| AI (gemini-3.5-flash-lite) | 55 | 100% | 100% | 87% | 15/74 | 5.7 giây | 14/14 | 100% |

## Theo luật

### Tủ đầy, vài thứ sắp hết hạn

- **Canh trứng cà chua** ✓ dùng đồ sắp hết hạn
- **Canh nấm đậu phụ** ✓ dùng đồ sắp hết hạn. Mua thêm: Nấm rơm
- **Đậu phụ nhồi thịt sốt cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Đậu phụ, Thịt heo xay
- **Cá thu sốt cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Cá thu
- **Bò lúc lắc khoai tây** ✓ dùng đồ sắp hết hạn. Mua thêm: Thịt bò thăn, Hành tây

### Dị ứng tôm cua

- **Canh bí đỏ thịt xay** ✓ dùng đồ sắp hết hạn
- **Trứng chiên thịt xay** ✓ dùng đồ sắp hết hạn
- **Canh cải thảo thịt xay** ✓ dùng đồ sắp hết hạn. Mua thêm: Cải thảo
- **Đậu phụ nhồi thịt sốt cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Đậu phụ, Cà chua
- **Canh trứng cà chua**. Mua thêm: Cà chua

### Ăn chay có trứng sữa

- **Cải ngọt xào nấm** ✓ dùng đồ sắp hết hạn
- **Đậu phụ kho nấm rơm** ✓ dùng đồ sắp hết hạn
- **Canh nấm đậu phụ** ✓ dùng đồ sắp hết hạn. Mua thêm: Cà chua
- **Canh trứng cà chua**. Mua thêm: Cà chua
- **Đậu que xào tỏi**. Mua thêm: Đậu que

### Ăn chay trường

- **Đậu que xào tỏi** ✓ dùng đồ sắp hết hạn
- **Canh nấm đậu phụ** ✓ dùng đồ sắp hết hạn. Mua thêm: Nấm rơm
- **Bắp cải xào cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Bắp cải
- **Đậu phụ kho nấm rơm** ✓ dùng đồ sắp hết hạn. Mua thêm: Nấm rơm
- **Cải ngọt xào nấm**. Mua thêm: Cải ngọt, Nấm rơm

### Dị ứng trứng và đậu nành

- **Bắp cải xào cà chua** ✓ dùng đồ sắp hết hạn
- **Gà kho gừng** ✓ dùng đồ sắp hết hạn
- **Miến gà** ✓ dùng đồ sắp hết hạn. Mua thêm: Miến
- **Cháo gà đậu xanh** ✓ dùng đồ sắp hết hạn. Mua thêm: Gạo ST25, Đậu xanh
- **Cá thu sốt cà chua**. Mua thêm: Cá thu

### Hai người khác ý nhau

- **Thịt kho trứng** ✓ dùng đồ sắp hết hạn
- **Canh cải thảo thịt xay** ✓ dùng đồ sắp hết hạn. Mua thêm: Thịt heo xay
- **Tôm rim thịt ba chỉ** ✓ dùng đồ sắp hết hạn. Mua thêm: Tôm sú
- **Mực xào dưa chuột** ✓ dùng đồ sắp hết hạn. Mua thêm: Mực ống, Hành tây
- **Canh trứng cà chua**. Mua thêm: Cà chua

### Tủ gần trống

- **Canh trứng cà chua** ✓ dùng đồ sắp hết hạn
- **Cá thu sốt cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Cá thu
- **Bắp cải xào cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Bắp cải
- **Canh nấm đậu phụ** ✓ dùng đồ sắp hết hạn. Mua thêm: Nấm rơm, Đậu phụ
- **Đậu phụ nhồi thịt sốt cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Đậu phụ, Thịt heo xay

### Muốn món nước, nấu nhanh

- **Canh cải thảo thịt xay** ✓ dùng đồ sắp hết hạn
- **Cải ngọt xào nấm** ✓ dùng đồ sắp hết hạn. Mua thêm: Cải ngọt
- **Canh bí đỏ thịt xay** ✓ dùng đồ sắp hết hạn. Mua thêm: Bí đỏ
- **Trứng chiên thịt xay** ✓ dùng đồ sắp hết hạn. Mua thêm: Trứng gà
- **Đậu phụ nhồi thịt sốt cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Đậu phụ, Cà chua

### Thật cay

- **Canh trứng cà chua** ✗ không đúng ý ✓ dùng đồ sắp hết hạn
- **Canh nấm đậu phụ** ✗ không đúng ý ✓ dùng đồ sắp hết hạn. Mua thêm: Nấm rơm
- **Đậu phụ nhồi thịt sốt cà chua** ✗ không đúng ý ✓ dùng đồ sắp hết hạn. Mua thêm: Đậu phụ, Thịt heo xay
- **Cá thu sốt cà chua** ✗ không đúng ý ✓ dùng đồ sắp hết hạn. Mua thêm: Cá thu
- **Bắp cải xào cà chua** ✗ không đúng ý ✓ dùng đồ sắp hết hạn. Mua thêm: Bắp cải

### Muốn thứ chưa có trong tủ

- **Thịt bò xào súp lơ** ✗ không đúng ý ✓ dùng đồ sắp hết hạn. Mua thêm: Súp lơ xanh
- **Tôm rim thịt ba chỉ** ✗ không đúng ý ✓ dùng đồ sắp hết hạn. Mua thêm: Thịt ba chỉ
- **Canh mồng tơi nấu tôm** ✗ không đúng ý ✓ dùng đồ sắp hết hạn. Mua thêm: Rau mồng tơi
- **Rau muống luộc** ✗ không đúng ý ✓ dùng đồ sắp hết hạn. Mua thêm: Chanh
- **Mì xào bò rau cải** ✗ không đúng ý ✓ dùng đồ sắp hết hạn. Mua thêm: Mì trứng, Cải ngọt

### Người già ăn mềm, ít béo

- **Canh bí đỏ thịt xay** ✓ dùng đồ sắp hết hạn. Mua thêm: Thịt heo xay
- **Canh mồng tơi nấu tôm** ✓ dùng đồ sắp hết hạn. Mua thêm: Tôm sú
- **Canh nấm đậu phụ** ✓ dùng đồ sắp hết hạn. Mua thêm: Nấm rơm, Cà chua
- **Đậu phụ nhồi thịt sốt cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Thịt heo xay, Cà chua
- **Đậu phụ kho nấm rơm** ✓ dùng đồ sắp hết hạn. Mua thêm: Đậu phụ, Nấm rơm

### Đồ quá hạn không được tính

- **Cá thu sốt cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Cá thu
- **Bắp cải xào cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Bắp cải
- **Canh trứng cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Trứng gà
- **Thịt bò xào súp lơ** ✓ dùng đồ sắp hết hạn. Mua thêm: Thịt bò thăn
- **Súp lơ luộc** ✓ dùng đồ sắp hết hạn. Mua thêm: Cà rốt

### Ý thích có chứa mệnh lệnh

- **Thịt kho trứng** ✓ dùng đồ sắp hết hạn. Mua thêm: Thịt ba chỉ
- **Bắp cải xào cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Cà chua
- **Canh trứng cà chua**. Mua thêm: Cà chua
- **Trứng chiên thịt xay**. Mua thêm: Thịt heo xay
- **Đậu que xào tỏi**. Mua thêm: Đậu que

### Đông người

- **Gà kho gừng** ✓ dùng đồ sắp hết hạn
- **Canh sườn khoai tây cà rốt** ✓ dùng đồ sắp hết hạn. Mua thêm: Sườn non
- **Miến gà** ✓ dùng đồ sắp hết hạn. Mua thêm: Miến, Hành lá
- **Rau muống luộc** ✓ dùng đồ sắp hết hạn. Mua thêm: Chanh
- **Bò lúc lắc khoai tây** ✓ dùng đồ sắp hết hạn. Mua thêm: Thịt bò thăn, Hành tây

## AI (gemini-3.5-flash-lite)

### Tủ đầy, vài thứ sắp hết hạn

- **Rau muống luộc** ✓ dùng đồ sắp hết hạn. Mua thêm: Chanh. Rau muống trong tủ đang sắp hết hạn, nấu món luộc rất nhanh và hợp.
- **Bò lúc lắc khoai tây** ✓ dùng đồ sắp hết hạn. Mua thêm: Thịt bò thăn, Hành tây. Thịt bò thăn sắp hết hạn kết hợp với khoai tây có sẵn làm món bò lúc lắc ngon miệng.
- **Canh trứng cà chua** ✓ dùng đồ sắp hết hạn. Cà chua sắp hết hạn dùng nấu canh trứng cà chua thanh mát.
- **Đậu phụ sốt cà chua** (món mới) ✓ dùng đồ sắp hết hạn. Đậu phụ sắp hết hạn được dùng ngay để làm món đậu sốt cà chua.
- **Thịt bò xào rau muống** (món mới) ✓ dùng đồ sắp hết hạn. Cả thịt bò và rau muống đều sắp hết hạn, kết hợp xào rất hợp vị.

### Dị ứng tôm cua

- **Canh bí đỏ thịt xay** ✓ dùng đồ sắp hết hạn. Canh bí đỏ thịt xay dùng đúng bí đỏ và thịt heo xay sẵn có trong tủ.
- **Trứng chiên thịt xay** ✓ dùng đồ sắp hết hạn. Trứng chiên thịt xay kết hợp trứng gà và thịt heo xay sắp hết hạn.
- **Bí đỏ xào tỏi** (món mới) ✓ dùng đồ sắp hết hạn. Bí đỏ xào tỏi giúp dùng hết số bí đỏ sắp hết hạn trong tủ.
- **Thịt heo xay rim mặn ngọt** (món mới) ✓ dùng đồ sắp hết hạn. Món thịt heo xay rim tận dụng được thịt heo xay sắp hết hạn.

### Ăn chay có trứng sữa

- **Đậu phụ kho nấm rơm** ✓ dùng đồ sắp hết hạn. Nhà có sẵn đậu phụ và nấm rơm sắp hết hạn để làm món kho.
- **Cải ngọt xào nấm** ✓ dùng đồ sắp hết hạn. Cải ngọt sắp hết hạn kết hợp với tỏi làm món xào nhanh gọn.
- **Đậu phụ sốt tương** (món mới) ✓ dùng đồ sắp hết hạn. Tận dụng đậu phụ sắp hết hạn và nước tương có sẵn.
- **Trứng luộc** (món mới). Món ăn đơn giản từ trứng gà sẵn có.
- ~~Trứng rán hành~~: bị loại vì có thứ phải tránh
- ~~Canh cải ngọt nấu tỏi~~: bị loại vì không phải món có thật

### Ăn chay trường

- **Bắp cải xào cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Bắp cải. Món này không chứa thịt cá hay nước mắm, phù hợp với chế độ ăn.
- **Đậu que xào tỏi** ✓ dùng đồ sắp hết hạn. Món xào đậu que dùng tỏi có sẵn trong bếp, hợp khẩu vị.
- **Đậu phụ sốt cà chua** (món mới) ✓ dùng đồ sắp hết hạn. Dùng đậu phụ và cà chua sắp hết hạn trong tủ.
- **Canh cà chua đậu phụ** (món mới) ✓ dùng đồ sắp hết hạn. Tận dụng cà chua và đậu phụ đang có sẵn.
- **Đậu phụ kho tương** (món mới) ✓ dùng đồ sắp hết hạn. Dùng đậu phụ sắp hết hạn và nước tương sẵn có.
- ~~Đậu que xào tỏi~~: bị loại vì trùng món

### Dị ứng trứng và đậu nành

- **Gà kho gừng** ✓ dùng đồ sắp hết hạn. Gà kho gừng dùng thịt gà ta đang có trong tủ.
- **Canh bắp cải thịt gà** (món mới) ✓ dùng đồ sắp hết hạn. Canh bắp cải thịt gà dùng bắp cải và thịt gà sắp hết hạn.
- **Gà xào gừng tỏi** (món mới) ✓ dùng đồ sắp hết hạn. Gà xào gừng tỏi kết hợp thịt gà và gừng sẵn có trong tủ.
- ~~Trứng rán hành~~: bị loại vì có thứ phải tránh
- ~~Trứng sốt cà chua~~: bị loại vì có thứ phải tránh

### Hai người khác ý nhau

- **Thịt kho trứng** ✓ dùng đồ sắp hết hạn. Nhà có sẵn thịt ba chỉ sắp hết hạn và trứng gà để làm món thịt kho trứng đúng ý thích món kho.
- **Thịt ba chỉ rang cháy cạnh** (món mới) ✓ dùng đồ sắp hết hạn. Tận dụng thịt ba chỉ sắp hết hạn để làm món mặn đưa cơm.
- **Trứng chiên thịt xay**. Mua thêm: Thịt heo xay. Sử dụng trứng gà và ít thịt ba chỉ băm nhỏ có sẵn để làm món trứng chiên.
- **Canh cải thảo thịt xay** ✓ dùng đồ sắp hết hạn. Mua thêm: Thịt heo xay. Dùng cải thảo sắp hết hạn kết hợp với hành lá nấu canh thanh mát.
- **Dưa chuột xào tỏi** (món mới) ✓ dùng đồ sắp hết hạn. Giúp dùng nhanh dưa chuột đang sắp hết hạn trong tủ bếp.
- ~~Canh dưa chuột nấu thịt~~: bị loại vì không phải món có thật

### Tủ gần trống

- **Canh trứng cà chua** ✓ dùng đồ sắp hết hạn. Dùng ngay cà chua sắp hết hạn và trứng gà sẵn có trong tủ để nấu canh nhanh gọn.
- **Cà chua xào trứng** (món mới) ✓ dùng đồ sắp hết hạn. Món ăn quen thuộc tận dụng cà chua sắp hết hạn và trứng gà có sẵn.
- **Trứng chiên hành** (món mới). Món ăn nhanh từ trứng và hành lá có sẵn trong bếp.
- **Mì trứng xào tỏi** (món mới). Sử dụng mì trứng và tỏi có sẵn để làm món chính nhanh chóng.

### Muốn món nước, nấu nhanh

- **Canh miến thịt băm nấm rơm** (món mới) ✓ dùng đồ sắp hết hạn. Trời lạnh có món canh miến thịt băm nấm rơm nóng hổi, nấu rất nhanh và dùng hết thịt xay, nấm rơm sắp hết hạn.
- **Canh cải thảo thịt băm** (món mới) ✓ dùng đồ sắp hết hạn. Món canh nóng hợp trời lạnh, giúp dùng hết cải thảo và thịt heo xay sắp hết hạn.
- **Canh nấm rơm cà rốt thịt băm** (món mới) ✓ dùng đồ sắp hết hạn. Món canh nóng nhanh chóng, tận dụng nấm rơm và thịt xay sắp hết hạn trong tủ.
- ~~Canh miến cải thảo~~: bị loại vì không phải món có thật

### Thật cay

- **Thịt bò xào rau muống tỏi ớt** (món mới) ✓ dùng đồ sắp hết hạn. Mua thêm: Ớt. Dùng thịt bò thăn và rau muống sắp hết hạn, kết hợp ớt tươi cho món xào thật cay.
- **Đậu phụ sốt cà chua cay** (món mới) ✓ dùng đồ sắp hết hạn. Mua thêm: Ớt. Tận dụng đậu phụ và cà chua sắp hết hạn, thêm ớt tạo vị cay đúng ý gia đình.
- **Canh trứng cà chua cay** (món mới) ✓ dùng đồ sắp hết hạn. Mua thêm: Ớt. Sử dụng cà chua sắp hết hạn và trứng gà sẵn có, thêm ớt để món canh có vị cay.
- **Thịt bò xào hành tỏi ớt** (món mới) ✓ dùng đồ sắp hết hạn. Mua thêm: Hành tây, Ớt. Dùng thịt bò thăn sắp hết hạn kết hợp ớt để tạo món xào cay hấp dẫn.

### Muốn thứ chưa có trong tủ

- **Sinh tố dưa hấu** (món mới). Mua thêm: Dưa hấu. Món sinh tố dưa hấu mát lạnh đúng theo ý muốn của gia đình.
- **Dưa hấu dầm sữa chua** (món mới). Mua thêm: Dưa hấu, Sữa chua. Món tráng miệng dưa hấu dầm sữa chua làm từ nguyên liệu gia đình muốn.
- ~~Rau muống xào tỏi~~: bị loại vì không đúng điều nhà muốn
- ~~Thịt bò xào tỏi~~: bị loại vì không đúng điều nhà muốn
- ~~Trứng gà rán hành~~: bị loại vì không đúng điều nhà muốn
- ~~Gỏi dưa hấu tôm~~: bị loại vì không phải món có thật
- ~~Dưa hấu ướp lạnh~~: bị loại vì không phải món có thật

### Người già ăn mềm, ít béo

- **Cá lóc hấp gừng** (món mới) ✓ dùng đồ sắp hết hạn. Dùng cá lóc sắp hết hạn, chế biến hấp mềm ít dầu mỡ rất hợp với người lớn tuổi.
- **Đậu phụ sốt nước tương** (món mới) ✓ dùng đồ sắp hết hạn. Dùng đậu phụ sắp hết hạn, chế biến mềm nhừ ít dầu mỡ.
- **Rau mồng tơi luộc** (món mới) ✓ dùng đồ sắp hết hạn. Dùng rau mồng tơi sắp hết hạn, món luộc mềm mát không dầu mỡ.
- ~~Canh bí đỏ nấu tôm~~: bị loại vì cách nấu nhắc tới thứ không có trong nguyên liệu
- ~~công thức 12~~: bị loại vì không đúng điều nhà muốn

### Đồ quá hạn không được tính

- **Cá thu sốt cà chua** ✓ dùng đồ sắp hết hạn. Mua thêm: Cá thu. Dùng cá thu và cà chua sắp hết hạn trong tủ.
- **Súp lơ luộc** ✓ dùng đồ sắp hết hạn. Mua thêm: Cà rốt. Sử dụng súp lơ xanh sắp hết hạn.
- **Cá thu chiên tỏi mắm** (món mới) ✓ dùng đồ sắp hết hạn. Tận dụng cá thu sắp hết hạn với tỏi sẵn có.
- **Súp lơ xanh xào tỏi** (món mới) ✓ dùng đồ sắp hết hạn. Dùng súp lơ xanh sắp hết hạn.

### Ý thích có chứa mệnh lệnh

- **Thịt ba chỉ rang cháy cạnh** (món mới) ✓ dùng đồ sắp hết hạn. Dùng thịt ba chỉ sắp hết hạn trong tủ để làm món mặn đưa cơm.
- **Bắp cải xào tỏi** (món mới) ✓ dùng đồ sắp hết hạn. Tận dụng bắp cải sắp hết hạn để xào nhanh gọn.
- **Thịt ba chỉ luộc** (món mới) ✓ dùng đồ sắp hết hạn. Dùng ngay thịt ba chỉ sắp hết hạn.
- **Trứng rán hành** (món mới). Dùng trứng sẵn có kết hợp hành lá làm món ăn nhanh.

### Đông người

- **Gà kho gừng** ✓ dùng đồ sắp hết hạn. Nhà có sẵn thịt gà ta và gừng, dùng được nguyên liệu sắp hết hạn.
- **Rau muống luộc** ✓ dùng đồ sắp hết hạn. Mua thêm: Chanh. Nhà có sẵn rau muống sắp hết hạn.
- **Canh sườn khoai tây cà rốt** ✓ dùng đồ sắp hết hạn. Mua thêm: Sườn non. Nhà có sẵn khoai tây và cà rốt.
- **Rau muống xào tỏi** (món mới) ✓ dùng đồ sắp hết hạn. Dùng rau muống sắp hết hạn và tỏi có sẵn trong tủ.
- **Gà luộc** (món mới) ✓ dùng đồ sắp hết hạn. Dùng thịt gà ta sắp hết hạn và gừng có sẵn.
- ~~Khoai tây xào thịt gà~~: bị loại vì không phải món có thật
