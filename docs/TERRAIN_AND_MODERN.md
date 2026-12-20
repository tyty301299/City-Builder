# Địa hình, phong cách hiện đại và tính năng mới (20/12/2026)

Chủ dự án yêu cầu nặn đất tự do "như Cities: Skylines hoặc ngon hơn", sau đó muốn toàn bộ game đạt mức game thương mại cả về tính năng lẫn UI/UX. Phong cách được đổi từ "phố Việt tí hon" sang hiện đại kiểu Úc/Anh, và có thêm kỳ quan thế giới. Chữ trong game vẫn là tiếng Việt.

Toàn bộ nằm trên nhánh cục bộ `terrain`, tách từ `visual-refresh`, và chưa push.

## Địa hình nặn tự do

### Lõi — `scripts/city_terrain.gd`, `sprites/ground.gdshader`, `sprites/lake.gdshader`
- Mỗi đơn vị đất có 4 mẫu độ cao, tổng cộng 129×129 mẫu phủ khu đất 32×32.
- Lưới mặt đất được GPU nâng lên theo một texture nửa độ chính xác. Mỗi nét cọ chỉ ghi lại vài texel.
- Ô đã xây, đất chưa mua và viền khu đất được ghim, cọ không làm chúng xê dịch.
- Có 5 loại cọ: nâng, hạ, làm phẳng, làm mượt, đào nước. Ngoài ra có chỉnh mực nước.
- Hoàn tác từng nét cọ. Hoàn tác không bao giờ làm xê dịch đất dưới công trình xây sau nét đó.
- Hồ là một mặt nước ở mực nước. Màu nước theo độ sâu, có bọt sóng ven bờ và gợn sóng.
- Bản lưu nâng lên schema v5 với `terrain` (base64 + zstd, độ phân giải 1 cm) và `water_level`. Bản lưu cũ mở ra là đất phẳng.

### Công trình trên địa hình — `scripts/city_structures_view.gd`, `scripts/city_groundworks.gd`
- GridMap vẫn là dữ liệu ở y = 0 nhưng bị ẩn. `CityStructuresView` vẽ lại thành phố ở đúng độ cao: mỗi loại nhà một MultiMesh, đường được uốn theo đất và gộp theo khối 8×8.
- Đặt nhà lên dốc thì đất tự san thành nền phẳng, nền thoải dần ra đất xung quanh. Việc san đất miễn phí.
- Không xây được trên mặt nước, và không xây được nếu chênh quá cao so với nhà bên cạnh.
- Đường được đắp hoặc xẻ để độ dốc không quá 0,45 mỗi ô. Đường qua nước thành cầu có trụ và lan can; độ cao mặt cầu lưu trong `terrain.decks`.

### Công cụ — `scripts/city_sculpt.gd`, `scripts/terrain_gen.gd`, `scripts/view.gd`
- Nút "Địa hình" ở thanh dưới.
- Có 3 cỡ cọ và 2 mức lực. Vòng cọ đổi màu theo công cụ.
- Mực nước chỉnh bằng thanh kéo dọc. Nước không dâng quá mức làm ngập ô đã xây.
- Một ngón tay để nặn. Hai ngón để kéo, phóng to thu nhỏ, xoay tự do và nghiêng camera trong khoảng 35–70°.
- Thành phố mới có sẵn đồi thoải và một cái ao ở phần đất mua sau. Khu khởi đầu vẫn bằng phẳng.

### Đời sống trên địa hình
- Xe ngóc đầu theo dốc, lên chậm xuống nhanh. Người đi bộ, bong bóng và đồng "+$" bám theo mặt đất.
- Hồ có súng, đàn vịt và thuyền chèo (`scripts/city_lake_life.gd`).

## Phong cách hiện đại

### Nhà, người, xe — `scripts/model_forge.gd` → `models/modern/`
- Nhà được dựng bằng code, có thể tạo lại y hệt: chạy `Godot --headless --path . --script res://scripts/model_forge.gd`.
- Chuỗi lên cấp nhà ở: Nhà vườn (nhà mái hiên kiểu Úc) → Nhà song lập (gạch kiểu Anh) → Nhà liền kề (townhouse 3 tầng) → Chung cư (6 tầng).
- Cửa hàng góc phố có quán cà phê và tiệm rau quả. Trạm điện dùng pin mặt trời và tua-bin gió. Trạm nước có tháp nước và bể.
- Tất cả dùng chung một chất liệu. Màu tường và mái đổi theo vị trí lô đất. Cửa sổ sáng theo biến toàn cục `city_night`.
- Người mặc đồ thường. Xe gồm ô tô, SUV, bán tải, xe giao hàng, xe đạp, xe buýt và rất ít xe máy. Đèn xe sáng ban đêm.
- Mã công trình, giá và chuỗi lên cấp giữ nguyên; chỉ đổi mô hình.

