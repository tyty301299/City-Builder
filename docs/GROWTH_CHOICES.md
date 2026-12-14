# Gợi ý lựa chọn phát triển — 0.4.9 / build 13

Khi mục tiêu Chiến dịch đang cần thêm chỗ ở, chạm thẻ mục tiêu bên trái để so sánh các cách phát triển đang mở khóa. Thẻ **Phát triển khu phố** xuất hiện khi có ít nhất hai phương án hợp lệ:

- **Xem xây thêm:** mẫu nhà, giá xây, số chỗ và phí vận hành thêm; dùng một ô trống cạnh đường trên đất đã sở hữu.
- **Xem nâng cấp:** mẫu cũ → mới, giá chênh lệch, số chỗ và phí vận hành thêm; giữ ô cũ. Gợi ý chọn một nhà đã nối đường, có mẫu tiếp theo mở khóa, ưu tiên giá nâng thấp nhất rồi tọa độ ổn định.
- **Xem mở đất:** kích thước hiện tại → tiếp theo, giá và số ô mới. Thẻ ghi rõ đây là đất trống, cần xây thêm đường/nhà; không tự cộng dân hoặc sức chứa.

Ví dụ ở checkpoint 64 cư dân: xây một nhà B **$350 / +32 chỗ / +$2 vận hành mỗi kỳ**, nâng nhà A → B **$170 / +16 chỗ / +$1 mỗi kỳ**, hoặc mở 16×16 → 24×24 **$1.200 / +320 ô**. Đây là giá/công suất lấy từ Resource và phương án thật, không có bảng giá riêng trong UI.

## Chọn, xem trước và hủy

Chọn một thẻ chỉ mở công cụ xem trước hiện có: Xây, Nâng cấp hoặc Đất. Vẫn cần nút xác nhận chính để mua; có thể đổi vị trí nhà mới hoặc hủy. Khi thiếu tiền vẫn xem được phương án, còn nút mua bị khóa theo giá hiện tại. Thẻ không đặt cọc hoặc ghi thay đổi vào bản lưu.

Mô phỏng tiếp tục trong lúc so sánh. Tiền, mốc mở khóa và lựa chọn được làm mới khi thành phố cập nhật; nút không bị dựng lại sau mỗi tick. Nếu công trình hoặc phương án đã đổi mà sự kiện chọn cũ đến muộn, game yêu cầu xem lại. Khi xác nhận mua, Builder tiếp tục kiểm tra ô, giá, mẫu nhà gốc, đất và điều kiện mở khóa.

Đóng bằng ×, Escape hoặc Back Android. Back đầu tiên giữ màn chơi; lần sau mới mở menu. Vào menu, xuống nền, xác nhận tạo lại, mở danh mục/dịch vụ/dự án, xem công trình hoặc Ngắm phố sẽ đóng thẻ. Sự kiện chọn đến sau khi đóng không mở công cụ phía sau.

## Thứ tự hướng dẫn

- Đang thiếu điện/nước cho sức chứa hiện có: gợi ý dịch vụ cần khôi phục trước, không mở thẻ đầu tư thêm nhà.
- Đã đủ sức chứa cho mục tiêu và đang chờ cư dân/kỳ thu: không yêu cầu mua thêm.
- Chưa đủ điều kiện mở khóa, không có ô nhà mới phù hợp hoặc đã mở hết đất: chỉ đưa ra các phương án còn phù hợp. Nếu chưa có hai lựa chọn, giữ luồng gợi ý công trình/đường hiện có.
- Sandbox giữ cách xây tự do; chiến dịch đã hoàn thành không có mục tiêu đầu tư mới bắt buộc. Người chơi luôn có thể tự chọn công trình, nâng nhà hoặc nút Đất ngoài gợi ý.

Giữ luật kinh tế, 12 mục tiêu, ID lời nhắn, ba ô lưu và **schema 4**. Save 0.4.8 tiếp tục đọc được; không có trường dữ liệu lựa chọn UI mới trong save.

## Kiểm chứng

**685 passed, 0 failed**, thêm 47 kiểm tra so với mốc 638. Bao gồm so sánh không làm đổi dữ liệu, ba nút mở preview thật, hủy, thiếu tiền, trả đúng một lần, mẫu gốc đổi, catalog đảo thứ tự, Escape/Back/menu/nền và sự kiện đến muộn. Thẻ/nút vừa viewport landscape 667×375, 844×390 và 1280×720 theo hệ tọa độ giao diện Godot.

Phiên chiến dịch 900 giây mô phỏng đã đi qua luồng mới và chọn các phương án hiển thị; hai tuyến đầu tư thủ công trong harness tiếp tục hoàn thành chiến dịch. Đây chưa phải chơi thử người mới hoặc kiểm tra touch trên điện thoại thật.

Fixture `scenes/growth_review.tscn` dùng checkpoint kiếm được của [hai tuyến đầu tư](INVESTMENT_QA.md), dữ liệu riêng. Năm ảnh native macOS Compatibility trong `build/evidence/growth-choices/`: thẻ lựa chọn, ba preview và thiếu tiền. Chờ GridMap/bố cục hoàn tất trước ảnh; khôi phục trạng thái tổng hợp sau sự kiện focus. Log sạch có `GROWTH NATIVE CHECKS`. Ảnh không thay cho thử focus/cảm ứng bằng tay.

```sh
python3 scripts/build.py check
build/toolchain/Godot.app/Contents/MacOS/Godot \
  --path . --rendering-method gl_compatibility \
  --log-file build/reports/growth-review-engine.log \
  res://scenes/growth_review.tscn
```

APK/PCK bình thường loại fixture và test. Payload phải chứa `city_growth_choices.gd`/`city_growth_panel.gd`, qua audit độc lập và boot. Build và giới hạn mobile tại [trạng thái triển khai](IMPLEMENTATION_STATUS.md); mốc C/D/F vẫn còn chơi thử, iOS ký và đo trên thiết bị thật.

Đã xuất APK và payload iOS **0.4.9/build 13**, qua kiểm tra nội dung/chữ ký/audit/boot. Xcode biên dịch thành công ARM64 và Simulator, đối chiếu Plist/PCK nhúng; vẫn chưa ký/cài iPhone hoặc kiểm tra touch Android. Manifest/hash của mốc này nằm cùng thư mục ảnh. Cảnh báo XML icon thiếu trong APK build 13 đã được [sửa và kiểm tra lại ở Android versionCode 14](ANDROID_RESOURCE_QA.md); iOS giữ build 13, icon launcher vẫn cần nghiệm thu trên máy thật.
