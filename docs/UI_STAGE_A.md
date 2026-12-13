# Bước 1 — Giao diện và camera, bản 0.4.1

Triển khai lần lượt từ [roadmap mobile](MOBILE_GAME_COMPARISON_AND_ROADMAP.md), ngày 13/12/2026. Bước này ưu tiên nhìn và thao tác với thành phố; kéo đường và di chuyển công trình là bước tiếp theo.

## Thay đổi trong bản này

| Trước | Sau | Mục đích |
|---|---|---|
| Header lớn kèm bảng mục tiêu cao và năm nhóm công trình luôn hiện | Thanh chỉ số gọn, mục tiêu nhỏ, dock ba nút Xây dựng / Bán / Ngắm phố | Dành phần chính màn hình cho bản đồ |
| Catalog và thanh đặt công trình cùng cạnh tranh chỗ với dock | Mở nhóm công trình khi cần; khi đặt chỉ giữ thanh Xoay / Xây / Hủy | Tập trung vào thao tác hiện tại |
| Thu/chi, lời hướng dẫn và mục tiêu dồn vào một bảng | Bấm thanh chỉ số để xem chi tiết thu/chi, công suất và hướng dẫn | Thông tin vẫn có nhưng không che bản đồ thường xuyên |
| Lưới đất luôn phủ toàn bản đồ | Chỉ hiện lưới khi xây/bán | Khi khám phá, model và các ô nền của kit trở thành phần chính |
| Chưa có cách ngắm không bị bảng UI che | Ngắm phố ẩn HUD, nhãn cảnh báo và nhãn Đường vào; nút Hiện giao diện luôn có | So bố cục và xem thành quả gần cảnh mẫu hơn |
| Về tâm chỉ đưa về tọa độ gốc | Nút ngắm tâm / phím F lấy toàn thành phố vào khung hình | Không lạc góc nhìn sau khi mở bản lưu hoặc di chuyển camera |
| Kéo cảm ứng có thể đi xa hơn giới hạn bàn phím | Kéo và bàn phím dùng cùng giới hạn bản đồ | Camera không trôi vô hạn |
| Menu dùng một mô hình minh họa riêng ở cạnh bảng | Thành phố mẫu làm phông nền 3D, bảng menu gọn hơn | Màn hình đầu giới thiệu đúng tài nguyên của game |

Cảnh nền menu là GridMap riêng: không đi vào map/kinh tế/save của người chơi và được gỡ khi bắt đầu chơi. Các thumbnail catalog chỉ render khi nhóm tương ứng được mở lần đầu, giảm việc render không cần thiết lúc khởi động.

Luật tiền, dân số, điện/nước, phần thưởng chiến dịch và schema save được giữ nguyên. “Ngắm phố” chỉ thay cách hiển thị; mô phỏng vẫn chạy. Menu và hội thoại vẫn tạm dừng mô phỏng như trước. Các thao tác xây qua bàn phím đưa người chơi trở về giao diện thao tác.

## Kiểm tra

- Bộ kiểm tra đạt **212 passed, 0 failed**, bao gồm toàn bộ vòng chiến dịch và lưu/khôi phục. Bổ sung kiểm tra cảnh menu không ghi save, vùng HUD nhỏ, chuyển ngắm/hiện UI, bảng chi tiết không chồng bảng mục tiêu, giới hạn kéo camera và lấy toàn khu đất vào khung hình.
- Kiểm tra bố cục ở 844 × 390, 667 × 375 và 1280 × 720 bằng layout engine. Tiêu chí ít nhất 70% diện tích không bị các cụm HUD khám phá che là mục tiêu nội bộ; không áp dụng cho lúc mở catalog/menu/hội thoại.
- Đã quan sát ảnh render thật trên macOS Compatibility: overview, scenic, catalog, placement, details, menu và màn hình rộng. Đây là kiểm tra hình ảnh, không thay thế chơi thử cảm ứng/FPS trên điện thoại thật.
- Đã cập nhật 0.4.1/build 5 và quan sát menu mới trên Android Emulator API 35 lẫn iPhone 11 Simulator iOS 26.5. iOS Simulator mất nhiều phút để render khung hình đầu bằng OpenGL phần mềm. Bản iPhone ARM64 đã compile nhưng chưa ký/cài máy thật.
- Ảnh cục bộ ở `build/evidence/hud-stage-a/`; log kiểm tra ở `build/reports/tests.log` và `hud-stage-a-capture.log`. Kết quả cuối của build mobile xem thêm [trạng thái triển khai](IMPLEMENTATION_STATUS.md).

Lệnh tái tạo ảnh render, dùng save riêng:

```sh
build/toolchain/Godot.app/Contents/MacOS/Godot \
  --path . --rendering-method gl_compatibility \
  res://scenes/ui_review.tscn -- \
  --capture-dir=/duong/dan/City-Builder/build/evidence/hud-stage-a --capture-only
```

## Phần tiếp theo

Kéo đường và di chuyển công trình được triển khai sau bước UI/camera: cần phân biệt kéo vẽ đường với kéo camera, preview toàn tuyến và tổng giá, xác nhận giao dịch một lần, hủy không mất tiền, giữ map cũ khi chuyển vị trí không hợp lệ. Không ghi nhận hai chức năng này là đã có trong bản 0.4.1.