### Thế giới — `scripts/city_scenery.gd`, `scripts/city_daylight.gd`, `scripts/city_street_lamps.gd`
- Ngoại ô:
  - đồng cỏ có cừu, bò và hàng rào
  - trang trại có nhà kho đỏ
  - ruộng lúa mì và cải vàng
  - rừng thông, bạch đàn, sồi
  - thị trấn nhỏ có nhà thờ, tua-bin gió trên đồi
  - đường cao tốc chạy vào tận lối vào thành phố
- Ngày và đêm: một ngày dài khoảng 8 phút, trong đó đêm khoảng 1,5 phút. Màu nắng đổi theo giờ: sáng, trưa, hoàng hôn, chạng vạng, đêm trăng. Đồng hồ ngày đêm chỉ để nhìn, không ảnh hưởng kinh tế.
- Đèn đường dọc các ô đường, có quầng sáng ban đêm.
- Thời tiết có nắng, mây và mưa. Khi mưa: mặt đất ướt và hồ, sông có gợn sóng.

## Tính năng mới
- **Cây cối** (`scripts/city_decorations.gd`):
  - Cọ trồng rừng, cây lẻ, hàng rào, bồn hoa, kèm cục tẩy.
  - Tối đa 4.000 cây, miễn phí. Xây đè lên thì cây tự mất.
  - Lưu trong schema v6.
- **Thống kê** (`scripts/city_stats.gd`): biểu đồ dân số, ngân sách và độ hài lòng, cùng bảng nhu cầu hiện tại. Lịch sử lưu theo thành phố.
- **Chụp ảnh:** ẩn toàn bộ giao diện, camera tự do, chọn giờ và thời tiết, lưu PNG vào máy. Chưa có nút chia sẻ trên iOS.
- **Cài đặt:**
  - âm thanh, tiếng nền
  - giảm chuyển động
  - ngày đêm tự động
  - đồ họa Đẹp / Tiết kiệm pin (tắt bóng đổ, render scale 0,8, giới hạn 30 khung hình/giây)
- **Kỳ quan** (`scripts/landmark_forge.gd` → `models/landmarks/`, tab "Kỳ quan"):
  - 14 công trình: Cối xay gió Hà Lan, Chùa năm tầng Nhật Bản, Cổng Brandenburg, Tháp nghiêng Pisa, Big Ben, Khải Hoàn Môn, Tượng Nữ thần Tự do, Kim tự tháp, Đấu trường La Mã, Nhà thờ Thánh Basil, Tượng Chúa Cứu Thế, Taj Mahal, Nhà hát Opera Sydney, Tháp Eiffel.
  - Mở khóa theo số dân, từ 150 đến 3.000 người. Giá từ 6.000 đến 40.000.
  - Tăng hài lòng cho nhà xung quanh như công viên, và có thu nhập du lịch khi nằm cạnh đường đã nối.
  - Phần du lịch là một khối riêng trong `city_economy.gd`. Thành phố không có kỳ quan thì kinh tế không đổi.

## Kiểm tra
- Lệnh: `python3 scripts/build.py check`. Kết quả: python-tests, import, **CITY CHECKS 1088 passed, 0 failed** và boot đều OK.
- Benchmark (Compatibility, M4) không chậm hơn trước đợt này. p50 lần chạy cuối: small 2,99 ms, full 4,26 ms, services 3,62 ms.
- Các cảnh chụp review (không nằm trong bản export):
  - `terrain_review`, `terrain_build_review`, `terrain_life_review`
  - `sculpt_review`, `look_review`, `world_review`
  - `premium_review`, `landmark_review`

## Chưa làm / cần thiết bị thật
- Chưa chạy trên iPhone thật. iOS Simulator trên Mac chip M không chạy được Godot 4.6 (xem `docs/VISUAL_REFRESH.md`).
- Bong bóng cảnh báo vẫn vẽ đè lên nhà; chỉ ẩn khi ở chế độ chụp ảnh và trồng cây.
- Chụp ảnh chưa có nút chia sẻ trên iOS.
- Đài phun nước, ô công viên và đường vẫn là mẫu Kenney (đã chỉnh màu cho hợp).
- Các file `.glb` nhà Kenney cũ không còn được dùng nhưng chưa xóa.
- Trước khi phát hành, nên đổi tên một số kỳ quan có thể dính thương hiệu (ví dụ Nhà hát Opera Sydney) sang tên chung.
