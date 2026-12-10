# Trạng thái triển khai — 10/12/2026

Đây là prototype phát triển từ Kenney Starter Kit, ưu tiên iOS. Chưa phải bản 1.0 đã nghiệm thu hoặc đã phát hành.

## Bản trải nghiệm thành phố — 0.4.0

- [Gợi ý xây, model mới và cư dân minh họa](LIVING_CITY_IMPLEMENTATION.md) đã nối trực tiếp vào chiến dịch ba chương.
- Chạm mục tiêu để chọn công trình/vị trí xem trước và chuyển camera; không tự xây hoặc trừ tiền. Gợi ý nối thêm đường khi cần giữ lối mở rộng.
- Điện, nước, cửa hàng có model riêng; GridMap giữ đủ các bộ phận và transform của model. Có nhãn thiếu đường/điện/nước/công suất.
- Cư dân minh họa đi trên mạng đường đã nối, tối đa 12 người; nhãn 3D tối đa 16. Pause/nền app/lời nhắn dừng chuyển động; Giảm chuyển động giữ nhân vật tĩnh.
- **190 checks passed, 0 failed**, gồm đường phát triển theo gợi ý đến hết 12 mục tiêu, tiền không âm, model, đường đi, cảnh báo và lớp hình ảnh không sửa dữ liệu kinh tế. Kiểm tra packaged/headless và compile được ghi riêng; chưa có nghiệm thu render/cảm ứng/FPS trên iPhone.
- Bản Mac mới: `build/macos/CityBuilderLivingPreview.app`. Bản StoryPreview và V2 được giữ lại. Project iOS hiện hành vẫn ở `build/ios/CityBuilder.xcodeproj`.
- Đã compile payload 0.4.0 cho iPhone ARM64 và Simulator x86_64, chưa ký/cài/chạy trên thiết bị. Gói Mac boot headless thành công; log `build/reports/living-packaged-boot.log`. Đây chưa phải bằng chứng kiểm tra hình ảnh hoặc thao tác thực.

Các mốc bên dưới là lịch sử triển khai.

## Bản kịch bản mới

- Đã triển khai 3 chương, 12 mục tiêu và 5 lời nhắn theo mốc; nội dung chỉnh trong `content/campaign.tres`. Luật và flow: [bản triển khai theo kịch bản](CAMPAIGN_IMPLEMENTATION.md).
- Nhiệm vụ đường xét mạng đã nối; thương mại theo nhu cầu; ổn định cần 3 kỳ liên tiếp; mất dịch vụ có 20 giây để sửa rồi dân mới giảm dần.
- HUD có lời dẫn, thu/chi và kỳ thanh toán; xem trước phạm vi công viên; dự báo tác động khi bán; hiệu ứng đặt/đón dân và tùy chọn giảm chuyển động.
- Save schema 2 lưu bằng ID ổn định; schema 1 được chuyển tiếp, không trả thưởng lại hoặc phát lại lời nhắn đã vượt qua. Giữ tên file cũ để không bỏ sót thành phố đã lưu.
- **165 checks passed, 0 failed** ở bản hiện hành. Có kiểm tra vòng xây thật đến cuối chương 1, mô phỏng cả 12 mục tiêu, tạm dừng tại lời nhắn, khôi phục sau thoát, migration mọi mốc cũ và layout thẻ nội dung.
- Bản Mac: `build/macos/CityBuilderStoryPreview.app`; project iOS hiện hành: `build/ios/CityBuilder.xcodeproj`. Các bản V2 vẫn được giữ riêng.
- Đã export Mac và boot chính gói app ở chế độ headless thành công; log `build/reports/story-packaged-boot.log`. Xcode biên dịch lại payload mới thành công cho iPhone ARM64 và Simulator x86_64; log `xcode-iphoneos.log`, `xcode-iphonesimulator.log`. Chưa install/launch trên thiết bị hoặc quan sát hình render của bản này.
- M1/M2 đã có nội dung và luật cụ thể để thử. M3/M4 đã nối vào giao diện; M5 có code cho ba chương và bài kiểm tra chương 1. Chưa nghiệm thu trải nghiệm trên thiết bị, playtest M6 hoặc bàn giao phát hành M7.

Các số kiểm tra 64/79 và bản V2 phía dưới là các mốc trước đó; log hiện hành nằm tại `build/reports/tests.log`.

## Đã triển khai

