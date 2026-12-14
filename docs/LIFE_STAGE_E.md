# Mốc E — Thành phố có sức sống, 0.4.6 / build 10

Thêm xe minh họa trên đường, cư dân ở góc sinh hoạt và dự án bố trí khu phố. Nút **Khu phố** trên thanh dưới mở dự án; **Menu → Âm thanh** bật/tắt cả âm nền và phản hồi thao tác.

## Xe và sinh hoạt

- Xe chỉ xuất hiện khi có ít nhất 20 cư dân được hạ tầng đáp ứng và ít nhất 3 ô đường trong mạng nối về lối vào. Tối đa **6 xe**; số lượng tăng theo dân số được đáp ứng, không theo số nhà trống. Model low-poly mới dựng bằng mesh cơ bản, không thêm asset bên ngoài.
- Tuyến xe đi theo các cạnh lưới đã nối, có đoạn quay lại theo cạnh thật; không nối tắt chéo giữa hai đầu tuyến. Sửa/cắt đường thay tuyến ngay; mất hoàn toàn dịch vụ thì dừng hoạt động minh họa bằng cách bỏ xe không còn được hỗ trợ.
- Xe không tính giao thông, chuyến đi, va chạm, việc làm hoặc khách hàng. Thương mại/thuế/dân số vẫn do kinh tế tổng hợp hiện có tính. Phần này không thay mô hình kết nối đường bốn hướng của prototype.
- Tối đa **4 cư dân đứng tụ họp** quanh một đài phun nước cạnh đường, gần ít nhất 3 nhà nối đường và khi có cư dân được dịch vụ đáp ứng. Mất điều kiện thì bỏ nhóm. Đây là minh họa sinh hoạt, không phân bổ cư dân từng nhà hoặc mở thêm phần thưởng.
- Giữ tối đa 12 người đi bộ và 16 nhãn cảnh báo từ bản trước. Không có vật lý hoặc âm động cơ riêng cho mỗi xe. Xe dùng 4 mesh, tắt đổ bóng; tuyến có giới hạn độ dài và chỉ tính lại khi mạng đường đổi.
- Menu/lời nhắn/nền app dừng chuyển động; Giảm chuyển động giữ xe và người đứng yên. Ngắm phố giữ lớp sinh hoạt, ẩn UI/nhãn. Khi mở lại app không cộng quãng đường hoặc mô phỏng thời gian đã tắt.

## Dự án: Góc sinh hoạt chung

Một mục tiêu bố trí **tùy chọn**, độc lập với 12 mục tiêu chiến dịch đang có:

| Điều kiện | Quy tắc |
|---|---|
| Mở dự án | Chiến dịch từng đạt 50 cư dân; Sandbox/Bản mẫu mở sẵn |
| Bố cục | Một đài phun nước cạnh mạng đường nối, phục vụ ít nhất 3 nhà đã nối đường |
| Khoảng cách | Tối đa 3 ô theo cạnh lưới, đúng luật công viên |
| Giá | Theo Resource đài phun nước: hiện $150 xây, $1/kỳ vận hành; creative miễn phí |
| Lợi ích | Phạm vi công viên hiện có, hỗ trợ hài lòng của nhà trong vùng; sinh hoạt minh họa khi có cư dân/hạ tầng |
| Tiến trình | Tính từ bố cục hiện tại; chuyển/dỡ công trình tính lại, không thêm trường save hoặc tiền thưởng dự án |

**Khu phố → Chọn vị trí** tìm một ô trống cạnh đường trong đất sở hữu và phục vụ đủ 3 nhà. Chỉ mở preview đài phun nước; người chơi vẫn có thể đổi ô, xoay, xác nhận hoặc hủy. Nếu chưa có vị trí phù hợp, thẻ thông báo cần thêm nhà/chỉnh bố cục thay vì gợi ý một chỗ không thể đạt yêu cầu.

Xác nhận bằng nút hoặc Enter dùng giao dịch xây bình thường, kiểm tra tiền/ô lần cuối. Xây thành công thì đóng preview để thấy kết quả. Hủy, menu hoặc nền app bỏ preview dự án chưa xác nhận và không trừ tiền. Khi đã đạt, nút chuyển thành **Xem góc sinh hoạt**, chọn chính đài phun nước hiện có thay vì xây thêm.

