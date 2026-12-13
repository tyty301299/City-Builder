# Chạy và build prototype iOS

Hướng dẫn build Android/iOS hiện hành: [MOBILE_BUILD.md](MOBILE_BUILD.md). Các số phiên bản Xcode và kết quả ở tài liệu này ghi lại phiên triển khai trước; xem mục cập nhật ngày 13/12/2026 trong [trạng thái triển khai](IMPLEMENTATION_STATUS.md) cho máy và artifact hiện tại. macOS dùng nguyên `build/toolchain/Godot.app`, marker `_sc_` đặt cạnh app.

## Toolchain

- Đã kiểm tra với Godot **4.6.stable.official.89cea1439** và Xcode **27.2 (27B52)**.
- Giữ editor và export templates cùng phiên bản. Template đã lấy từ release chính thức `4.6-stable`.
- Bộ TPZ chính thức có SHA-256: `3b30ac8c1772f25f5dfa5f65922cab0a90e7b960176891237c5772515ebccc46`.
- Bản template có `libgodot.ios.debug.xcframework/ios-arm64_x86_64-simulator/libgodot.a`, nhưng kiểm tra bằng `lipo` cho thấy binary thực tế chỉ là **x86_64**. Đã build được Simulator x86_64; Simulator ARM64 không link được `_main` do thiếu đúng kiến trúc. Thư viện iPhone thực có ARM64 và đã build thành công.
- Preset gốc `export_presets.cfg` giữ Team ID trống và bundle ID prototype. Chưa có thông tin tài khoản/tên game do chủ dự án chốt.

## Chạy game trong Godot

Mở `project.godot` bằng Godot 4.6, bấm F6 khi mở scene chính hoặc F5 để chạy project. Có thể chạy desktop để kiểm tra gameplay; kết quả đó không thay thế kiểm thử iPhone/Simulator.

Màn hình đầu có “Thành phố mới”, “Mở thành phố đã lưu” và “Khám phá thành phố mẫu”. Bản đồ mẫu chủ yếu để ngắm bố cục; bắt đầu mới để đi qua nhiệm vụ theo thứ tự.

## Kiểm tra tự động

```sh
python3 scripts/build.py doctor
python3 scripts/build.py check
```

Có thể chỉ định engine bằng `--godot /đường/dẫn/Godot`, hoặc biến `GODOT_BIN`. Trong phiên triển khai có bản engine cục bộ ở `build/toolchain/Godot`; nó dùng `_sc_` để giữ editor settings và templates trong thư mục build. Binary/toolchain không nằm trong source được quản lý.

```sh
python3 scripts/build.py check --godot build/toolchain/Godot
```

`check` import dữ liệu, chạy scene test không cần màn hình, rồi boot scene chính. Log ở `build/reports/`. Test kiểm tra logic sản xuất và kích thước hình học của HUD; không tự chứng minh đồ họa đã render đúng hay gesture hoạt động trên phần cứng.

## Chuẩn bị template

Cách tiêu chuẩn: trong Godot chọn Editor → Manage Export Templates và cài bản 4.6 stable. Nếu đã có TPZ chính thức, có thể trích riêng iOS template vào toolchain cục bộ:

```sh
python3 scripts/build.py prepare-template --archive /đường/dẫn/Godot_v4.6-stable_export_templates.tpz
```

Helper kiểm tra `version.txt` trong TPZ. Trong phiên triển khai, checksum toàn archive đã được đối chiếu trước khi trích. Với editor thông thường, templates vẫn cần cài đúng nơi Godot tìm kiếm; bản portable tại `build/toolchain/Godot` sẽ được helper chuẩn bị vào thư mục `editor_data/export_templates/4.6.stable` khi export.

## Project kiểm tra không ký

```sh
python3 scripts/build.py export-ios --unsigned --godot build/toolchain/Godot
```

Đầu ra là `build/ios/CityBuilder.xcodeproj` và các thư mục/payload đi kèm. Ở chế độ project-only, Godot 4.6 tạo project đã giải nén ngay bên cạnh đường dẫn `.zip` được truyền vào; không cần chờ một file ZIP. Script copy source vào staging riêng trong `build/`, không thay Team ID hoặc bundle ID của preset nguồn. Toàn bộ logic checks phải qua trước khi export.

