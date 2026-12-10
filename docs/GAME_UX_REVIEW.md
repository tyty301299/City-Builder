# UI và trải nghiệm chơi — vòng chỉnh sửa thứ hai

Phạm vi: game xây thành phố Godot trong workspace hiện tại. Không chỉnh project AirPrint.

## Vấn đề và cách xử lý

| Vấn đề trong bố cục cũ | Thay đổi | Lợi ích khi chơi |
|---|---|---|
| Header và bảng xây dựng lớn, luôn phủ bản đồ | Header nổi gọn; danh mục và thanh xác nhận chỉ mở đúng lúc | Dành vùng giữa cho quan sát và kéo bản đồ |
| 17 công trình nằm trên một hàng nút chữ | Chia Đường sá / Nhà ở / Kinh tế / Dịch vụ / Cảnh quan; thêm mô hình xem trước | Người mới tìm đúng nhóm và nhận ra công trình trước khi đặt |
| Nhiệm vụ là đoạn chữ, không dẫn tới thao tác | Nhiệm vụ có tiến độ và mở nhóm công trình liên quan khi bấm | Biết bước tiếp theo và bắt đầu ngay |
| Mục tiêu tăng dân số có thể hướng người chơi xây thêm nhà khi đang thiếu điện/nước | Khi dịch vụ thiếu, nhiệm vụ dẫn sang Dịch vụ và giải thích nguyên nhân | Tránh tiêu tiền vào nhà chưa hoạt động được |
| Xác nhận/hủy và bảng catalog cùng chiếm chỗ | Chọn công trình sẽ thu catalog, giữ một thanh đặt công trình | Tập trung vào vị trí trên bản đồ và một hành động chính |
| Khó thấy chi phí và kết quả tức thời | Giá ở thẻ, giá ở nút Xây; số tiền hoàn ở nút Bán; thông báo sau thao tác | Quyết định rõ ràng, thấy ngay tác động lên ngân sách |
| Hủy có thể để lại ô được chọn và mở thông tin lại | Hủy xóa trạng thái chọn và trở về khám phá | Thao tác có kết quả dễ đoán |
| Nút Lưu/Mở/camera cạnh tranh với xây dựng | Lưu/Mở vào menu; camera gom sát mép phải | Giảm nhiễu và giữ thao tác xây dựng ở cùng một vùng |

## Hệ thống thị giác

Giữ màu xanh của game, kết hợp bề mặt kem sáng để dễ đọc trên bản đồ. Dùng một màu xanh cho hành động chính, đỏ cho bán/lỗi và màu trung tính cho thao tác phụ. Icon cùng nét; các số liệu có nhãn riêng; thông báo lỗi nằm cạnh nút hành động.

Nút giữ vùng chạm tối thiểu 84 đơn vị trên canvas 1280 × 720. Mô hình minh họa dùng chính tài nguyên của game, render một lần trong SubViewport riêng; không tạo lại hàng loạt mỗi frame. Cần tiếp tục đo chi phí GPU trên iPhone thật.

## Luồng dành cho người mới

1. Thành phố mới có ba ô đường và ngân sách ban đầu.
2. Bấm nhiệm vụ để mở nhóm đường, xem hình/giá rồi chọn.
3. Bảng công trình tự thu lại; chạm đất để xem vị trí và lý do hợp lệ/không hợp lệ.
4. Bấm Xây để xác nhận hoặc Hủy để trở về bản đồ; kéo/pinch không mua công trình.
5. Theo nhiệm vụ sang nhà ở và dịch vụ; nhìn dân số, hài lòng và thu/chi để điều chỉnh.

## Kiểm tra và giới hạn

Đã kiểm tra logic/layout bằng Godot headless, gồm luồng danh mục, chọn thẻ, hủy không mất tiền, nút xây chưa chọn ô, nhiệm vụ mở đúng nhóm và chuyển sang dịch vụ khi thiếu công suất. Toàn bộ test hiện hành nằm ở `tests/verify_game.gd`; log ở `build/reports/`.

Đây không phải bằng chứng đã quan sát hình ảnh trên iPhone. Bản macOS UI Review là fixture dùng bản đồ mẫu và save riêng để tạo ảnh các trạng thái overview/catalog/placement/menu/wide nếu môi trường render cho phép. Không dùng ảnh mẫu hoặc headless để kết luận đã kiểm tra cảm giác chạm, readability thực tế, safe area hoặc hiệu năng trên thiết bị.

Build xem thử mới: `build/macos/CityBuilderPreviewV2.app`. Preset UI Review là bản phục vụ kiểm tra riêng; bản game bình thường vẫn vào menu và dùng luồng chơi thực.