- Giữ mô hình 3D và bản đồ mẫu; thêm mặt đất có lưới giới hạn 32 × 32 ô.
- Menu bắt đầu/tiếp tục/mẫu/quay lại; HUD tiếng Việt; danh sách công trình có giá; vùng bố trí theo safe area iOS.
- Chạm để chọn vị trí, kéo để pan, pinch để zoom; nút xoay công trình/camera, xác nhận/hủy, bán hoàn 50%.
- UI nhận input trước thế giới; phân biệt tap/drag/pinch; dọn gesture khi mất focus, chuyển nền hoặc release bị UI chặn.
- Không xây vượt đất, đè công trình hoặc thiếu tiền. Bản xem trước chỉ đổi model khi đổi loại công trình. Camera dùng tốc độ theo thời gian.
- Khởi đầu có ba ô đường vào. Nhà và dịch vụ cần cạnh mạng đường nối về ô trung tâm. Đường trung tâm được giữ để thành phố còn lối vào.
- 17 mục trong catalog; điện/nước/cửa hàng hiện có model riêng, các model còn lại dùng kit.
- Dân số tổng hợp, sức chứa nhà, công suất điện/nước, công viên lân cận, hài lòng, thuế, chi phí mỗi 10 giây.
- Mở khóa loại nhà theo dân số cao nhất từng đạt; mất dịch vụ không khóa lại nội dung đã mở.
- Mười hai mục tiêu có thưởng trong ba chương, dẫn đến thị trấn có ít nhất 200 cư dân, chất lượng sống và ngân sách ổn định. Lưu trạng thái nhận thưởng để không trả lại khi mở save.
- Mô phỏng tạm dừng ở menu và khi app chuyển nền; không cộng thu nhập lúc tắt app.
- Save JSON versioned, ID công trình theo tài nguyên ổn định trước việc đổi thứ tự catalog; kiểm tra dữ liệu, file tạm và bản sao dự phòng.
- Autosave sau thay đổi xây dựng, định kỳ và khi xuống nền; thao tác lưu thất bại có thông báo và giữ trạng thái hiện tại.
- Preset iOS và helper import/test/export; bộ template chính thức đã tải, đối chiếu checksum và trích vào toolchain cục bộ.

## Bằng chứng kiểm tra

- Godot: `4.6.stable.official.89cea1439`; Xcode: `27.2`, build `27B52`.
- Headless tests: 64 kiểm tra đã qua tại mốc ghi nhận; chạy lại bằng `python3 scripts/build.py check --godot build/toolchain/Godot` sau mỗi thay đổi liên quan.
- Có kiểm tra toàn vòng mô phỏng đến 200 dân, thu nhập dương, nhiệm vụ không trả thưởng trùng, cắt đường làm ngừng cấp nước và giữ nội dung đã mở.
- Có kiểm tra số dư, ô bị chiếm, ngoài bản đồ, refund, save/readback, bản lưu thiếu/hỏng, phục hồi backup, ID khi đảo catalog, dữ liệu sai kiểu và lỗi ghi file.
- Có kiểm tra logic tap/drag/pinch, camera 30/120 FPS, pause/resume và hình học HUD ở cửa sổ 844 × 390, 667 × 375, 1280 × 720.
- Log hiện hành: `build/reports/import.log`, `tests.log`, `boot.log`; dữ liệu test nằm riêng ở `build/test-data/`.
- Export iOS project-only thành công: `build/ios/CityBuilder.xcodeproj`, `CityBuilder.pck` và các framework đi kèm. Cấu hình unsigned dùng `LOCALBUILD` làm placeholder rõ ràng; không chọn một Apple Team thật của anh.
- Xcode đã ghi `BUILD SUCCEEDED` cho iPhone ARM64 chưa ký và Simulator x86_64. Log ban đầu: `build/reports/xcode-device.log`, `xcode-simulator-intel.log`; helper tái tạo build tạo log `xcode-iphoneos.log`, `xcode-iphonesimulator.log`.
- Simulator ARM64 đã thử và thất bại ở linker: template tự khai báo arm64 trong metadata nhưng `lipo` cho thấy archive Simulator thực tế chỉ có x86_64. Đây là giới hạn template, không phải kết quả test runtime của game.
- Kích thước HUD được kiểm bằng layout engine headless. Chưa quan sát ảnh render hoặc thao tác touch thật; không dùng kết quả đó để kết luận UI hoàn thiện.

## Phần còn thiếu trước khi nghiệm thu

1. Export và compile hai đích đã xác nhận; còn install/launch và quan sát bản Simulator/iPhone. Bản Simulator đã compile dùng x86_64, không phải ARM64.
2. Chơi và kiểm tra trực quan trên Simulator/iPhone; chỉnh vị trí UI, kiểu chữ, safe area và cảm giác pan/zoom theo quan sát.
3. Chốt Apple Team ID, bundle ID, tên game và thiết bị/iOS tối thiểu; ký bản chạy máy và phân phối TestFlight.
4. Kiểm chứng model dịch vụ mới, cân bằng giá/tăng trưởng và hoàn thiện phản hồi hình ảnh/âm thanh qua chơi thử.
5. Hoàn thiện mở đất, nâng cấp tại chỗ và công cụ kéo đường hàng loạt theo mốc P3. Hiện đặt từng ô và toàn bộ khu đất đã có sẵn.
6. Kiểm chứng hướng dẫn mới với người chơi, bổ sung minh họa theo chỗ mắc; hoàn thiện âm thanh/cài đặt, bản địa hóa và kiểm thử rộng hơn.
7. Đo FPS, RAM và nhiệt trên iPhone mục tiêu; chưa có số đo thực nên chưa chốt renderer hoặc ngân sách hiệu năng cuối cùng.
8. Hồ sơ store, icon/ảnh chụp, chính sách dữ liệu, giấy phép, rà privacy manifest và kiểm tra release trước khi gửi Apple.