Chế độ `--unsigned` dùng bundle ID prototype và chuỗi `LOCALBUILD` rõ ràng là placeholder để vượt yêu cầu trường Team ID không được rỗng của exporter. Nó không tham chiếu tài khoản Apple thật. Khi kiểm tra biên dịch Xcode phải dùng `DEVELOPMENT_TEAM=""` và `CODE_SIGNING_ALLOWED=NO`. Đây chưa phải cấu hình ký/phát hành iPhone.

Sau khi export, mở `.xcodeproj` sinh ra. Với bản local Simulator, chọn scheme game và đích iPhone Simulator phù hợp. Preset đang thử nghiệm iOS tối thiểu 15.0 theo phạm vi SDK Xcode cài trên máy; cần chốt thiết bị hỗ trợ trước phát hành.

Helper chọn kiến trúc theo binary thực trong template, thay vì tin vào tên thư mục/Info.plist. Kiểm tra biên dịch hai đích, chưa install/launch:

```sh
python3 scripts/build.py compile-ios --sdk iphonesimulator
python3 scripts/build.py compile-ios --sdk iphoneos
```

Lệnh Xcode tương đương cho Simulator x86_64:

```sh
env DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild \
  -project build/ios/CityBuilder.xcodeproj -scheme CityBuilder \
  -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/derived-data \
  CODE_SIGNING_ALLOWED=NO DEVELOPMENT_TEAM= \
  IPHONEOS_DEPLOYMENT_TARGET=15.0 ARCHS=x86_64 ONLY_ACTIVE_ARCH=YES build
```

Kết quả compile và run được ghi riêng trong `IMPLEMENTATION_STATUS.md`. Sau khi thay đổi code/dữ liệu Godot cần export lại project/payload trước khi chạy Xcode.

## Bản ký cho iPhone / TestFlight

Sau khi chốt Team ID và bundle ID thật:

```sh
python3 scripts/build.py export-ios --team-id TEAMID_THAT --bundle-id bundle.id.cua.anh
```

Thay hai giá trị mẫu bằng thông tin thực. Mở project xuất ra trong Xcode, chọn team/certificate/profile phù hợp và chạy trên iPhone thật. Sau khi qua kiểm thử mới Archive, kiểm tra bản release và đưa lên TestFlight. Các helper trong repo không tự upload hoặc phát hành.

Không đưa credentials, chứng chỉ, khóa ký hoặc provisioning profiles vào source. `.godot/` và `build/` đã bị bỏ qua trong `.gitignore`; `export_presets.cfg` được giữ để tái tạo cấu hình không chứa bí mật.

## Giới hạn và lỗi môi trường đã gặp

- `simctl` trong môi trường tự động hiện báo CoreSimulator connection invalid/refused. Điều này chặn install/launch/screenshot trên Simulator trong phiên hiện tại.
- Bản Simulator x86_64 không chứng minh chạy native trên Mac Apple Silicon. Cần runtime/hỗ trợ kiến trúc tương ứng, hoặc build template Godot Simulator ARM64 riêng nếu muốn chạy native trên Apple Silicon. Không đổi metadata XCFramework để coi thư viện x86_64 là ARM64.
- Lần chạy desktop có cửa sổ chưa lấy được hình ảnh do kết nối dịch vụ giao diện macOS. Không có ảnh render được dùng làm bằng chứng nghiệm thu.
- Headless Godot báo lỗi lấy system CA certificates trong môi trường hạn chế. Các scene và test vẫn hoàn tất; không có tính năng mạng trong game.
- Không có bản signed iPhone, TestFlight hay App Store được xác nhận. Cần hoàn thiện cấu hình tài khoản và kiểm thử thực trước các bước đó.

Nguồn: [Godot 4.6 release](https://github.com/godotengine/godot/releases/tag/4.6-stable), [export projects](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_projects.html), [export iOS](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_ios.html), nội dung XCFramework trong TPZ đã kiểm tra checksum.
