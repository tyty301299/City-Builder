# Bản thử di động ngày 19/12/2026

Mốc F, source `83ff0d0`, Godot 4.6 stable, game 0.4.10. Các đường dẫn `build/` bên dưới là kết quả cục bộ. Dùng SHA-256 để phân biệt các lượt dựng lại cùng số phiên bản.

## iPhone ARM64

Đã đối chiếu dấu vân tay source với `build/ios/source-manifest.json` trước khi chạy `python3 scripts/build.py compile-ios --sdk iphoneos` trên project đã export. Xcode 26.5 (17F42) báo **BUILD SUCCEEDED** trong `build/reports/xcode-iphoneos.log`.

- App Debug ở `build/derived-iphoneos/Build/Products/Debug-iphoneos/CityBuilder.app`. Plist ghi `com.example.citybuilder`, phiên bản 0.4.10, build 14. Kiểm tra Mach-O bằng lipo và vtool cho kết quả ARM64, iOS 15.0 trở lên, SDK 26.5.
- PCK nhúng khớp `build/ios/CityBuilder.pck` và manifest, SHA-256 `d1c6f09406290228cbe59076d1b15a7d448df9eaae91a584d85060af4567c695`. Log kiểm tra gói hiện có ghi `CITY EXPORT AUDIT: PASS · 0.4.10`.
- Executable SHA-256 `f1505696ad86d3bd67c2e1e170d5c44eee330c89f205718fb928aecccbaf1d6f`. `codesign` xác nhận app chưa ký.

Preset để trống Apple Team ID, bundle ID vẫn là giá trị mẫu. Bản cài thử bên dưới dùng cấu hình ký tạm ở ngoài repo. Chưa có định danh phát hành riêng, archive Release hoặc TestFlight.

## Android ARM64

Gói `build/android/CityBuilder-debug.apk` khoảng 55 MiB, package `com.example.citybuilder`, phiên bản 0.4.10, versionCode 15. SHA-256 `d4a039be2a857b008f28f1f9f9e2f894b8f3a02830b1e8ea7b93153e11884e09`.

Lượt xuất đầu vượt giới hạn 60 giây của bộ kiểm tra game. Chạy lại `python3 scripts/build.py export-android` sau khi Xcode kết thúc đã qua 24 kiểm tra Python, 696 kiểm tra game, boot và xuất APK. Helper xác nhận có manifest, DEX, thư viện ARM64, loại fixture thử và phục hồi XML biểu tượng theo template trước khi ký. Chữ ký debug v2/v3 và kiểm tra căn chỉnh đạt.

Chạy riêng `python3 scripts/build.py audit-android` trên APK cuối cho kết quả đủ 70 file tài nguyên và biểu tượng XML hợp lệ. Bằng chứng nằm ở `build/reports/android-resource-audit.json`, `build/reports/android-signature.log` và `build/reports/android-alignment.log`. Đây là gói cài thử.

## Thiết bị

Sau khi kết nối lại, iPhone 11 chạy iOS 27.2.1 đã ghép đôi, bật Developer Mode. Bản thử cục bộ ở `build/derived-iphone11-local/Build/Products/Debug-iphoneos/CityBuilder.app` dùng tạm định danh và profile của GoodNote theo lựa chọn của chủ máy. Hai ứng dụng dùng cùng định danh sẽ thay thế nhau. Trước khi cài, danh sách ứng dụng trên máy chưa có ID này. Chữ ký hợp lệ và PCK trùng bản ARM64 ở trên. Cấu hình tạm chỉ dùng trên máy phát triển. Cần định danh riêng cho phát hành.

Xcode cài và mở được CityBuilder, PID 836. Chủ máy xác nhận vào game và chạm được. Hai bản sao lấy từ Documents ở thời điểm khác nhau đều có 5 ô đường, 2 nhà, hoàn thành `c1_road` và chưa có dân. Nhà (1, -2) cách đường một ô. Save chính có $9.641, backup có $9.645. Chưa kiểm chứng mở lại trên máy thật. Instruments báo timeout khi kết nối và không tìm thấy tiến trình khi dùng tên, dù devicectl vẫn thấy PID. Chưa có số đo FPS, RAM hay nhiệt từ Instruments. ADB chưa thấy Android.

Lúc 19:28 đã sao chép lại hai file và thử mở từng bản độc lập qua `open_campaign` trên Godot 4.6 headless ở Mac. Cả hai khớp toàn bộ trạng thái lưu sau khi chuẩn hóa thứ tự ô, với $9.613 ở bản chính và $9.617 ở bản dự phòng. Game ghi nhận một nhà kết nối và mục tiêu tiếp theo `c1_homes`. Bản đo riêng đã qua build và xác minh chữ ký trên Mac.

## Đo cục bộ trên iPhone

### Kết quả iPhone 11 ngày 19/12/2026

