# Kiểm tra tương tác và bản đồ đầy — 0.4.8 / build 12

Tiếp tục mốc F: sửa hộp xác nhận khi đang chơi, cử chỉ có một ngón trên HUD và kiểm tra giới hạn bản đồ 1.024 ô. Giữ nguyên luật kinh tế, chiến dịch, ba ô lưu và schema 4.

## Hộp xác nhận

- Khi hỏi tạo lại một ô đã có dữ liệu, mô phỏng, điều khiển bản đồ, người/xe và hiệu ứng tạm dừng. Preview cũ và pointer đang nhận bị hủy; các thao tác HUD đến muộn không mở công cụ phía sau hộp thoại.
- Quay lại/đóng hộp xóa yêu cầu tạo lại và tiếp tục phiên cũ. Xuống nền hủy hộp xác nhận; quay lại app không còn một yêu cầu cũ có thể chấp nhận nhầm.
- Back Android đóng hộp trên cùng trước, giữ màn chơi hiện tại; lần Back tiếp theo mới mở menu. Nếu hộp được mở từ menu, đóng hộp vẫn giữ menu và trạng thái tạm dừng.
- Đồng ý giữ đúng ô đã chọn khi mở hộp, kể cả tab menu được đổi sau đó. Chỉ thực hiện một lần; sự kiện xác nhận lặp sau khi đóng không tạo lại thành phố lần nữa.
- Kiểm tra dùng chính nút Đồng ý/Quay lại, ngoài việc đọc trạng thái signal. Godot 4.6 mặc định ẩn AcceptDialog trước khi phát `confirmed`; bản này chủ động đóng trong handler sau khi lấy yêu cầu đang chờ, để không xóa nhầm yêu cầu trước khi xử lý. Đã đối chiếu [mã AcceptDialog 4.6](https://github.com/godotengine/godot/blob/4.6-stable/scene/gui/dialogs.cpp#L125).

## Cảm ứng qua HUD

View theo dõi cả ngón bắt đầu trên HUD, dù Control đã nhận input và không chuyển nó vào bản đồ. Khi một cử chỉ có ngón trên HUD và ngón trên bản đồ:

- Không biến lần nhấc ngón còn lại thành chạm chọn ô.
- Không kéo camera bằng ngón trên bản đồ trong lúc ngón kia đang ở HUD.
- Hủy tuyến đường đang vẽ, không tạo tuyến mới từ một phần của cử chỉ đó.

Hai ngón cùng được bản đồ nhận vẫn pinch bình thường; chạm đơn vẫn chọn ô; các pointer được dọn khi release, cancel, menu hoặc mất focus. Đây là kiểm tra luồng input tự động, chưa thay cho cảm giác pinch trên máy thật.

## Kiểm tra 1.024 ô

Fixture Sandbox lấp toàn bộ 32 × 32 bằng đường, nhà, cây xanh và dịch vụ; giữ bản lưu riêng. Kiểm tra:

- Không có ô trùng hoặc vượt đất; lưu và mở lại đủ 1.024 ô bằng SaveStore thật.
- Bốn lớp dịch vụ vẽ đủ các ô liên quan, tổng ký hiệu ≤ 1.024 và vùng công viên ≤ 1.024 ô, dùng 5 batch.
- Refresh dữ liệu không đổi không dựng lại mesh overlay.
- Giữ giới hạn 6 xe, 12 người đi bộ, 16 nhãn cảnh báo; dự án khu phố tiếp tục tính từ nhà/đài phun nước thật.
- Xem bản đồ không đổi tiền, tiến trình hay công trình.

Số liệu máy đọc được ở `build/evidence/interaction-qa/full-plot.json`. Fixture cố ý có nhiều sức chứa hơn điện/nước để kiểm tra cảnh báo, không dùng để đánh giá cân bằng kinh tế. Chưa có số đo FPS/RAM/nhiệt thiết bị thật.

## Kết quả và evidence

- **599 passed, 0 failed**, thêm 32 kiểm tra trong `tests/interaction_checks.gd`. Đã giữ log trước sửa các lỗi pause/input và log hồi quy nút Đồng ý thật trong `build/evidence/interaction-qa/`.
- Fixture native macOS Compatibility trong `scenes/interaction_review.tscn` dùng dữ liệu riêng. Có ảnh khu phố, hộp xác nhận/hủy/xác nhận thành công, bản đồ đầy và lớp Đường/Điện/Công viên; trạng thái modal/lớp dịch vụ được kiểm tra lại sau render trước khi ghi ảnh. Log hoàn tất phải có `INTERACTION NATIVE CHECKS` và không có `FAIL`/script error.
- Fixture ảnh khôi phục trạng thái tổng hợp ngay trước khi chụp, rồi gọi `RenderingServer.force_draw(false)` để hoàn tất khung hình khi cửa sổ bị che. Đây không phải bằng chứng thử mất focus bằng tay. Logic focus/nền app của scene chơi thường được kiểm tra riêng trong `InteractionChecks`; không thay đổi cơ chế pause của bản phát hành.
- Export bình thường tiếp tục loại fixture này. PCK phải qua `audit-pack` từ thư mục rỗng và boot payload; APK kiểm tra nội dung/chữ ký. Xcode và hash artifact ghi tại [trạng thái triển khai](IMPLEMENTATION_STATUS.md).

Tái tạo ảnh:

```sh
build/toolchain/Godot.app/Contents/MacOS/Godot \
  --path . --rendering-method gl_compatibility \
  res://scenes/interaction_review.tscn -- \
  --capture-dir=/duong/dan/City-Builder/build/evidence/interaction-qa \
  --capture-only
```

## Android QA riêng

Đã tạo `CityBuilder_QA` trong `build/qa-avd/` bằng system image API 35/x86_64 có sẵn. Không sửa, xóa hoặc boot lại AVD KmmBase cũ. Profile mới dùng màn 720 × 1280, port 5562, không snapshot.

Host GPU báo GLES 3.0 và cảnh báo API 35 cần GLES 3.1, nên đã dừng profile mới rồi chạy bằng driver `software` theo trợ giúp emulator. Guest boot xong (`sys.boot_completed=1`), cài APK 0.4.7 thành công và gửi intent mở game thành công. Sau khi đóng hướng dẫn fullscreen, màn hình hiện **“Process system isn't responding”**. `dumpsys activity lastanr` không ghi nhận một ANR ứng dụng; không suy ra stack lỗi game từ hộp thoại hệ thống này.

Ảnh `android-047-system-state.png`, `android-047-launched.png` và chẩn đoán `android-last-anr.txt` được giữ trong evidence. Đã đóng emulator QA sau khi ghi nhận lỗi; chưa thử UI 0.4.8 trên Android và chưa tính đây là kiểm chứng gameplay. Không seed save giả, không sửa luật game hay tắt giám sát ANR để che môi trường lỗi.

Mốc F còn chơi thử người mới, cảm ứng/hiệu năng trên thiết bị thật và bản iOS ký. Apple Team ID/bundle ID vẫn chờ chủ dự án chọn; bản iPhone hiện chỉ compile chưa ký.
