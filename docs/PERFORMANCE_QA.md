# Đo tải cập nhật và render — mốc F

Game vẫn ở **0.4.8/build 12**. Đây là công cụ phát triển bổ sung, chưa thay đổi luật game hoặc chất lượng hình ảnh của bản chơi.

## Chạy bài đo

```sh
python3 scripts/build.py benchmark
python3 scripts/build.py benchmark --frames 600
```

Cần renderer native; không dùng headless hoặc Simulator để nghiệm thu hiệu năng điện thoại. Số mẫu mỗi cảnh từ 60 đến 1.800, mặc định 300. Mỗi lần chạy có thư mục riêng tại `build/evidence/performance/run-*/`, gồm `report.json`, toàn bộ mẫu thời gian và ba ảnh render. CLI chỉ nhận kết quả khi đủ ba cảnh, đủ mẫu, có đối tượng render và log hoàn tất; timeout/lỗi không được tính là một lần đo thành công.

## Cách đo và phạm vi

Ba cảnh Sandbox riêng: **64 ô**, **1.024 ô**, **1.024 ô với lớp Điện**. Camera pan/zoom theo cùng hàm thời gian; người và xe chuyển động theo code thật. Mỗi cảnh bỏ 60 bước warmup, sau đó thu 300 mẫu; mỗi bước mô phỏng là 1/30 giây. Dữ liệu, tiến trình và preferences của người chơi không được dùng hoặc ghi đè.

Từng mẫu tính thời gian đồng hồ từ khi gọi cập nhật mô phỏng/người/xe/camera, qua `force_draw(false)` và `force_sync()`. Vòng render tự động bị tắt riêng trong fixture để tránh vẽ hai lần; không chờ swap/vsync. [Godot mô tả hai API này](https://docs.godotengine.org/en/4.6/classes/class_renderingserver.html#class-renderingserver-method-force-draw). Chi phí chờ event loop, công việc deferred, audio và chụp PNG cuối cảnh nằm ngoài mẫu. Focus của hệ điều hành được khôi phục trong fixture để tiếp tục tải tổng hợp; báo cáo ghi số lần khôi phục. Không dùng bài này để kiểm tra pause/resume.

Vì vậy **các số ms là chi phí workload đồng bộ, không phải thời gian khung hình hiển thị hay FPS gameplay**. Không lấy nghịch đảo các số này để công bố FPS. Ngưỡng 33,33 ms chỉ là mốc tham chiếu của dự án; bài đo không tự đánh dấu đạt mục tiêu 30 FPS trên điện thoại.

P50/P95/P99 dùng nearest rank; mean và max giữ cả mẫu chậm. Mẫu gốc được lưu nguyên thứ tự, không cắt outlier. Bộ kiểm tra có dữ liệu chuẩn cho percentile, trung bình, cực đại, mốc 33,33 ms và trường hợp rỗng/một mẫu.

`allocator_bytes_peak_sampled` là bộ nhớ allocator do Godot báo trong debug, **không phải tổng RAM/RSS của ứng dụng**. Số draw call/đối tượng chỉ là đỉnh được lấy mẫu từ monitor, có thể cập nhật trễ. [Giới hạn Performance monitor](https://docs.godotengine.org/en/4.6/classes/class_performance.html). Báo cáo ghi CPU/GPU, hệ điều hành, renderer, viewport và phiên bản engine/game; không ghi định danh thiết bị hoặc gửi mạng.

## Kết quả Mac ngày 14/12/2026

Đợt `run-1797266648354808000`, Godot 4.6/Compatibility, Intel Core i5-1038NG7/Iris Plus, viewport 1280 × 720, 300 mẫu mỗi cảnh sau 60 bước warmup. Báo cáo và PNG nằm trong `build/evidence/performance/`. Cuối mỗi cảnh có 200 dân, 6 xe và 12 người đi bộ.

| Cảnh | P50 | P95 | Chậm nhất |
|---|---:|---:|---:|
| 64 ô | 17,57 ms | 26,78 ms | 145,51 ms |
| 1.024 ô | 23,26 ms | 30,96 ms | 35,42 ms |
| 1.024 ô + Điện | 23,16 ms | 32,46 ms | 41,62 ms |

Mẫu chậm nhất ở cảnh nhỏ được giữ nguyên; một lần chạy chưa đủ kết luận nguyên nhân hoặc độ ổn định. Máy Mac đang chạy ứng dụng khác và bản preview; không coi đây là phòng benchmark cô lập hoặc bằng chứng đã qua mốc F.

## Việc vẫn cần trên mobile

- FPS hiển thị/frame pacing khi pan, pinch và đặt công trình trên Android/iPhone thật.
- Tổng RAM, nhiệt và hành vi khi chạy lâu, mở lại save và gián đoạn.
- Bản iOS ký bằng tài khoản của chủ dự án; Android có môi trường chạy ổn định.

Bài đo này hỗ trợ phát hiện hồi quy trên cùng máy/cấu hình. Cần ghi thêm tải hệ thống và chạy nhiều lần trước khi quy một thay đổi nhỏ cho code game.