| Cảnh | Khoảng đo | Lần vẽ/giây | p95 | Bộ nhớ cao nhất trong mẫu | Nhiệt iOS |
|---|---:|---:|---:|---:|---|
| Menu trước chỉnh camera | 162 s | 60,00 | 18,89 ms | 254,9 MiB | nominal |
| Kéo và zoom tự động sau chỉnh camera | 29,92 s | 59,99 | 17,98 ms | 222,3 MiB | nominal |
| Toàn phiên thành phố kể cả sau chuyển động | 41,92 s | 59,99 | 17,96 ms | 242,5 MiB | nominal |

Chạy hai lần với biến môi trường iOS `CITY_QA_SESSION` lần lượt là `save` và `resume`. Lần đầu sao chép save vào `Documents/qa-session`, mở chiến dịch, so trạng thái và ghi lại. Lần sau dùng tiến trình mới và đọc lại file trong thư mục đó. Hai báo cáo đều có `matches` và `saved` bằng true, 7 ô và $9.613. Save gốc khớp từng byte sau thử nghiệm. Mở lại không truyền biến để trở về slot thông thường.

Kịch bản gọi hàm xử lý hai ngón trong 30.003 ms. Lấy các lô đến lần flush cuối chuyển động (1.795 khoảng, 15 mẫu bộ nhớ), có 1 khoảng dài 38,14 ms vượt 33,33 ms. Toàn phiên lấy 24 mẫu bộ nhớ. Đây là cảnh 5 đường, 2 nhà, không có cư dân. Chưa đánh giá tải lớn, nhiệt kéo dài, độ trễ đầu vào phần cứng hoặc FPS hiển thị thực. Bằng chứng cục bộ ở `build/evidence/iphone11-baseline`, `iphone11-motion` và `iphone11-qa-*.json` trong cùng thư mục cha.

### Cảm ứng tự động trên iPhone 11

Ngày 19/12/2026, 12/12 kiểm tra đạt. Kéo và zoom không phát sinh chạm nhầm, độ lệch tâm zoom khoảng 0,0013 pixel trong tọa độ viewport. Hai lần chạm nhanh cùng chỉ số đều được nhận. Hủy đường giữ nguyên trạng thái. Xác nhận thêm ba đoạn đường hết $75, hoàn thành `c1_homes` thưởng $200. Từ 7 ô và $9.613 thành 10 ô và $9.738. Mở lại từ PID 1038 sang 1043 khớp trạng thái đã lưu. Save gốc giống từng byte sau khi quay về menu. Báo cáo cục bộ trong `build/evidence/iphone11-qa-touch.json` và `build/evidence/iphone11-qa-touch-reopen.json`.

### Dựng và đọc báo cáo

Để thử từ sự kiện cảm ứng, chạy bản đo với biến môi trường `CITY_QA_SESSION=touch`. Kịch bản cần save Chiến dịch có thể mở ngay, đủ tiền xây đường và ba ô đất trống (0, -1) đến (0, -3). Mỗi lần chạy sẽ làm mới bản sao trong `Documents/qa-touch`. Không dùng thư mục đó để chơi tiếp. Đọc `qa-touch.json` và yêu cầu đủ 12 mục trong `checks`, tất cả đều đúng. Chạy lại với `CITY_QA_SESSION=touch-reopen` để kiểm tra bản sao đã xây qua lần mở mới. Đối chiếu PID, tiền, số ô, `matches` và `saved` trong `qa-touch-reopen.json`. Cuối cùng mở ứng dụng không truyền biến.

Kịch bản tạm dừng bước mô phỏng kinh tế để tách phí xây và thưởng nhiệm vụ khỏi thu chi định kỳ. Sự kiện `InputEventScreenTouch` và `InputEventScreenDrag` được đưa qua `Input.parse_input_event` để thử cả HUD và bản đồ. Cách này không đo độ trễ từ cảm biến đến màn hình.

Từ bản xuất iOS Debug khớp source, chạy `python3 scripts/prepare_device_probe.py`. Mở project trong thư mục riêng mà lệnh in ra, ký bằng thông tin dành cho bản thử. Bản này bổ sung đo trong tối đa 20 phút hoạt động, ghi đè hai file đo khi khởi động lại. Sao chép `Documents/qa-frames.jsonl` và `Documents/qa-memory.csv` vào cùng thư mục trước khi mở lại. Chạy `python3 scripts/device_metrics.py THU_MUC` để tổng hợp.

Ghi thời gian thực lúc mở save, pan, zoom, xây và hủy. Quan sát ít nhất một lần về nền rồi quay lại. Khoảng cách giữa các tín hiệu Godot `frame_post_draw` đo nhịp vẽ của engine. Cần đo riêng thời điểm hiển thị thực. Mẫu `phys_footprint` và mức nhiệt của iOS lấy mỗi 2 giây khi ứng dụng hoạt động. Mức nhiệt là phân loại hệ thống, không phải độ C. Bản thường không kèm hai bộ đo.
