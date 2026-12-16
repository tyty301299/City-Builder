# Bản chơi Mac độc lập — 0.4.10 / build 14

Ngày kiểm tra: **16/12/2026**. Bản 0.4.10 [sửa hướng đường gợi ý bằng bộ tự ghép](GUIDED_ROAD_QA.md); schema lưu giữ nguyên. Bản Mac độc lập đầu tiên 0.4.9 đã thay các artifact 0.4.0 lịch sử.

## Mở bản chơi

Giải nén `build/macos/CityBuilder-0.4.10-macos.zip` rồi mở `CityBuilder.app`. App đã có engine và tài nguyên, không cần Godot hoặc thư mục source.

Bản app hiện hành nằm tại `build/macos/playtest-1797434168837181000/CityBuilder.app`; manifest cùng thư mục. Bản 0.4.9 trước nằm tại `playtest-1797431362007208000/`. ZIP là artifact cục bộ, không có trong Git. Các app `CityBuilderLivingPreview.app`, `CityBuilderStoryPreview.app`, `CityBuilderPreviewV2.app` vẫn là bản lịch sử.

Đây là bản debug Universal 2 (`x86_64` và `arm64`), bundle ID `com.example.citybuilder.playtest`, ký **ad-hoc**, chưa có Developer ID/notarization. Đã chạy trên Intel Mac; chưa thử runtime Apple Silicon. Việc mở bản tải xuống trên máy khác còn phụ thuộc chính sách macOS; xem [hướng dẫn xuất macOS của Godot 4.6](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_macos.html). Bản hiện tại phục vụ chơi thử, đích phát hành chính vẫn là iOS.

## Lưu tiến trình

App mở bình thường dùng `~/Library/Application Support/Godot/app_userdata/Starter Kit City Builder/`, với ba ô Chiến dịch/Xây tự do/Bản mẫu và backup hiện hành. Source preview qua `scripts/run_preview.command` dùng `build/preview-data/` riêng; app không tự chép hoặc nhập các save đó. Bundle ID riêng không tạo thêm một thư mục save riêng vì Godot dùng tên project cho `user://`.

Phiên UI 0.4.9 tạo Sandbox và Chiến dịch ở các ô mặc định **ban đầu trống**, sau đó lưu/đóng/khởi động lại để xác nhận công trình và tiến trình. Lệnh CLI Sandbox đầu tiên có truyền thư mục QA, nhưng Computer Use chọn instance LaunchServices dùng dữ liệu mặc định. Phiên 0.4.10 dùng thư mục QA riêng `build/evidence/guided-roads/native-saves`. Không chỉnh hoặc chép JSON vào thư mục người dùng để dựng kết quả.

## Tái tạo gói

Trên macOS có Xcode command-line tools và bộ Godot/templates 4.6 stable chính thức:

```sh
python3 scripts/build.py prepare-template --archive build/toolchain/Godot_v4.6-stable_export_templates.tpz
python3 scripts/build.py export-macos
```

Có thể dùng `--godot /duong/dan/Godot` và `--macos-template /duong/dan/macos.zip`. Helper tạo thư mục app riêng theo timestamp để tránh ghi đè app đang chạy. ZIP theo version được thay sau khi gói mới qua kiểm tra; manifest mỗi lượt lưu SHA-256 của ZIP và payload.

Helper chạy kiểm tra Python, import, **696 kiểm tra game** và boot source; xuất từ staging; kiểm tra Plist/version, quyền executable, hai kiến trúc và chữ ký. Sau audit PCK từ project rỗng, helper đóng/giải nén ZIP, kiểm tra lại chữ ký/hash PCK rồi chạy executable đã giải nén ở chế độ headless từ working directory rỗng, dùng save tạm. Bước này không cần executable Godot bên ngoài hoặc source để boot app. macOS dùng OpenGL Compatibility như source preview.

## Kết quả kiểm tra

| Hạng mục | Kết quả |
|---|---|
| Bộ test 0.4.10 | 696 game + 8 Python đóng gói đạt |
| App và ZIP | Hai kiến trúc; chữ ký ad-hoc hợp lệ; PCK giữ nguyên sau giải nén |
| Khởi động độc lập | Executable từ ZIP đã boot headless trong thư mục rỗng |
| Tương tác native 0.4.10 | Tạo Chiến dịch QA riêng, preview và xây 1 ô đường nối thẳng; $9.975, 4 ô orientation 16 |
| Tương tác native 0.4.9 | Tạo Sandbox/xây nhà; Chiến dịch qua 5 mục tiêu, 32 cư dân/95% hài lòng |
| Lưu/mở lại 0.4.9 | Sandbox giữ nhà; Chiến dịch mở lại đúng $8.775, 32 cư dân và mục tiêu 6/12, không lặp lời nhắn |
| Giới hạn native 0.4.10 | Chưa thử lại ngã ba hoặc lưu/mở bằng UI; có kiểm tra tự động |

Log tại `build/reports/`: `tests.log`, `python-tests.log`, `export-macos.log`, `macos-architectures.log`, `macos-signature.log`, `macos-audit-pack.log`, `macos-archive-signature.log`, `macos-standalone-boot.log`. Manifest tại thư mục app; evidence tại `build/evidence/macos-playtest/`, `macos-campaign/` và `guided-roads/`. Screenshot native đã quan sát qua Computer Use; không có PNG lưu riêng cho các phiên này.

Chưa có kết quả playtest nhóm người mới, phiên chơi tay đầy đủ chiến dịch, runtime Apple Silicon hoặc thử touch/hiệu năng điện thoại. Android hiện 0.4.10/versionCode 15, iOS 0.4.10/build 14; [mốc F](QA_STAGE_F.md) còn mở.
