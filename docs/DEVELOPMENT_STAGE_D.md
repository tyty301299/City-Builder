# Bước 4 — Nâng cấp nhà và mở đất, 0.4.4 / build 8

Chạm một căn nhà → **Nâng cấp** để xem mẫu mới ngay tại ô cũ. Nút **Đất** bên phải mở bản xem trước toàn khu đất; vùng xanh là đất đang sở hữu, vòng vàng là phần sẽ mua, vùng xám chưa mở. Cả hai thao tác chỉ thay đổi thành phố sau khi xác nhận.

## Nâng cấp nhà

| Chuyển mẫu | Chỗ ở | Phí vận hành / kỳ | Giá nâng cấp | Dân số cao nhất cần đạt |
|---|---|---|---|---|
| A → B | 16 → 32 | 1 → 2 | $170 | 50 |
| B → C | 32 → 50 | 2 → 3 | $250 | 100 |
| C → D | 50 → 80 | 3 → 5 | $400 | 150 |

Giá bằng chênh lệch giá xây hai mẫu. Nâng từ A đến D cộng với giá xây A bằng đúng giá xây D; bán vẫn hoàn 50% giá mẫu hiện tại. Xây tự do và Bản mẫu nâng cấp miễn phí, không cần mốc dân số.

Preview có model vàng và dự báo chỗ ở, vận hành, sức chứa được dịch vụ đáp ứng. Nâng cấp không tự bổ sung đường, điện hoặc nước; nhà chưa nối đường vẫn có cảnh báo. Giữ nguyên tọa độ và hướng, không bán hoặc xóa nhà gốc trong lúc xem trước. Khi xác nhận, kiểm tra lại nguồn, mẫu đích, tiền và điều kiện mở khóa. Nguồn thay đổi thì hủy giao dịch thay vì ghi đè.

Chỉ nhà A/B/C có mẫu kế tiếp; D là mẫu cao nhất. Chưa có nâng cấp trạm dịch vụ/cửa hàng, thời gian chờ, vật liệu hoặc cấp riêng của từng căn nhà.

## Mở rộng đất

Chiến dịch **tạo mới** bắt đầu với 16 × 16 ô. Các ô có tọa độ âm và dương quanh đường vào trung tâm.

| Mở rộng | Ô được thêm | Giá | Dân số cao nhất cần đạt |
|---|---|---|---|
| 16 × 16 → 24 × 24 | 320 | $1.200 | 50 |
| 24 × 24 → 32 × 32 | 448 | $2.400 | 100 |

Mở đất không di chuyển công trình và chỉ thu tiền một lần khi xác nhận. Hủy, thiếu tiền hoặc chưa đạt dân số không thay đổi đất/tiền. Đặt công trình, di chuyển và toàn tuyến kéo đường đều bị chặn nếu có ô ngoài đất sở hữu; gợi ý xây cũng chọn trong khu đã mở. Camera lấy khu đất vào khung hình khi xem trước rồi trở lại góc cũ khi đóng, vào menu hoặc xuống nền; tùy chọn Giảm chuyển động áp dụng cả lúc trở lại.

Xây tự do/Bản mẫu mở đủ 32 × 32 từ đầu. Nút Đất vẫn cho xem phạm vi, ghi **Đã mở hết** và không cho mua lại. Giá và mốc dân số là giá trị prototype trong `content/development.tres`, cần cân bằng qua chơi thử.

## Bản lưu

Schema **4** thêm `plot_tier` (0, 1 hoặc 2). Save schema 1/2/3 được đọc với **toàn bộ 32 × 32 đã mở**, kể cả thành phố cũ chưa xây gì, để không khóa lại đất hoặc làm mất công trình. Giữ các ô lưu, tiền và tiến trình từ mốc Sandbox; không viết lại chỉ vì đọc file.

Save schema 4 phải có tier nguyên hợp lệ; công trình phải nằm trong đất đã mở. Creative phải có tier 2. Dữ liệu thiếu/sai tier hoặc công trình ngoài đất bị từ chối, áp dụng cơ chế backup hiện có. Preview không đi vào save; vào menu/xuống nền sẽ hủy thao tác chưa xác nhận, chỉ lưu trạng thái đã mua/xây.

## Kiểm chứng và phạm vi

- **431 passed, 0 failed**: các kiểm tra trước cùng `tests/development_checks.gd`, gồm giao dịch nâng cấp/mở đất, thiếu tiền, khóa dân số, hủy, nguồn bị thay đổi, lưu/mở, gián đoạn, migration và shader material riêng cho mỗi scene.
- Chiến dịch tự động đi đủ 12 mục tiêu đến 200 cư dân trên cả khu cũ 32 × 32 lẫn khu mới 16 × 16, kiểm tra gợi ý không vượt đất và không âm tiền. Đây là mô phỏng tự động, chưa phải chơi thử với người mới.
- Đã quan sát render thật trên macOS Compatibility. 17 ảnh trong `build/evidence/development-stage-d/` do scene fixture chạy với save riêng, gồm nhà khóa/thiếu tiền/xác nhận, mở đất và xây trên đất mới, nâng cấp miễn phí và đất đầy đủ ở Sandbox.
- Kết quả đóng gói và giới hạn simulator ghi tại [trạng thái triển khai](IMPLEMENTATION_STATUS.md). Chưa nghiệm thu thao tác tính năng mới trên mobile, cảm ứng hai ngón, FPS hoặc thiết bị thật. Chưa đánh dấu toàn bộ mốc D hoàn thành chỉ từ test kỹ thuật; còn cân bằng và lựa chọn đầu tư khác biệt qua chơi thử.

Tái tạo ảnh:

```sh
build/toolchain/Godot.app/Contents/MacOS/Godot \
  --path . --rendering-method gl_compatibility \
  res://scenes/development_review.tscn -- \
  --capture-dir=/duong/dan/City-Builder/build/evidence/development-stage-d \
  --capture-only
```
