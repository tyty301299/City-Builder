# Bản đồ dịch vụ — 0.4.5 / build 9

Bấm **Dịch vụ** trên thanh dưới khi đang xem thành phố, rồi chọn **Đường**, **Điện**, **Nước** hoặc **Công viên**. Camera vẫn kéo/zoom và chạm công trình vẫn mở thông tin. Nút × trên thẻ đóng lớp xem.

Đây là phần lớp dịch vụ còn thiếu của mốc C trong [roadmap mobile](MOBILE_GAME_COMPARISON_AND_ROADMAP.md), bổ sung sau mốc D. Chưa triển khai mốc E người/xe/âm thanh/dự án khu phố trong bản này.

## Cách đọc

| Ký hiệu | Màu | Ý nghĩa |
|---|---|---|
| ✓ | Xanh lá | Đã đáp ứng điều kiện của lớp đang xem |
| − | Vàng | Có nguồn nhưng cần thêm công suất hoặc công viên gần hơn |
| × | Đỏ | Chưa nối đường hoặc chưa có nguồn dịch vụ hoạt động |
| + | Xanh dương | Trạm/công viên cung cấp dịch vụ |

- **Đường:** đường phải nối về ô lối vào trung tâm. Nhà, cửa hàng và trạm phải nằm cạnh mạng này; cạnh đường rời mạng chưa đủ. Công viên không bị gán yêu cầu đường vì luật hiện tại tính vùng xanh độc lập.
- **Điện/nước:** hiển thị tổng công suất hoạt động so với toàn bộ sức chứa nhà nối đường. Chỉ trạm cạnh mạng đường mới góp công suất. Khi thiếu một phần, mọi nhà nối đường cùng hiện cảnh báo; không giả định nhà nào được ưu tiên. Nhà rời mạng có lý do thiếu đường trước. Lớp điện không ngụ ý nhà đã có nước và ngược lại.
- **Công viên:** vùng xanh nhạt dùng đúng khoảng cách theo cạnh lưới, tối đa 3 ô, cắt tại đất sở hữu; vùng chồng chỉ vẽ một lần. Nhà nối đường trong vùng có ✓, nhà ngoài vùng có −, nhà rời mạng có ×. Cả công viên chưa cạnh đường vẫn cung cấp vùng xanh theo luật kinh tế hiện hành.

Chạm công trình để xem lý do của chính lớp đang chọn. Thêm, dỡ, chuyển hoặc nâng cấp công trình sẽ tính lại từ kinh tế thật; lớp xem không đổi tiền, dân số, phần thưởng hay quy tắc mô phỏng.

## Trạng thái và dữ liệu

Lớp xem chỉ tồn tại trong phiên hiện tại, không lưu vào JSON và giữ schema 4. Mở danh mục, xem chỉ số, bắt đầu thao tác xây/sửa/mở đất, Ngắm phố, menu, lời nhắn hoặc xuống nền đều đóng lớp xem. Không thể mở lớp xem khi đang có preview chưa xác nhận hoặc trong menu/lời nhắn.

Khi mở, ký hiệu dịch vụ thay nhãn cảnh báo 3D để bớt chồng chữ. Đóng lớp xem phục hồi cảnh báo; Ngắm phố ẩn cả hai. Panel và nút sử dụng hệ UI nhận input trước bản đồ hiện có.

## Kiểm chứng

- **476 passed, 0 failed**: kiểm tra mạng đường, thiếu/mất công suất, vùng công viên theo cạnh lưới và mép đất, giải thích nhà được chọn, cập nhật sau khi thay trạm, dữ liệu không đổi, lưu lại, menu/nền app/Ngắm phố và bố cục 667 × 375, 844 × 390, 1280 × 720.
- Đã quan sát 9 ảnh render thật bằng fixture macOS Compatibility trong `build/evidence/service-layers/`: tổng quan, đường, nhà thiếu đường, điện/nước thiếu công suất, khôi phục nước, vùng công viên, nhà ngoài vùng và Ngắm phố. Fixture có save riêng, không ghi vào ô người chơi.
- Lớp vẽ có 4 batch ký hiệu và 1 batch vùng công viên; tối đa 1.024 ký hiệu và 1.024 ô phủ, không tạo node/nhãn theo từng ô, không xử lý mỗi frame. Chỉ dựng lại khi dữ liệu hiển thị đổi. Đây là giới hạn thiết kế, chưa phải số đo FPS/RAM trên điện thoại thật.
- Kết quả APK và Xcode xem [trạng thái triển khai](IMPLEMENTATION_STATUS.md). Ảnh fixture không thay cho thao tác bằng cảm ứng hoặc chơi thử với người mới; các điều kiện đó của mốc C/D và thiết bị thật vẫn còn mở.

Tái tạo ảnh (mô phỏng bị khóa trong fixture để chụp trạng thái cố định):

```sh
build/toolchain/Godot.app/Contents/MacOS/Godot \
  --path . --rendering-method gl_compatibility \
  res://scenes/service_review.tscn -- \
  --capture-dir=/duong/dan/City-Builder/build/evidence/service-layers \
  --capture-only
```
