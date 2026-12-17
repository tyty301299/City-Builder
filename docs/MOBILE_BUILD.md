# Build Android và iOS

Game dùng chung source Godot 4.6 stable cho hai nền tảng, chạy ngang màn hình. Có kéo/chạm/pinch, nút xây/xoay/bán, bố cục theo safe area Android/iOS và lưu khi app xuống nền. Nút Back Android lưu thay đổi và mở menu tạm dừng; bấm tiếp trong menu không thoát app.

## Chuẩn bị trên macOS

1. Tải [Godot 4.6 stable và export templates chính thức](https://github.com/godotengine/godot/releases/tag/4.6-stable). Đối chiếu SHA-512 với `SHA512-SUMS.txt` của release.
2. Giải nén nguyên `Godot.app` vào `build/toolchain/`. Giữ nguyên app bundle để chữ ký executable hợp lệ; không chỉ trích riêng binary đã ký.
3. Tạo file rỗng `build/toolchain/_sc_` để Godot lưu editor settings/templates/khóa debug ngay trong `build/toolchain/editor_data/`. Trên macOS marker nằm **cạnh Godot.app**, không nằm trong `Contents/MacOS/`.
4. Android: cài JDK 17, Android SDK với `platform-tools`, `build-tools` và platform API 35. iOS: cài Xcode và iOS SDK.

```sh
mkdir -p build/toolchain
touch build/toolchain/_sc_
python3 scripts/build.py prepare-template --archive /duong/dan/Godot_v4.6-stable_export_templates.tpz
python3 scripts/build.py doctor
```

`prepare-template` kiểm tra phiên bản TPZ rồi trích `ios.zip`, `android_debug.apk`, `android_release.apk`, `macos.zip` vào `build/toolchain/`. Helper tự tìm `build/toolchain/Godot.app/Contents/MacOS/Godot`; có thể ghi đè bằng `--godot` hoặc `GODOT_BIN`. Tên Godot và templates phải cùng bản 4.6 stable.

## macOS: bản chơi độc lập

```sh
python3 scripts/build.py export-macos
```

Xuất app vào thư mục `build/macos/playtest-<timestamp>/` riêng và ZIP `build/macos/CityBuilder-<version>-macos.zip`. Helper chạy kiểm tra, audit PCK, xác minh hai kiến trúc/chữ ký ad-hoc, giải nén ZIP rồi boot executable từ thư mục rỗng. macOS dùng Compatibility. [Hướng dẫn bản 0.4.10 và lưu tiến trình](MACOS_PLAYTEST.md); đây là bản thử cục bộ, chưa có Developer ID/notarization. Đích phát hành chính vẫn là iOS.

## Android: APK cài thử

```sh
python3 scripts/build.py export-android
python3 scripts/build.py audit-android
```

Đầu ra: `build/android/CityBuilder-debug.apk`, ký bằng khóa **debug** riêng tại `build/toolchain/android-debug.keystore`. Mật khẩu debug tiêu chuẩn `android`, alias `androiddebugkey`; đây không phải khóa phát hành. Helper chạy test Python, import, test game và boot, rồi xuất APK chưa ký trong staging. Bước đóng gói khôi phục XML icon bị Godot 4.6 bỏ sót khi resource ID khớp template, căn chỉnh ZIP, ký, kiểm tra chữ ký/alignment và audit tài nguyên/package/version trước khi bàn giao. Không thay package ID của preset nguồn; các tùy chọn riêng được ghi trong staging tạm và tự dọn sau build.

[Chi tiết sửa tài nguyên Android](ANDROID_RESOURCE_QA.md). `audit-android --apk /duong/dan/file.apk` có thể kiểm tra riêng APK; lỗi tham chiếu file thiếu làm lệnh thất bại, không chỉ ghi cảnh báo. Android hiện là **0.4.10/versionCode 15**; iOS là **0.4.10/build 14**.

APK chứa ARM64 cho điện thoại và x86_64 cho emulator; Android tối thiểu API 24 (7.0), target API 35 theo template 4.6. Android dùng renderer Compatibility (OpenGL ES 3), iOS dùng Mobile. Cấu hình Android được chọn sau khi emulator SwiftShader trả lỗi Vulkan `QueuePresentKHR` và màn hình đen; vẫn cần đo FPS trên điện thoại thật.

Mặc định dùng `~/Library/Android/sdk` và JDK 17 từ `/usr/libexec/java_home`. Có thể chỉ định:

```sh
python3 scripts/build.py export-android \
  --android-sdk /duong/dan/Android/sdk \
  --java-sdk /duong/dan/jdk-17/Contents/Home \
  --package-id com.tencongty.citybuilder
```

Cũng nhận `ANDROID_HOME` / `ANDROID_SDK_ROOT`, `JAVA_HOME` và `CITY_ANDROID_PACKAGE_ID`. Mặc định package prototype là `com.example.citybuilder`. Tự cấu hình SDK chỉ ghi vào editor self-contained trong `build/`, nên lệnh Android yêu cầu engine cục bộ và marker `_sc_` ở trên.

Sau khi bật USB debugging và cho phép kết nối trên Android:

```sh
"$HOME/Library/Android/sdk/platform-tools/adb" devices
"$HOME/Library/Android/sdk/platform-tools/adb" install -r build/android/CityBuilder-debug.apk
"$HOME/Library/Android/sdk/platform-tools/adb" shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p com.example.citybuilder
```

Nếu có nhiều thiết bị, thêm `-s SERIAL` sau `adb`. Với package ID tùy chỉnh, thay giá trị sau `-p`. Giữ khóa debug để cập nhật bản cài thử; không gỡ bản cũ nếu cần giữ save.

Đưa lên Google Play là bước phát hành riêng: dùng Gradle export **AAB**, package ID riêng và khóa release/upload của chủ dự án. Helper hiện xuất APK debug để thử, chưa tự tạo hoặc tải AAB lên store. Xem [hướng dẫn Android Godot 4.6](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_android.html).

## iOS: project Xcode và bản biên dịch chưa ký

### Chạy nhanh trên iPhone Simulator

```sh
./scripts/run_simulator.command
# Hoặc chọn rõ UDID và deadline:
python3 scripts/build.py run-simulator --device 8EE46603-3BE2-4167-B299-15A5FEC917BC --simulator-timeout 240
```

Helper kiểm tra fingerprint source/PCK, export và compile Simulator khi cần, rồi cài/mở **City Builder QA** với bundle ID `com.example.citybuilder.simulatorqa`. App QA có data container riêng với app thường `com.example.citybuilder`, nên tạo save thử không ghi đè thành phố đang chơi. Mỗi lần cài có deadline, chỉ gửi install một lần; sau timeout helper đọc bundle thực tế trước khi quyết định bước tiếp. Helper không erase/reset Simulator, gỡ app hoặc terminate game thường. Log và manifest từng lần ở `build/evidence/ios-simulator/`. `status=launched` chỉ nghĩa là `simctl` trả PID; cần tự thấy menu và thao tác trong Simulator mới được tính là UI/gameplay đã nghiệm thu.

```sh
python3 scripts/build.py export-ios --unsigned
python3 scripts/build.py audit-pack --pack build/ios/CityBuilder.pck
python3 scripts/build.py compile-ios --sdk iphoneos
# Nếu cần kiểm tra biên dịch Simulator:
python3 scripts/build.py compile-ios --sdk iphonesimulator
```

Đầu ra project: `build/ios/CityBuilder.xcodeproj`, payload `.pck` và framework đi kèm. App iPhone sau compile: `build/derived-iphoneos/Build/Products/Debug-iphoneos/CityBuilder.app`. Simulator dùng thư mục `build/derived-iphonesimulator/Build/Products/Debug-iphonesimulator/`.

`--unsigned` dùng `LOCALBUILD` làm placeholder, bundle ID prototype; compile tắt signing và không tạo IPA cài iPhone. Để cài máy thật, dùng Apple Team ID và bundle ID đã chọn:

```sh
python3 scripts/build.py export-ios \
  --team-id ABCDE12345 \
  --bundle-id com.tencongty.citybuilder
```

Từ 0.4.7, export iOS tự chạy `audit-pack`: kiểm tra version/tài nguyên trong PCK từ thư mục dự án rỗng, không thấy source bên ngoài; từ chối fixture rồi boot payload headless. Preset chơi bình thường loại scene/script review; preset UI Review vẫn phục vụ kiểm tra giao diện riêng. `audit-pack --pack ...` có thể chạy độc lập sau khi nhận artifact.

Thay các giá trị ví dụ bằng thông tin thật. Mở project trong Xcode, chọn team trong Signing & Capabilities, chọn iPhone đã kết nối và Run. iOS tối thiểu 15.0. Xem [chi tiết iOS](IOS_BUILD.md) và [tài liệu Godot](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_ios.html).

## Kiểm tra sau build

Log ở `build/reports/`: `tests.log`, `export-android.log`, `android-signature.log`, `export-ios.log`, `xcode-iphoneos.log` và `xcode-iphonesimulator.log` nếu đã chạy lệnh tương ứng. Kiểm tra trên thiết bị: menu/new city, chọn/xây/bán, pan/pinch, safe area, Back Android, chuyển nền/mở lại và khôi phục save. Đo FPS/RAM/nhiệt trên điện thoại mục tiêu trước khi phát hành.

Không đưa `build/`, `.godot/`, khóa ký hoặc provisioning profiles vào Git. Build APK/Xcode và kiểm tra headless không thay thế chơi thử trên điện thoại.