Một nhịp hiệu ứng/âm báo ghi nhận khi bố cục chuyển sang đạt trong phiên đang chơi. Load thành phố đã đạt không phát lại nhịp này. Công trình vẫn có thể giúp hoàn thành mục tiêu chiến dịch cũ theo quy tắc cũ; không trả thêm tiền chỉ vì mở/đóng thẻ dự án.

## Âm thanh và gián đoạn

- Tái sử dụng âm thanh CC0 đi kèm kit cho nhịp cư dân đầu tiên, hoàn thành mục tiêu và góc sinh hoạt. Âm đặt/xóa/xoay cũ được giữ.
- **Menu → Âm thanh** lưu `audio.enabled` vào `preferences.cfg`, độc lập với ô thành phố và không làm mất tùy chọn Giảm chuyển động. Giá trị sai kiểu được bỏ qua khi đọc.
- Âm nền chỉ chạy khi phiên chơi hoạt động và bật âm thanh. Menu/lời nhắn tạm dừng; xuống nền dừng yêu cầu âm mới và xóa hàng đợi. Tiếp tục không phát bù các âm đã bị bỏ.
- Tối đa 12 trình phát, 24 âm chờ; cache stream để không load lại mỗi lần. Tắt âm xóa hàng đợi và dừng trình phát hiện tại.
- Chế độ headless không tạo playback. Mẫu tối giản đã tái hiện cảnh báo 2 tài nguyên chưa giải phóng khi phát rồi thoát ngay trong Godot headless (4/5 lần); cùng file OGG/node/xóa trì hoãn nhưng không gọi `play()` thoát sạch 5/5. Regression kiểm tra game không khởi tạo playback headless; phần phát âm thật kiểm tra bằng fixture native riêng. Mẫu và log nằm trong `build/diagnostics/audio_exit_probe.gd`, `build/reports/audio-exit-*.log`.

## Save, kiểm tra và phần còn mở

- Giữ schema **4**, ba ô lưu và toàn bộ luật tiền/campaign của 0.4.5. Xe, nhóm sinh hoạt, thẻ dự án và nhịp phản hồi không đi vào JSON. Bản cũ có đài phun nước được đánh giá trực tiếp từ bố cục, không viết lại save chỉ vì đọc.
- **534 passed, 0 failed**: thêm 58 kiểm tra về tuyến xe, giới hạn số lượng, di chuyển/pause/giảm chuyển động, cắt đường/mất dịch vụ, gợi ý dự án/giá/hủy/Enter/menu/nền app, save/load, khóa/mở creative, catalog đảo thứ tự, UI và cài đặt âm thanh.
- Đã quan sát 10 trạng thái render thật macOS Compatibility tại `build/evidence/life-stage-e/`: xe, thẻ dự án, preview, hoàn thành, nhóm sinh hoạt, thay vị trí xe, giảm chuyển động, mất nước, menu âm thanh và tắt âm. Fixture dùng ô lưu riêng và khóa tick mô phỏng. Native smoke kiểm tra âm chờ đạt giới hạn, dừng/xóa hàng đợi, khôi phục trình phát và yêu cầu phát sau resume; chưa có đánh giá chất lượng nghe với người chơi.
- Kết quả APK/Xcode cập nhật tại [trạng thái triển khai](IMPLEMENTATION_STATUS.md). Chưa nghiệm thu cảm ứng mobile, chơi thử người mới, FPS/RAM/nhiệt hoặc iPhone thật; số lượng có giới hạn không thay cho đo hiệu năng.
- Mốc E đã có chức năng để đánh giá. Mốc F cần kiểm chứng rộng trên thiết bị thật, save/resume và chơi thử; bản iPhone ký/TestFlight còn phụ thuộc Apple Team/bundle ID và tài khoản phát hành.

Tái tạo ảnh:

```sh
build/toolchain/Godot.app/Contents/MacOS/Godot \
  --path . --rendering-method gl_compatibility \
  res://scenes/life_review.tscn -- \
  --capture-dir=/duong/dan/City-Builder/build/evidence/life-stage-e \
  --capture-only
```
