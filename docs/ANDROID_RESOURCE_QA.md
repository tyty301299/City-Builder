# Kiểm tra tài nguyên APK — Android 0.4.9 / versionCode 14

Ngày 15/12/2026. Đã sửa lỗi APK tham chiếu XML icon không tồn tại, bổ sung audit tài nguyên và xuất bản debug mới. Phiên bản game vẫn **0.4.9**; Android tăng **versionCode 13 → 14**, iOS giữ **build 13** vì không thay source gameplay hoặc payload iOS.

## Tái hiện và nguyên nhân

APK build 13 có `resources.arsc` tham chiếu `res/mipmap-anydpi-v26/themed_icon.xml`, nhưng ZIP không có file đó. `aapt2 dump badging` báo `no such path exists`; audit mới trả lỗi. Template chính thức có cả file lẫn tham chiếu và qua cùng kiểm tra.

[Exporter Godot 4.6](https://github.com/godotengine/godot/blob/4.6-stable/platform/android/export/export_plugin.cpp#L3767) bỏ entry `themed_icon.xml` khi chép template; nếu có ảnh monochrome, nó dùng nội dung đó thay cho `icon.xml`. Bảng tài nguyên vẫn còn tham chiếu tới tên file đã bỏ. Đây là lỗi tính nhất quán của gói xuất, không phải bằng chứng game đã crash trên Android.

## Luồng đóng gói mới

`scripts/build.py export-android` thực hiện:

1. Chạy 8 kiểm tra Python, import, **685 kiểm tra Godot** và boot.
2. Xuất APK **chưa ký** trong staging riêng.
3. Đọc bảng tài nguyên bằng `aapt2`; chỉ sửa trường hợp thiếu đúng XML đã biết. Resource ID của cả năm tài nguyên icon phải khớp template; XML phải là Android binary XML. Nếu thiếu file khác hoặc ID không khớp, dừng build.
4. Tạo ZIP riêng, giữ nguyên dữ liệu của các entry hiện có và thêm XML biên dịch nguyên byte từ template. Không sửa APK đầu vào hoặc template chính thức.
5. Căn chỉnh bằng `zipalign -P 16`, ký bằng khóa debug hiện có, kiểm tra chữ ký và alignment lại.
6. Audit toàn bộ file `res/` được bảng tài nguyên tham chiếu, đọc badging và cả hai binary XML icon; đối chiếu package/version với preset. Chỉ đưa APK đã qua kiểm tra vào đường dẫn bàn giao.

`-P 16` kiểm tra căn trang thư viện trong ZIP 16 KiB; chưa chứng minh chạy trên thiết bị có trang nhớ 16 KiB hoặc hiệu năng thực tế. Không có bước sửa ZIP sau khi ký.

Icon đang hoạt động và tài nguyên gameplay được chép nguyên nội dung. Bản sửa hoàn thiện tham chiếu còn thiếu; chưa bổ sung thiết kế icon monochrome hoặc đổi thương hiệu.

## Kết quả

- **685 kiểm tra game + 8 kiểm tra đóng gói đạt**. Unit tests bao gồm giữ nguyên dữ liệu, từ chối ID/template không tương thích, thiếu file khác, XML không biên dịch và ghi đè đầu vào; gói đã đủ tài nguyên không cần sửa.
- APK mới: `com.example.citybuilder`, **0.4.9/versionCode 14**, ARM64/x86_64. Audit đủ **70 file tài nguyên**, không có tham chiếu thiếu hoặc cảnh báo icon trước đó.
- Cả XML icon đang dùng và XML được khôi phục đọc được bằng `aapt2`. File được khôi phục trùng từng byte template.
- Chữ ký debug v2/v3 và căn chỉnh ZIP qua kiểm tra. SHA-256 chứng thư APK khớp chứng thư trong keystore debug hiện có; package ID được giữ để hỗ trợ cập nhật bản cài thử.
- APK SHA-256: `399c5b81c46d072de986a2bf72a6cf2550f02a95912e5f2928c4a10091975278`.

Evidence tại `build/evidence/android-icons/`: bảng tài nguyên/badging trước và sau, hai cây binary XML, chữ ký và `build-manifest.json`. Manifest 0.4.9/build 13 trong `growth-choices/` là mốc trước lần đóng gói này.

## Tái tạo

```sh
python3 scripts/build.py export-android
python3 scripts/build.py audit-android
# Hoặc kiểm tra một APK cụ thể:
python3 scripts/build.py audit-android --apk /duong/dan/CityBuilder-debug.apk
python3 -m unittest discover -s tests -p 'test_*.py'
```

`audit-android` độc lập không cần mở Godot; cần Android SDK/aapt2 và ghi log vào `build/reports/`. APK build 13 đã làm lệnh này thất bại đúng ở file thiếu; build 14 qua cùng lệnh. Script tái hiện ban đầu `build/diagnostics/check_android_icons.py` cũng đổi từ FAIL sang PASS.

Hiện `adb devices -l` không có thiết bị kết nối. Chưa nghiệm thu icon launcher/themed icon trên Android thật, thao tác cập nhật giữ save hoặc gameplay mobile; không boot lại AVD đang có lỗi hệ thống. iOS giữ bản compile chưa ký trước đó, còn chờ thông tin ký của chủ dự án. Mốc F vẫn mở.