## Những khác biệt có chủ đích của prototype

- Cổng thành phố đặt ở ô đường trung tâm, có nhãn “Đường vào”; chưa phải cổng ở mép bản đồ như đề xuất đầu.
- Mạng đường dùng các ô kề bốn hướng, chưa xét hướng nối riêng của từng model đường góc/ngã ba.
- Điện/nước là tổng công suất, không có mạng ống/dây. Dân số tính tổng; bản kịch bản mới có 20 giây khôi phục khi mất sức chứa/dịch vụ, sau đó dân rời đi dần.
- Bản 0.4.0 thay model điện/nước/cửa hàng bằng mesh riêng; tên tài nguyên giữ ổn định để tương thích save.
- Save mới là `user://city-v1.json`; file `.res` cũ được giữ nguyên và không tự nạp. Bản đồ mẫu đi kèm vẫn được đọc từ nguồn trong project.
- Giá công trình đã đổi để thử vòng kinh tế; tài nguyên có thể chỉnh trong `structures/*.tres`.
- Renderer mobile được khai báo cho bản mobile để thử nghiệm; cần đo thực trước khi chốt. Desktop vẫn giữ cấu hình gốc.
- Chưa khởi tạo/commit Git trong phiên này; thư mục ban đầu không có repo và môi trường quản lý quyền riêng cho `.git`.

## Mốc kế hoạch

P0 đã có phần code và kiểm tra headless; còn nghiệm thu iOS thực. P1 đã có logic vòng chơi và test. P2 có menu/HUD/nhiệm vụ cơ bản, chưa nghiệm thu trải nghiệm trên thiết bị. P3–P5 còn các đầu việc ở trên. Không đánh dấu hoàn thành các mốc chỉ dựa vào test headless.


## Cập nhật UI/UX game — layout V2

- Đã chuyển HUD sang các cụm nổi, bảng công trình theo 5 nhóm và hình xem trước từ model thật. Bảng danh mục thu lại sau khi chọn; chỉ còn thanh xác nhận khi đặt công trình.
- Nhiệm vụ có tiến độ và thao tác mở nhóm liên quan; khi thiếu điện/nước sẽ dẫn sang Dịch vụ. Giá xây/tiền hoàn hiện trước khi xác nhận, có thông báo sau xây/bán. Hủy trở về khám phá và xóa ô đang chọn.
- Lưu/Mở chuyển vào menu, camera ở mép phải; menu có minh họa từ model của game. Dùng một hệ màu xanh–kem, icon cùng nét và kiểu chữ thống nhất.
- Bộ kiểm tra sau thay đổi: 79 checks. Bản ghi cũ 64 checks phía trên là mốc nền tảng trước UI V2. Kết quả cuối xem `build/reports/tests.log`.
- Đã thử khởi chạy app review để lấy ảnh thật trong tiến trình kiểm thử có timeout. Tiến trình render kết thúc với mã -6 và không sinh ảnh trong môi trường này. Chưa kết luận đã kiểm tra trực quan hoặc touch trên thiết bị; không dùng ảnh giả thay thế.
- Phân tích và phạm vi: `docs/GAME_UX_REVIEW.md`. Bản xem thử V2: `build/macos/CityBuilderPreviewV2.app`.

## Lần build/mở xem tiếp theo

Đã export lại bản Mac 0.4.0. LaunchServices từ phiên tự động trả `-10827`, dù executable tồn tại và có quyền chạy; khởi chạy native trực tiếp kết thúc mã 134 trước khi tạo log. Chưa xác nhận có cửa sổ mới. Gói vẫn boot được headless. Có `scripts/run_preview.command` để người dùng chạy từ Terminal, dùng save riêng trong `build/preview-data/`; chưa coi lối mở này là đã nghiệm thu GUI.

## Kiểm tra chạy cửa sổ tiếp theo

Yêu cầu chạy xem đã được thử qua Computer Use (timeout), mở app bằng LaunchServices và bản sao trong `/private/tmp` (đều `-10827`). Khởi chạy native trực tiếp trước đó abort ở `_RegisterApplication` / `NSApplication`, trước khi có log game. Chữ ký gói hiện hành qua `codesign --verify --deep --strict`. Chưa xác nhận game có cửa sổ hoặc nghiệm thu UI/thao tác; không đồng nhất build/headless với chạy GUI. Không sửa gameplay để xử lý một lỗi chưa vào mã game.
