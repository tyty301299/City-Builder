# iOS Simulator QA — 0.4.10 / build 14

Ngày thực hiện: **16/12/2026**. Agent `city-builder` tiếp tục mốc F theo ưu tiên Simulator. Lượt này xác minh môi trường và thử cập nhật app; **chưa kiểm chứng gameplay của bản 0.4.10 trên Simulator** vì installer không hoàn tất và công cụ UI không gửi được thao tác.

## Đích kiểm tra và gói hiện hành

- iPhone 17, iOS 26.5, UDID `8EE46603-3BE2-4167-B299-15A5FEC917BC`; máy ảo có sẵn, không tạo mới/erase/reset.
- Boot hoàn tất sau khoảng **110 giây**. Phiên công cụ cha quan sát được SpringBoard, wallpaper/widget và icon ứng dụng hệ thống.
- Gói cục bộ `build/derived-iphonesimulator/Build/Products/Debug-iphonesimulator/CityBuilder.app`: **0.4.10/build 14**, bundle `com.example.citybuilder`, executable **x86_64**. PCK nhúng khớp `build/ios/CityBuilder.pck`, SHA-256 `ac11704627d7f6b5137c41ac8e39d682e889f5c70426daf7e522ef4e31a65662`.
- Các kiểm tra **696 game + 8 Python đóng gói** là kết quả từ lượt export trước. Sau đó chỉ đổi cấu hình agent/tài liệu, nên lượt này không chạy lại hoặc gọi chúng là kiểm tra gameplay Simulator.

## Cập nhật giữ dữ liệu

Trước cập nhật, app đã cài là **0.4.7/build 11**. Đọc container dữ liệu xác nhận chưa có file `city-*` hoặc `preferences.cfg`. Lưu inventory trước thao tác; không chỉnh JSON, không gỡ app hoặc xóa container.

Lệnh `simctl install` cập nhật trực tiếp chờ khoảng ba phút mà không trả kết quả. Đã dừng đúng tiến trình `simctl install` do agent tạo (exit 143), giữ nguyên Simulator và dịch vụ installd. Thử lại **một lần** với timeout **90 giây**; kết quả timeout sau **90,04 giây**, không có output. Không thử thêm hoặc reset môi trường.

Scan filesystem bundle sau retry vẫn chỉ có **0.4.7/build 11**, PCK SHA-256 `e26f82e7aaa17187b856ea5c85681439b614e680b7872ad4c169020166261856`. Container dữ liệu ban đầu còn tồn tại, inventory thành phố/preferences vẫn trống. Vì chưa xác nhận được gói mới đã cài, không launch app cũ để nhận là test bản hiện hành.

Phiên cha kiểm tra filesystem độc lập lần cuối lúc **23:02:10 +0700** cùng ngày, vẫn chỉ thấy bundle 0.4.7/build 11 với hash trên; snapshot tại `parent-final-inventory.json`. Trạng thái này là thời điểm quan sát, cần đọc lại trước lượt test sau vì dịch vụ cài đặt của máy ảo có thể tiếp tục xử lý sau khi host `simctl` đã dừng.

Diagnostic `simctl spawn ... log show` hoàn tất trong 26,4 giây, thu 202 dòng của installd trong cửa sổ 5 phút. Lúc **22:56:07**, log ghi `Installing MIInstallableParallelPlaceholder`, Version **14**, ShortVersion **0.4.10**; sau đó nhiều dòng `MICreateCFBundleEnforcingInfoPlistSize: Info.plist missing` trỏ tới ứng dụng/framework của **runtime hệ thống iOS 26.5**, tiếp tục tới **22:59:40**, chưa thấy completion trong cửa sổ đã thu. Đây là quan sát môi trường, chưa đủ chứng minh nguyên nhân timeout hoặc lỗi đóng gói của game; không sửa source hay runtime theo suy đoán này. Timeout/dừng tiến trình simctl phía host không chứng minh giao dịch trong guest đã kết thúc; cần đọc lại app cài trước lần chạy tiếp.

## Giới hạn điều khiển UI

- Phiên agent con: `cua.getApp` và `cua.getState` gặp `Sky Computer Use native pipe startup failed`.
- Phiên cha phục hồi được kết nối, đọc cửa sổ và quan sát SpringBoard. Một lần drag trên canvas SpringBoard trả **`AXError.cannotComplete`**; chưa gửi được thao tác chạm/gesture vào game. Không suy ra rằng toàn bộ CUA ở phiên cha mất kết nối.
- Không dùng AppleScript, input injection, sửa save hoặc fixture gameplay để thay thế thao tác UI. Không có PNG gameplay của bản 0.4.10 trong lượt này.

## Kết quả và bước tiếp theo

| Hạng mục | Kết quả |
|---|---|
| Artifact/version/PCK/kiến trúc | Đã đối chiếu gói cục bộ |
| Boot iPhone Simulator | Đạt, SpringBoard đã hiện |
| Giữ container/save cũ | Container còn; không có file thành phố trước/sau |
| Install cập nhật 0.4.10 | Chưa đạt: chờ và retry timeout |
| Launch/menu của 0.4.10 | Chưa thực hiện trên Simulator |
| Tạo ô QA, xây/hủy, dịch vụ/cư dân | Chưa kiểm chứng bằng UI |
| Pan/pinch/safe area/save/resume | Chưa kiểm chứng bằng UI |
| FPS/RAM/nhiệt điện thoại thật | Ngoài kết quả lượt này |

Đã giữ Simulator mở cho chủ dự án kiểm tra trực tiếp. Bước kế tiếp là xử lý môi trường cài app/điều khiển Simulator, xác nhận app thực tế lên 0.4.10/build 14 rồi mới làm ma trận thao tác. Dự kiến dùng đối số `-- --save-dir=user://simulator-qa/run-20261216` khi launch; **chưa launch và chưa xác nhận iOS chuyển tiếp đối số này**, nên chưa có ô QA gameplay mới được tạo.

Evidence cục bộ: `build/evidence/simulator-qa/artifact-preflight.json`, `environment.json`, `runtime-manifest.json`, `save-inventory-before.json`, `save-inventory-after.json`, `installed-bundles-after.json`, `install-result.json`, `install-retry.log`, `guest-log-result.json`, `guest-installd.log`. Không đổi source, version, signing, TestFlight hoặc trạng thái nghiệm thu mốc F từ kết quả môi trường này.
