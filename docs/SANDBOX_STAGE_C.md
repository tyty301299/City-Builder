# Bước 3 — Xây tự do và ô lưu riêng, 0.4.3 / build 7

Trong menu chọn **Chiến dịch**, **Xây tự do** (Sandbox) hoặc **Bản mẫu**, rồi chọn **Tạo** hoặc **Mở bản lưu**. Menu cho biết ô đang có bản lưu hay chưa. Khi đang chơi, **Tiếp tục hiện tại** và **Lưu hiện tại** áp dụng cho thành phố ghi ở đầu menu; chọn một tab chỉ xem lựa chọn, chưa đổi thành phố.

## Luật của từng cách chơi

| Chế độ | Xây, đường, dỡ bỏ | Công trình mở khóa | Dân cư và dịch vụ | Nhiệm vụ/lời nhắn |
|---|---|---|---|---|
| Chiến dịch | Giá và hoàn tiền như 0.4.2 | Theo dân số cao nhất | Giữ luật hiện có | Giữ 3 chương / 12 mục tiêu |
| Xây tự do | Miễn phí, không thu/chi hoặc hoàn tiền | Toàn bộ 17 loại từ đầu | Nhà cần đường vào, điện và nước; công viên vẫn có tác dụng | Không nhiệm vụ, thưởng hay lời nhắn bắt buộc |
| Bản mẫu | Như Xây tự do, có sẵn bố cục của kit | Toàn bộ | Giữ quy tắc dịch vụ | Không giả lập hoàn thành chiến dịch |

Sandbox dùng cờ chế độ riêng, không dùng số tiền cực lớn làm tiền vô hạn. UI ghi **Miễn phí**, các thẻ và nút xác nhận cùng phản ánh luật này. Lưới đất, ô bị chiếm, xác nhận/hủy và bảo vệ đường vào vẫn áp dụng. Di chuyển miễn phí như trước.

## Ba ô lưu độc lập

| Ô | File trong `user://` | Dự phòng |
|---|---|---|
| Chiến dịch | `city-v1.json` — giữ tên cũ | `city-v1.json.bak` |
| Xây tự do | `city-sandbox-v1.json` | `city-sandbox-v1.json.bak` |
| Bản mẫu | `city-showcase-v1.json` | `city-showcase-v1.json.bak` |

Mở hoặc chuyển ô lưu thay đổi hiện tại trước. Lưu nguồn thất bại thì hủy chuyển; mở/tạo đích thất bại thì giữ thành phố đang chơi. Đích mới được ghi thành công trước khi trở thành thành phố đang mở. Tạo lại ô đã có dữ liệu cần xác nhận đúng tên chế độ và giữ bản trước trong `.bak` của ô đó.

Save schema **3** lưu `play_mode`. Bản schema 1/2 được đọc như **Chiến dịch**, giữ tiền, ô/hướng, tiến trình và lời nhắn đã xem; không viết lại chỉ vì mở hoặc chọn tab. Lần lưu tiếp theo ghi schema 3 và giữ file cũ trong backup. Save cũ từng được tạo từ bản mẫu cũng vẫn được xem là Chiến dịch, vì dữ liệu cũ không có trường phân biệt; không đoán và di chuyển file của người chơi.

File được mở theo đúng chế độ, backup cũng phải đúng chế độ. Không ghi đè một file hợp lệ thuộc chế độ khác. Dữ liệu creative không được chứa tiến trình chiến dịch giả. Khi khởi động lại, menu nhớ chế độ chơi thành công gần nhất; bấm **Mở bản lưu** để tiếp tục. Tùy chọn Giảm chuyển động dùng chung và được giữ khi cập nhật lựa chọn chế độ.

## Kiểm chứng và phạm vi

- **344 passed, 0 failed**, gồm các kiểm tra cũ và bộ riêng `tests/sandbox_checks.gd`: nâng cấp dữ liệu cũ, chọn tab không ghi file, xây/dỡ/đường miễn phí, mở công trình bị khóa trong campaign, mô phỏng cư dân, nguồn/đích ghi lỗi, file khác chế độ, backup và khởi động lại scene.
- Có kiểm tra menu ba chế độ và nút thao tác ở 667 × 375, 844 × 390 và 1280 × 720. Đã quan sát render thật trên macOS: menu, catalog miễn phí, khu phố có cư dân, đường miễn phí, dịch vụ, campaign trả tiền và mở lại Sandbox.
- Ảnh nằm ở `build/evidence/sandbox-stage-c/`, dùng thư mục save fixture riêng. Kết quả APK/iOS và thao tác simulator ghi tại [trạng thái triển khai](IMPLEMENTATION_STATUS.md).
- Android cài được APK nhưng System UI của emulator bị ANR với cả hai driver, nên chưa xác nhận thao tác Sandbox bằng UI mobile ở mốc này. Có bản chạy source trên Mac với save riêng ở `build/preview-sandbox/`.
- Đây là phần Sandbox/slot của mốc C. Chưa có bằng chứng chơi thử 15 phút với người mới, FPS/thiết bị thật, nhiều slot cho mỗi chế độ, đặt tên thành phố, cloud save hoặc lựa chọn tắt luật dịch vụ.

Tái tạo ảnh:

```sh
build/toolchain/Godot.app/Contents/MacOS/Godot \
  --path . --rendering-method gl_compatibility \
  res://scenes/ui_review.tscn -- \
  --capture-dir=/duong/dan/City-Builder/build/evidence/sandbox-stage-c \
  --sandbox-review --capture-only
```
