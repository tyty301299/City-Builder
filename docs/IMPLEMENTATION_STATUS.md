# Trạng thái triển khai — cập nhật 19/12/2026

Đây là prototype phát triển từ Kenney Starter Kit, ưu tiên iOS. Chưa phải bản 1.0 đã nghiệm thu hoặc đã phát hành.

**iPhone 11 thật.** [Đo lại 20 phút trên 1.024 ô](IPHONE11_LOAD.md) sau khi cập nhật xe, cư dân và ghi nền đạt trung bình 60 lần vẽ/giây. Chỉ 1/72.000 khoảng vượt 33,33 ms. Chưa tái hiện lần khựng 1,12 giây. [Kiểm tra cảm ứng và chiến dịch](MOBILE_ARTIFACTS.md) đã đạt 12/12. Mốc F còn mở cho kiểm tra Android, người chơi mới và hoàn thiện bản phân phối.

## Tự lưu và kinh tế sau điều chỉnh

- 811 kiểm tra Godot, 33 kiểm tra Python trên máy phát triển. Đã thử đổi ô, ghi lỗi, đọc lại và giữ thay đổi mới khi luồng ghi định kỳ đang chạy.
- [Kinh tế hai giờ](LONG_ECONOMY.md) qua 80 kiểm tra. Điều chỉnh thuế phần dân số vượt 100 và hạn chế chi vận hành khi thành phố từng đạt 200 dân bị mất hết dân do thiếu dịch vụ. Hai tuyến bỏ mặc mất nước giữ đủ tiền xây trạm và phục hồi sau khi mở lại.
- [Tuyến 800 dân](MEDAL_RUN.md) đạt 3 huy chương và 95% hài lòng trong 330 giây mô phỏng. Chưa đo thời gian người mới chơi.

**iOS Simulator.** Bản QA trên iPhone 17/iOS 26.5 đã qua build, cài đặt và mở menu. Khi Simulator dùng Apple Software Renderer, helper chọn chế độ nhẹ và tắt nền 3D trong menu. [Số đo và giới hạn](SIMULATOR_QA.md) cho thấy menu vẫn chậm. Phiên logic riêng đạt 33/33 kiểm tra khi tắt vẽ.

## Làm mới hình ảnh "phố Việt tí hon" — 19/12/2026

- [Cảnh quê quanh thành phố, giao diện gọn cho iPhone, xe máy/người/hiệu ứng khi xây](VISUAL_REFRESH.md). Chỉ đổi hình ảnh và cảm giác; luật, giá, save giữ nguyên.
- `build.py check` đạt: **739 kiểm tra game**, export iOS và audit PCK đạt. Chưa thử trên iPhone thật; iOS Simulator trên Apple Silicon không chạy được Godot 4.6 (xem tài liệu).
## Cập nhật sau thử tải ngày 19/12/2026

- [Buộc dừng trên iPhone 11 và thử bản dự phòng](IPHONE11_LOAD.md) đạt. Đã mở lại ứng dụng ở chế độ thường. Lượt đo 20 phút bên trên có trước các thay đổi cư dân và xe.
- Chọn nhà để xem gợi ý đường, điện, nước ngay trên bản đồ. Đã thêm xe con, xe bán tải, xe buýt nhỏ và biến thể chạy bộ, dừng ngắm phố, trò chuyện. Giữ giới hạn số người và xe hiển thị.
- Sau 12 nhiệm vụ có 3 huy chương theo thứ tự. Đạt 400 dân được cung cấp dịch vụ, có 20 căn nhà hưởng công viên, sau đó đạt 800 dân với dịch vụ đủ, hài lòng ít nhất 90% và thu đủ chi. Xét vào kỳ quyết toán, thưởng $500 mỗi huy chương một lần. Save cũ bắt đầu ở 0 huy chương.
- [Mô phỏng hai giờ](LONG_ECONOMY.md) đạt 76 kiểm tra với 6 kịch bản. Chưa thay đổi giá hay thuế. Tuyến mở đất mất nước kéo dài cạn tiền ở phút 101.
- 797 kiểm tra Godot và 32 kiểm tra Python đạt. Đã kiểm tra hình học giao diện ở các cửa sổ ngang 667×375, 896×414, 844×390, 956×440, 800×360 và 1280×720. Godot dùng vùng vẽ cao 720 với chiều rộng tương ứng 1280, 1558, 1558, 1564, 1600 và 1280. Chưa xác nhận vùng khuyết màn hình, chất lượng hiển thị và thao tác tay trên từng mẫu điện thoại.

## Luồng Simulator QA tách dữ liệu — 17/12/2026

- Chạy `./scripts/run_simulator.command` hoặc `python3 scripts/build.py run-simulator --device 8EE46603-3BE2-4167-B299-15A5FEC917BC`. Helper kiểm fingerprint source/PCK, clone QA có bundle ID `com.example.citybuilder.simulatorqa`, đặt deadline cho boot/install và xác minh executable/PCK thực tế. App thường giữ container riêng; không reset hoặc gỡ app.
- 24 kiểm tra Python đạt, 696 kiểm tra game đạt, audit PCK và Xcode Simulator x86_64 build thành công. Install host timeout sau 60 giây nhưng guest hoàn tất; kiểm tra xác nhận version 0.4.10/build 14, PCK/executable hash chính xác. Lần hai bỏ qua cài lại và launch trong 3,2 giây.
- CUA chờ qua splash, mở menu và khôi phục save Chiến dịch QA qua keyboard. Đã bật focus control, phím mũi tên chọn ô trong Xây/Bán/Di chuyển, Enter xác nhận ở menu và Escape hủy preview. **696 kiểm tra game đạt; Xcode iOS Simulator x86_64 build và launch QA thành công.** Trên Simulator, mũi tên chọn được ô hợp lệ và xác nhận xây được Đường có đèn; save hiện $9.910, 6 đoạn đường nhưng chỉ 4 nối với lối vào (đoạn mới ở (5,0)), nhiệm vụ vẫn 4/5. Tap tọa độ CUA vẫn lỗi `noWindowsAvailable`; chưa nghiệm thu nhà/dịch vụ/cư dân hoặc hoàn tất mục tiêu. [Chi tiết manifest và container](SIMULATOR_QA.md).

## Agent city-builder kiểm tra Simulator — 16/12/2026

- **Cập nhật sau lượt timeout:** log hệ thống xác nhận cài 0.4.10/build 14 thành công lúc 23:04:42/23:04:53. Đã launch exit 0/PID 17251, quan sát menu landscape bằng CUA và lưu ảnh cảnh đầu Chiến dịch. [Chi tiết/evidence](SIMULATOR_QA.md). Không cần sửa source, rebuild hoặc reset để mở app; dữ liệu hiện có được giữ nguyên. Toàn bộ gameplay/UI tự động, ô lưu QA và save/resume vẫn cần kiểm tra riêng.

- [Báo cáo Simulator QA](SIMULATOR_QA.md): iPhone 17/iOS 26.5 boot hoàn tất, quan sát được SpringBoard. Artifact cục bộ 0.4.10/build 14/x86_64 có PCK khớp export; chưa cần rebuild vì source game không đổi.
- Lịch sử lượt đầu: app cài còn 0.4.7/build 11 tại thời điểm scan 23:02; cập nhật chờ khoảng ba phút rồi retry timeout 90 giây. Guest sau đó hoàn tất bất đồng bộ như ghi ở trên. Không uninstall/reset/seed save.
- CUA phiên cha đọc/quan sát được Simulator nhưng lần thử drag canvas trả `AXError.cannotComplete`; phiên agent con có lỗi native pipe riêng. Launch/menu đã quan sát ở lượt sau, còn xây/hủy/save/resume chưa được nghiệm thu tự động. Giữ mốc F mở, không đổi gameplay/version hoặc thông tin ký.

## Sửa đường gợi ý — 0.4.10 / build 14, Android versionCode 15

- [Kiểm tra vòng đầu bằng UI và sửa đường](GUIDED_ROAD_QA.md): trên Mac 0.4.9 đã đạt 32 cư dân/95% hài lòng/5 mục tiêu và lưu/khởi động lại đúng tiền/tiến trình. Phát hiện đường gợi ý dùng đặt ô đơn nên quay sai trục và không ghép ngã ba.
- Gợi ý đường dùng lại preview/xác nhận của Kéo đường; chỉ sửa ô lân cận khi commit hợp lệ. Giữ luật, giá và schema 4. **696 kiểm tra game + 8 kiểm tra Python đóng gói đạt**, thêm 11 ca; repro trước sửa có ba lỗi, sau sửa đạt.
- Mac 0.4.10 đã qua app/ZIP/PCK/chữ ký và boot độc lập; quan sát native một ô gợi ý nối thẳng, tiền còn $9.975, dùng save QA riêng. Chưa kiểm tra lại ngã ba/lưu-mở bằng UI bản sửa; các phần đó có test tự động.
- APK **0.4.10/versionCode 15** đã qua chữ ký/căn chỉnh/audit 70 tài nguyên. iOS **0.4.10/build 14** đã xuất project chưa ký, audit/boot PCK và **BUILD SUCCEEDED** cho iPhone ARM64/Simulator x86_64; Plist đúng version/build, PCK nhúng khớp export. Manifest/hash tại `build/evidence/guided-roads/build-manifest.json`. Không tự chọn Apple Team/bundle ID; chưa cài thiết bị thật hoặc gửi TestFlight. Các mục dưới là lịch sử.

## Bản Mac độc lập — 0.4.9 / build 13

- [Bản chơi Mac](MACOS_PLAYTEST.md) có `.app` và ZIP hiện hành, không cần Godot/source khi mở. Helper `export-macos` dùng thư mục xuất riêng, kiểm tra Universal 2, chữ ký ad-hoc, PCK và ZIP giải nén; executable đã boot từ thư mục rỗng. macOS dùng Compatibility như source preview.
- **685 kiểm tra game + 8 kiểm tra đóng gói đạt**. Đã thao tác trực tiếp trên app Intel Mac: tạo Sandbox, xây Nhà phố A, lưu, đóng và khởi động lại app, mở đúng nhà cùng sức chứa 16. Đối chiếu JSON giữ nguyên mọi trường ngoài đồng hồ chu kỳ.
- Phiên UI dùng ô Sandbox mặc định ban đầu trống trong dữ liệu người dùng Godot; không dùng thư mục QA dự định ở lệnh CLI ban đầu. App không tự nhập save từ `build/preview-data/`. Chi tiết/evidence được ghi trong hướng dẫn Mac.
- Chưa thử runtime Apple Silicon, chưa notarize hoặc ký Developer ID; không thay nghiệm thu mobile/playtest người mới. Android giữ versionCode 14, iOS giữ build 13.

## Sửa tài nguyên APK — Android 0.4.9 / versionCode 14

- [Audit tài nguyên Android](ANDROID_RESOURCE_QA.md) đã tái hiện và sửa trường hợp exporter Godot bỏ `themed_icon.xml` nhưng bảng tài nguyên còn tham chiếu. Helper xuất chưa ký, khôi phục XML nguyên byte từ template có ID khớp, căn chỉnh rồi ký; không sửa gói sau ký.
- **685 kiểm tra game + 8 kiểm tra đóng gói đạt**. APK **versionCode 14** có đủ **70 file tài nguyên được tham chiếu**, không còn cảnh báo icon thiếu; chữ ký v2/v3 và alignment qua kiểm tra. Chứng thư khớp keystore debug hiện có; package giữ `com.example.citybuilder`.
- `python3 scripts/build.py audit-android` đọc gói độc lập, phát hiện file thiếu và xác nhận binary XML/package/version. Hash/evidence tại `build/evidence/android-icons/build-manifest.json`; manifest Android build 13 bên dưới là lịch sử.
- Game giữ **0.4.9**, iOS giữ **build 13** và bản Mac đang mở. Không có Android kết nối; chưa nghiệm thu launcher, cập nhật giữ save hoặc gameplay trên máy thật. Mốc F còn mở.

## Gợi ý lựa chọn phát triển — 0.4.9 / build 13

- [Thẻ Phát triển khu phố](GROWTH_CHOICES.md) xuất hiện qua mục tiêu cần thêm chỗ ở, khi có ít nhất hai phương án: xây nhà mới, nâng nhà đã nối đường và mở đất. Hiện giá/chỗ ở/vận hành hoặc số ô; chọn chỉ mở preview thật, xác nhận chính mới mua. Thiếu tiền vẫn xem được nhưng không mua; thiếu dịch vụ ưu tiên khôi phục trước.
- Thẻ làm mới theo thành phố, kiểm tra lại phương án đã chọn và bỏ sự kiện đến muộn khi đóng. ×/Escape/Back đóng; menu/nền/danh mục/dịch vụ/dự án/Ngắm phố/xác nhận tạo lại dọn thẻ. Giữ giá, chiến dịch, ba ô lưu và schema 4.
- **685 passed, 0 failed**, thêm 47 kiểm tra. Phiên 900 giây mô phỏng đi qua thẻ mới; hai tuyến đầu tư vẫn đạt mục tiêu. Năm trạng thái native có GridMap thật ở `build/evidence/growth-choices/`; đã xem thẻ và các preview, dùng dữ liệu fixture riêng.
- Đã mở cửa sổ **0.4.9** trên Mac bằng script preview, dùng thư mục lưu cũ `build/preview-data/`; bản 0.4.8 trước được đóng qua cửa sổ Godot để chạy bước autosave bình thường. Chưa dùng thao tác UI Mac thay cho kiểm tra mobile.
- APK debug **0.4.9/versionCode 13** đã xuất, kiểm tra nội dung/chữ ký và đọc version bằng `aapt2` thành công. PCK qua audit/boot độc lập, có hai script growth và không chứa test/review. Xcode **BUILD SUCCEEDED** cho iPhone ARM64 và Simulator x86_64 chưa ký; Plist đúng **0.4.9/build 13**, PCK nhúng trùng export. Hash/ảnh/manifest tại `build/evidence/growth-choices/build-manifest.json`.
- `adb devices -l` hiện không có Android kết nối; chưa cài/thử touch APK mới. `aapt2` có cảnh báo tài nguyên themed icon trỏ tới XML không có trong APK; giữ cảnh báo trong manifest, chưa xác minh icon launcher trên Android. iOS thật vẫn chờ thông tin ký của chủ dự án; không tự chọn Team ID/bundle ID, chưa cài máy hoặc gửi TestFlight.

## Kiểm chứng lựa chọn đầu tư — 14/12/2026

- [Hai tuyến đầu tư](INVESTMENT_QA.md) từ cùng checkpoint kiếm được bằng luật thật: 4 nhà nâng A → B → C trong đất 16 × 16, hoặc mua đất 24 × 24 và xây 13 nhà A. Cả hai đạt 200 cư dân/12 mục tiêu/5 lời nhắn, dự án khu phố và thu ≥ chi; giữ trạng thái qua scene mới, không lặp thưởng.
- **638 passed, 0 failed**, thêm 34 kiểm tra. Mỗi nhánh chạy 900 giây mô phỏng và kiểm tra ổn định từng tick sau hoàn thành. Chi thêm lần lượt $1.830/$3.435; lãi cuối $78/$68 mỗi kỳ. Chưa kết luận lựa chọn cân bằng từ hai bố cục do người phát triển dựng.
- Giữ **0.4.8/build 12**; đây là test/fixture/tài liệu, APK/iOS đã xuất vẫn được giữ. Không dùng thời gian mô phỏng thay cho thời gian thao tác hoặc playtest người mới; C/D/F chưa nghiệm thu chỉ từ kết quả tự động.

## Bổ sung công cụ mốc F — 14/12/2026

- Thêm `python3 scripts/build.py benchmark`: ba cảnh Sandbox riêng 64 ô, 1.024 ô và 1.024 ô có lớp Điện, pan/zoom/người/xe bằng code thật. Mỗi cảnh 60 bước warmup + 300 mẫu, lưu JSON/mẫu gốc/PNG riêng. [Phương pháp và kết quả](PERFORMANCE_QA.md).
- Đợt Mac đầu có P95 workload đồng bộ lần lượt **26,78 / 30,96 / 32,46 ms**. Đây chưa phải FPS hiển thị, tổng RAM/RSS hoặc số đo điện thoại; máy còn chạy ứng dụng khác. Không đổi chất lượng render hoặc luật game để đạt số này.
- **604 passed, 0 failed**; năm kiểm tra mới cho percentile, mean/max, ngưỡng và dữ liệu rỗng/một mẫu. CLI từ chối số mẫu ngoài phạm vi, yêu cầu đủ ba cảnh và đối tượng render; fixture benchmark bị loại bởi preset chơi thường. PCK 0.4.8 hiện có tiếp tục qua audit/boot độc lập.
- Giữ game **0.4.8/build 12**; APK/iOS artifact trước đó không thay đổi. Mốc F còn kiểm chứng thiết bị thật và chơi thử người mới.

## Mốc F tiếp tục — tương tác và bản đồ đầy, 0.4.8 / build 12

- [Báo cáo tương tác](INTERACTION_QA.md): hộp xác nhận tạm dừng mô phỏng/input/hoạt cảnh, hủy preview cũ, Back đóng hộp trước và xuống nền xóa yêu cầu đang chờ. Nút Đồng ý thật giữ đúng ô lưu, chỉ thực hiện một lần. Cử chỉ có một ngón trên HUD không còn thành chạm nhầm, kéo camera hoặc vẽ đường; pinch hai ngón trên bản đồ vẫn hoạt động.
- **599 passed, 0 failed**, thêm 32 kiểm tra. Sandbox đầy **1.024 ô** qua lưu/mở lại, overlay và giới hạn **6 xe / 12 người / 16 cảnh báo / 5 batch dịch vụ**. Đây là kiểm tra logic và giới hạn số lượng, chưa có FPS/RAM/nhiệt điện thoại thật. Giữ luật kinh tế, ba ô lưu và schema 4.
- Fixture macOS Compatibility hoàn tất sạch với **8 ảnh**: khu phố, xác nhận/hủy/tạo lại, bản đồ đầy và các lớp Đường/Điện/Công viên. Đã xem lại ảnh hộp xác nhận và Công viên. Fixture khôi phục trạng thái tổng hợp trước render; kiểm tra nền app nằm riêng trong bộ test. Đã chạy `scripts/run_preview.command` và quan sát cửa sổ **0.4.8** bằng CUA, dùng save riêng `build/preview-data/`.
- APK debug **0.4.8/versionCode 12** đã xuất, kiểm tra nội dung và chữ ký thành công. PCK **0.4.8** qua audit từ thư mục rỗng và boot payload độc lập. Xcode **BUILD SUCCEEDED** cho iPhone ARM64 và Simulator x86_64 chưa ký; Plist đúng **0.4.8/build 12**, PCK nhúng trùng export. Chưa cài payload mới lên mobile. Hash và số liệu tại `build/evidence/interaction-qa/build-manifest.json`.
- Đã tạo AVD QA riêng trong `build/qa-avd/`, không sửa hoặc khởi động KmmBase cũ. Guest API 35 boot xong, cài/mở APK 0.4.7 nhưng hiện **“Process system isn't responding”**; chưa vào gameplay và chưa kiểm tra touch 0.4.8. Đã giữ ảnh/chẩn đoán rồi đóng AVD. Không kết luận đây là ANR của game.
- Mốc F còn mở: chơi thử người mới, cảm ứng và hiệu năng thiết bị thật. iOS thật vẫn chờ Apple Team ID/bundle ID do chủ dự án chọn; chưa ký/cài máy hoặc gửi TestFlight/store.

## Mốc F trước đó — kiểm chứng bản chơi, 0.4.7 / build 11

- [Báo cáo QA và kịch bản thử tay](QA_STAGE_F.md). Sửa lỗi preview Xây/Bán vẫn giữ sau menu, Back hoặc xuống nền: mọi chế độ chỉnh sửa nay được hủy về Xem, giữ nguyên tiền/công trình và dọn pointer. Đã tái hiện 6 ca thất bại trước sửa, cả 6 qua sau sửa.
- **567 passed, 0 failed**, thêm 33 kiểm tra phiên chơi. Mô phỏng 900 giây từ Chiến dịch mới 16 × 16 bằng gợi ý/preview/xác nhận/tick thật: đủ 12 mục tiêu, 5 lời nhắn một lần, cuối phiên **210 dân / $13.041 / 23 ô**. Ba lần tạo lại scene từ save không đổi dữ liệu; có ba lần xuống nền, chuyển Sandbox giữa phiên và khôi phục primary hỏng từ backup. Đây là mô phỏng tự động, không phải 15 phút playtest người mới.
- Preset chơi thường loại các scene/script review; preset UI Review chuyên dụng được giữ. APK có kiểm tra không chứa fixture. PCK 0.4.7 qua `audit-pack` từ thư mục dự án rỗng, đối chiếu version và tài nguyên, không mượn source ngoài gói; sau đó boot chính payload headless thành công. Log trước/sau nằm trong evidence và `build/reports/`.
- [Script mở bản chơi](../scripts/run_preview.command) nay chạy source hiện hành bằng Godot/Compatibility, save riêng `build/preview-data/`, log `build/reports/playtest-user.log`. Đã chạy chính script, quan sát cửa sổ **0.4.7** bằng CUA và đóng cửa sổ 0.4.6 cũ đang ở menu. Không mở nhầm gói Mac 0.4.0; các gói `.app` lịch sử vẫn được giữ.
- APK debug **0.4.7/versionCode 11** đã xuất, chữ ký v2/v3 hợp lệ. Không có Android kết nối theo `adb devices -l`; không thử lại AVD có ANR ở mốc C.
- Đã cài/mở **0.4.6** vào iPhone 17 Simulator/iOS 26.5 mới chưa có dữ liệu game, qua splash và quan sát menu; đã xoay ngang. CUA bấm trong màn game trả `AXError.cannotComplete`, kể cả sau Raise/Fit Screen, nên chưa xác nhận thao tác tạo/xây/lưu/pinch. Không tính ảnh menu là nghiệm thu gameplay. Ảnh `build/evidence/qa-stage-f/ios-046-first.png`.
- Xcode **BUILD SUCCEEDED** cho iPhone ARM64 chưa ký và Simulator x86_64; Plist ghi đúng **0.4.7/build 11**, PCK nhúng trùng export. Đã cài/mở 0.4.7 trên iPhone 17 Simulator; PCK trong bản cài có SHA-256 `e26f82e7aaa17187b856ea5c85681439b614e680b7872ad4c169020166261856`. Ảnh cuối `ios-047-final.png` còn ở splash; chưa xác nhận menu/thao tác của payload cuối này.
- Trước cập nhật Simulator không có file thành phố/backup hoặc preferences; manifest `ios-save-manifest.json` ghi nhận. Simulator đổi UUID data container sau cập nhật, đã đọc container mới và xác nhận tập file save/preferences vẫn giữ nguyên (rỗng). Không seed bản đồ giả trong app. Chi tiết artifact tại `build/evidence/qa-stage-f/build-manifest.json`.
- `devicectl` báo iPad (A16) available/paired; hai iPhone hiện unavailable. Preset chưa có Apple Team ID. Đã hỏi chủ dự án Team ID/bundle ID để ký, chưa chọn danh tính ký thay người dùng. Chưa cài thiết bị thật, gửi TestFlight/store hoặc đo FPS/RAM/nhiệt; mốc F còn mở.

## Mốc E — thành phố có sức sống, 0.4.6 / build 10

- Đã triển khai [xe, sinh hoạt khu phố và âm thanh](LIFE_STAGE_E.md). Tối đa 6 xe đi theo mạng đường nối, tối đa 4 cư dân tụ họp ở một đài phun nước phục vụ ít nhất 3 nhà. Mất đường/dịch vụ cập nhật hoạt động; menu/lời nhắn/nền app dừng chuyển động, Giảm chuyển động giữ tĩnh. Xe/người là minh họa, không thay luật giao thông/khách hàng hoặc kinh tế.
- Nút **Khu phố** mở dự án tùy chọn: chiến dịch từng đạt 50 cư dân, creative mở sẵn. Chọn vị trí chỉ mở preview đài phun nước cạnh đường và gần 3 nhà; kiểm tra tiền/ô, xác nhận nút/Enter hoặc hủy. Thành công trở về xem; menu/nền app hủy preview chưa mua. Khi đạt, nút chọn chính đài phun nước hiện có. Vùng công viên và hài lòng dùng luật thật.
- Dự án được tính lại từ bố cục hiện tại, không thêm thưởng hoặc trường JSON; load không trả thưởng/phát nhịp hoàn thành lại. Giữ schema 4, ba ô lưu và tiến trình chiến dịch. Nâng cấp/di chuyển/dỡ nhà hay đài phun nước tự tính lại dự án.
- Có nhịp âm cư dân/mục tiêu/góc sinh hoạt, tùy chọn **Menu → Âm thanh**, nhớ trong preferences mà không mất Giảm chuyển động. Tối đa 12 trình phát/24 âm chờ, tắt âm/nền app xóa âm chờ; ambient chỉ chạy khi phiên chơi hoạt động. Headless không tạo playback; regression bổ sung sau khi mẫu audio tối giản tái hiện cảnh báo shutdown của Godot.
- **534 passed, 0 failed**: toàn bộ kiểm tra cũ cùng 58 kiểm tra mốc E. Log test hiện hành không còn cảnh báo tài nguyên audio lúc thoát. Có kiểm tra đường xe, số lượng, pause/giảm chuyển động, gián đoạn, giá/hủy/gợi ý dự án, Enter, lưu/mở, catalog đảo thứ tự và layout ba kích thước.
- 10 trạng thái render fixture macOS và smoke âm thanh native nằm trong `build/evidence/life-stage-e/`, log `build/reports/life-review-engine.log`. Fixture có dữ liệu riêng, tick bị khóa; chưa là chơi thử với người mới hoặc đánh giá chất lượng nghe.
- APK debug **0.4.6/versionCode 10** đã xuất và kiểm tra chữ ký v2/v3. Chưa cài thử mốc E lên Android; không thử lại AVD có ANR đã ghi ở mốc C.
- Xcode ghi **BUILD SUCCEEDED** cho iPhone ARM64 chưa ký và Simulator x86_64. Plist của hai app ghi đúng **0.4.6/build 10**, PCK nhúng trùng từng byte payload export. Chưa install/launch bản này lên mobile. Manifest/hash và danh sách 10 ảnh nằm trong `build/evidence/life-stage-e/build-manifest.json`.
- Đã mở source **0.4.6** trên Mac và quan sát tiêu đề cửa sổ bằng Computer Use. Bản 0.4.5 đang ở menu chưa tạo thành phố đã đóng; save cũ giữ nguyên. Bản mới dùng `build/preview-life/`, log `build/reports/life-live-preview.log`. Các gói Mac `.app` đóng sẵn cũ vẫn là 0.4.0.
- Mốc E có chức năng để đánh giá, chưa nghiệm thu FPS/RAM/nhiệt/cảm ứng/thiết bị thật. Tiếp theo là F: kiểm chứng rộng và phát hành thử theo tài khoản; các điều kiện chơi thử/cân bằng của C/D vẫn còn mở.

## Bổ sung lớp dịch vụ của mốc C — 0.4.5, build 9

- Đã triển khai [bản đồ dịch vụ](SERVICE_LAYERS.md): nút Dịch vụ trên thanh dưới mở Đường/Điện/Nước/Công viên. Có ký hiệu ✓/−/×/+ cùng màu; chạm công trình xem lý do của lớp đang chọn. Vùng xanh công viên dùng khoảng cách theo cạnh lưới, giới hạn đất sở hữu và gộp vùng chồng.
- Điện/nước lấy công suất chung từ kinh tế thật; trạm chưa nối đường không góp công suất. Khi thiếu một phần, toàn bộ nhà nối đường cùng có cảnh báo, không gán giả việc phân phối từng nhà. Mỗi lớp giải thích riêng dịch vụ đang chọn.
- Không đổi luật kinh tế, tiền, tiến trình, ô lưu hoặc schema 4. Lớp xem là trạng thái tạm; menu, nền app, lời nhắn, Ngắm phố và thao tác xây/sửa đóng lớp xem. Camera và chạm thông tin công trình vẫn hoạt động khi xem dịch vụ.
- **476 passed, 0 failed**, thêm 45 kiểm tra cho lớp dịch vụ và vòng UI; kiểm tra bố cục ở ba kích thước. Đã quan sát 9 ảnh render thật macOS Compatibility trong `build/evidence/service-layers/`; fixture dùng dữ liệu riêng và khóa tick mô phỏng để chụp trạng thái cố định.
- Tối đa 5 batch: 4 nhóm ký hiệu, 1 vùng công viên; tối đa 1.024 ký hiệu và 1.024 ô phủ. Không tạo node cho từng ô, không cập nhật mỗi frame, chỉ dựng mesh khi dữ liệu hiển thị đổi. Chưa đo FPS/RAM trên điện thoại thật.
- APK debug **0.4.5/versionCode 9** đã xuất; chữ ký v2/v3 hợp lệ. `aapt2` đọc đúng package `com.example.citybuilder`, version và hai ABI ARM64/x86_64. Chưa cài thử tính năng mới lên Android trong lượt này; giữ nguyên AVD đang có lỗi ở mốc C.
- Đã export payload iOS **0.4.5/build 9**; Xcode ghi **BUILD SUCCEEDED** cho iPhone ARM64 chưa ký và Simulator x86_64. Lượt đầu sandbox chặn CoreSimulator/asset compiler; chạy lại với quyền truy cập dịch vụ hệ thống thành công. Chưa cài/chơi 0.4.5 trên Simulator/iPhone trong lượt này; không dùng compile để xác nhận cảm ứng. Log: `build/reports/xcode-iphoneos.log`, `xcode-iphonesimulator.log`.
- Đã mở và quan sát cửa sổ source **0.4.5** trên Mac tại menu chọn cách chơi. Save riêng trong `build/preview-services/`, log `build/reports/services-live-preview.log`; không ghi vào ô của các bản xem trước. Các gói Mac `.app` đóng sẵn cũ vẫn là 0.4.0.
- Đây là phần chức năng còn thiếu của mốc C, không đánh dấu C/D đã nghiệm thu. Còn chơi thử với người mới, cân bằng, cảm ứng và hiệu năng/thiết bị thật. Mốc tiếp theo là E — người/xe, âm thanh/phản hồi và một dự án khu phố.

## Bước 4 — nâng cấp nhà/mở đất 0.4.4, build 8

- Đã triển khai [nâng cấp tại chỗ và mở đất](DEVELOPMENT_STAGE_D.md). Nhà A → B → C → D thay model, tăng chỗ ở/vận hành, giữ ô và hướng; chỉ thu chênh lệch giá $170/$250/$400 sau xác nhận. Preview báo tác động và kiểm tra lại nguồn, tiền, mốc dân số. Sandbox/Bản mẫu nâng cấp miễn phí, bỏ mốc dân số.
- Chiến dịch tạo mới bắt đầu 16 × 16; mở 24 × 24 ở mốc 50 cư dân/$1.200 và 32 × 32 ở 100 cư dân/$2.400. Mở đất có preview vòng vàng, xác nhận/hủy và camera xem toàn khu. Xây/di chuyển/kéo đường/gợi ý cùng tuân theo đất sở hữu. Creative mở đủ 32 × 32 từ đầu.
- Save schema 4 lưu `plot_tier`; schema 1/2/3 giữ toàn bộ đất 32 × 32 để không khóa công trình cũ. Tier sai/thiếu, ô ngoài đất và creative thiếu đất bị từ chối. Preview không ghi vào save; menu/xuống nền hủy thao tác chưa xác nhận. Các ô lưu và backup của mốc C được giữ.
- **431 passed, 0 failed**. Có kiểm tra giao dịch, migration, gián đoạn, không trừ tiền hai lần, nguồn nâng cấp thay đổi, camera Giảm chuyển động và material không dùng chung. Chiến dịch tự động đi đủ 12 mục tiêu/200 cư dân trên cả 32 × 32 và khu 16 × 16 mà không mở đất, không vượt đất hoặc âm tiền.
- Đã quan sát 17 trạng thái render thật bằng fixture macOS, save riêng trong `build/evidence/development-stage-d/`: thông tin nhà, nâng cấp khóa/thiếu tiền/hủy/thành công/cấp cuối, đất khóa/thiếu tiền/hủy/mua, xây trên đất mới và Sandbox miễn phí. Đây là ảnh fixture thực, chưa phải chơi thử với người mới.
- APK 0.4.4/versionCode 8 đã xuất; chữ ký v2/v3 hợp lệ. Bản debug tại `build/android/CityBuilder-debug.apk`, chưa phải gói phát hành store.
- Xcode báo `BUILD SUCCEEDED` cho Simulator x86_64 và iPhone ARM64 chưa ký. Đã cài/mở 0.4.4 trên iPhone 11 Simulator (PID 35147); phiên bản trong app đúng 0.4.4, PCK trùng payload export, SHA-256 `cd718733fed265f8ce8a3a9e614239ad7a19c4bd9b010486957041cd0274cec5`. Ảnh `build/evidence/development-stage-d/ios-044-launch.png` còn ở splash; chưa dùng kết quả này để xác nhận thao tác nâng cấp/mở đất trên iOS.
- Đã mở source 0.4.4 bằng Godot Compatibility trên Mac, ô lưu riêng ở `build/preview-development/`; tiêu đề cửa sổ có phiên bản, log `build/reports/development-live-preview.log`. Không ghi vào ô của bản xem thử Sandbox trước. Các gói Mac `.app` cũ vẫn là 0.4.0.
- Chưa xác nhận thao tác tính năng mới trên mobile. Không thử lại Android Emulator đang có lỗi System UI/Process system ANR đã ghi ở mốc C, không thay đổi AVD gốc. Còn cảm ứng, phiên chơi với người mới, cân bằng giá, FPS và iPhone thật; bản này chưa nghiệm thu toàn bộ mốc D.

## Bước 3 — Sandbox/ô lưu riêng 0.4.3, build 7

- Đã triển khai [Xây tự do và ba ô lưu](SANDBOX_STAGE_C.md). Sandbox và Bản mẫu xây/dỡ/đường miễn phí, mở toàn bộ 17 loại công trình, không trao thưởng/lời nhắn chiến dịch. Dân cư, đường vào, điện/nước và công viên vẫn mô phỏng. Chiến dịch giữ luật tiền và tiến trình cũ.
- Menu có ba tab, trạng thái bản lưu, Tạo/Mở, tiếp tục/lưu thành phố hiện tại và xác nhận tạo lại đúng ô. Chuyển ô checkpoint nguồn trước; lỗi lưu/mở/tạo giữ thành phố đang chơi. Nhớ chế độ chơi thành công gần nhất và giữ tùy chọn giảm chuyển động.
- Save schema 3 lưu `play_mode`; đọc schema 1/2 thành Chiến dịch, giữ filename `city-v1.json`, tiền và tiến trình. Sandbox dùng `city-sandbox-v1.json`, Bản mẫu dùng `city-showcase-v1.json`; mỗi ô có backup riêng. File hợp lệ khác chế độ không bị ghi đè.
- **344 passed, 0 failed**; có 62 kiểm tra riêng cho slot/Sandbox, ngoài các kiểm tra trước. Đã quan sát 13 trạng thái render thật trên macOS tại `build/evidence/sandbox-stage-c/`, gồm khu phố có 20 cư dân, catalog/đường miễn phí, chuyển campaign trả tiền, mở lại Sandbox và xác nhận reset.
- APK 0.4.3/versionCode 7 xuất và kiểm tra chữ ký thành công, cài được trên Android Emulator API 35. Xcode báo `BUILD SUCCEEDED` cho Simulator x86_64 và iPhone ARM64 chưa ký. Đã cài/mở 0.4.3 trên iPhone 11 Simulator; PCK trong app trùng payload export, SHA-256 `e8008567d5975057dacff29267073480526c8b052ca46c442b48cd31f71f31b5`.
- **Chưa xác nhận thao tác Sandbox trực tiếp trên mobile trong lượt này.** Android System UI/Process system liên tục báo không phản hồi cả với host GPU và SwiftShader GLES 3.1. Có khung game phía sau hộp thoại, nhưng không coi đó là kiểm chứng tạo/xây/lưu/mở bằng UI. Đã thử khởi động lại System UI, bỏ hướng dẫn toàn màn hình và driver phần mềm trong phiên AVD chỉ đọc; không đổi cấu hình AVD gốc hoặc luật game để che lỗi môi trường.
- Phiên Android read-only trước đã đóng, nên đã đưa lại hai save chiến dịch từ bản sao workspace vào guest mới trước QA. Kiểm tra cuối xác nhận cả primary/backup nguyên byte, SHA-256 `0537cf69b91c39b32fa9bf5e510288727fee0573dba4f8c3b15b8feeef9a0180`; chưa tạo ô creative hoặc preferences thử nghiệm trên guest. Đã đóng hai phiên Android lỗi. Manifest/bản sao nằm trong `build/evidence/sandbox-stage-c/`.
- Đã mở source 0.4.3 bằng Godot Compatibility trên Mac, với save riêng ở `build/preview-sandbox/`; log `build/reports/sandbox-live-preview.log`. Chọn Xây tự do → Tạo khu tự do để chơi thử. Các gói Mac `.app` cũ vẫn là mốc 0.4.0.
- Còn kiểm chứng mobile sau khi môi trường simulator ổn định, phiên chơi 15 phút với người mới và thiết bị thật/FPS. Không đánh dấu toàn bộ điều kiện nghiệm thu mốc C chỉ từ các kiểm tra kỹ thuật này.

## Bước 2 — công cụ xây/sửa 0.4.2, build 6

- Đã triển khai [Kéo đường và Di chuyển](BUILD_TOOLS_STAGE_B.md): tuyến hai đoạn vuông góc có đổi góc, preview/tổng giá, tự ghép đường thường, chỉ tính ô mới và xác nhận nguyên tuyến; di chuyển miễn phí có xoay/xác nhận/hủy và dự báo tác động dịch vụ. Giữ schema save và luật kinh tế.
- **282 passed, 0 failed**. Bao gồm 16 cấu hình hướng đường, các giao dịch bị chặn/hủy/thiếu tiền, lưu trong preview, nguồn di chuyển thay đổi, gián đoạn và bố cục ba màn hình. Đã sửa lỗi bảng thông tin/nút Di chuyển bị ẩn rồi hiện khi chỉ số cập nhật, làm mất trạng thái bấm trên Android.
- APK cuối được xuất, kiểm tra chữ ký và cài cập nhật trên Android Emulator API 35. `versionName=0.4.2`, `versionCode=6`. Đã thao tác UI thật: kéo 3 ô mới với giá $75, xác nhận xây; di chuyển nhà, ô bị chiếm hiện đỏ/khóa xác nhận, ô trống hiện xanh và xác nhận thành công.
- Đọc JSON autosave Android sau di chuyển: đủ 7 ô, một căn nhà đã chuyển từ (1,0) sang (3,0), nguồn trống và hướng giữ nguyên. File chứng cứ: `build/evidence/build-tools/android-road-built.json`, `android-move-committed.json`; ảnh tương ứng cùng thư mục. Hai file save trước thử nghiệm đã được khôi phục và đọc lại trùng từng byte, SHA-256 `0537cf69b91c39b32fa9bf5e510288727fee0573dba4f8c3b15b8feeef9a0180`.
- Đã quan sát render trên macOS cho catalog đường, preview hợp lệ/thiếu tiền/bị chặn và trạng thái di chuyển. Bộ ảnh nằm trong `build/evidence/build-tools/`; ảnh fixture macOS và ảnh Android được đặt tên riêng.
- Payload iOS cuối đã xuất và Xcode báo `BUILD SUCCEEDED` cho Simulator x86_64 lẫn iPhone ARM64 chưa ký. Đã cài/mở 0.4.2 trên iPhone 11 Simulator; SHA-256 PCK trong app cài trùng `build/ios/CityBuilder.pck`: `4fcc1f5f0c271c6d60c93f6dae1294bf555dc82c0b55d375c56a110d6c47679e`.
- Lần chụp mới nhất của gói iOS cuối còn ở splash (`ios-042-final.png`), chưa kiểm tra trực tiếp hai công cụ mới bằng cảm ứng iOS. Giới hạn rasterizer phần mềm của Simulator vẫn như mốc trước. Không suy ra FPS/khả năng chơi trên iPhone thật từ kết quả compile hoặc Android.
- Còn kiểm tra hai ngón thật, cảm giác thao tác với người mới, hiệu năng và thiết bị thật. Bước tiếp theo trong roadmap là Sandbox/slot riêng và bản chơi 15 phút; chưa ghi nhận các tính năng đó là đã có.

## Bước 1 hoàn tất — giao diện/camera 0.4.1, build 5

- Đã triển khai [giao diện và camera](UI_STAGE_A.md) theo thứ tự trong [roadmap mobile](MOBILE_GAME_COMPARISON_AND_ROADMAP.md): HUD gọn, catalog theo ngữ cảnh, bảng chỉ số chi tiết, chế độ Ngắm phố, tự lấy thành phố vào khung hình và giới hạn kéo cảm ứng. Menu dùng thành phố mẫu làm phông nền riêng, không ghi vào save người chơi.
- **212 passed, 0 failed**. Giữ nguyên luật kinh tế, chiến dịch và schema save. Đã quan sát chín trạng thái render thật trên macOS Compatibility, ảnh ở `build/evidence/hud-stage-a/`.
- Đã xuất APK 0.4.1, versionCode 5; chữ ký hợp lệ và cài cập nhật lên Android Emulator API 35. `dumpsys package` xác nhận phiên bản và đã quan sát menu mới có thành phố mẫu: `build/evidence/hud-stage-a/android-current.png`.
- Trên Android đã bấm mở thành phố mẫu rồi Ngắm phố: HUD, lưới và nhãn 3D được ẩn, nút Hiện giao diện vẫn hiện. Ảnh thật: `build/evidence/hud-stage-a/android-sample.png`, `android-scenic.png`. Chưa chơi hết chiến dịch hoặc kiểm tra mọi thao tác cảm ứng.
- Đã xuất payload iOS mới, Xcode ghi `BUILD SUCCEEDED` cho Simulator x86_64 và iPhone ARM64 chưa ký. Đã cài/mở bản 0.4.1 trên iPhone 11 Simulator; checksum PCK trong app cài trùng với `build/ios/CityBuilder.pck`. Đã qua splash và quan sát menu mới: `build/evidence/hud-stage-a/ios-current.png`.
- Simulator iOS vẫn dùng rasterizer phần mềm và mất nhiều phút để vẽ khung hình đầu. Chưa có số đo FPS hoặc kiểm thử điện thoại thật; bản ARM64 mới chỉ compile, chưa ký/cài máy.
- Kéo đường và di chuyển công trình là bước tiếp theo, chưa được tính là chức năng của 0.4.1. Các số 190/192 và ảnh 0.4.0 bên dưới là mốc trước bản này.

## Cập nhật Android và iOS — 13/12/2026

### Cài Godot và chạy cửa sổ simulator

- Đã cài Godot `4.6.stable.official.89cea1439` ở `/Applications/Godot.app` và export templates Android/iOS trong `~/Library/Application Support/Godot/export_templates/4.6.stable/`. Đã mở ứng dụng Godot.
- Đã mở Android Emulator có cửa sổ (`KmmBase_API35`, host GPU, 720 × 1280) và iPhone 11 Simulator / iOS 26.5, cài/mở cùng payload game hiện hành. Emulator Android chạy read-only để không ghi đè dữ liệu AVD có sẵn.
- iOS **đã qua splash và vẽ menu/mô hình 3D**: `build/reports/ios-after-android-paused.png`. Kết quả này thay cho giới hạn chỉ thấy splash trong lần thử bên dưới. Chưa kiểm thử chơi hết chiến dịch hoặc cảm ứng iOS.
- Mẫu tiến trình `ios-startup-sample.txt` xác nhận iOS Simulator x86_64 dùng bộ rasterizer phần mềm OpenGL (`GLRendererFloat`) và biên dịch shader LLVM, không phải kẹt ở logic gameplay. Khung hình đầu có thể mất nhiều phút; không dùng tốc độ này để suy ra FPS trên iPhone thật. Tạm dừng VM Android giúp giảm tải trong lúc iOS hoàn tất khung hình đầu, sau đó đã cho VM chạy lại.
- Không đổi luật game hoặc cấu hình chất lượng điện thoại để xử lý tốc độ của Simulator. Harness phân biệt splash/khung hình thành phố nằm riêng trong `build/diagnostics/`, đã cho kết quả FAIL 0% màu xanh ở splash và PASS 67.7% ở menu iOS.
- Đã cho Android chạy lại, khởi động lại System UI của emulator sau thông báo ANR và xác nhận **cả hai game cùng ở menu**. Ảnh cuối: `build/reports/android-visible-final.png`, `ios-visible-final.png`. Giữ cả hai simulator mở để người dùng chơi thử; không xóa save hoặc sửa source gameplay trong lần chạy này.

### Build và kiểm tra trước đó

- Bổ sung preset Android và `python3 scripts/build.py export-android`: kiểm tra game trước build, staging không sửa preset gốc, tự tạo khóa debug trong `build/`, kiểm tra payload ARM64 và chữ ký APK sau xuất. JDK/SDK được cấu hình trong Godot self-contained cục bộ. Hướng dẫn tái tạo: [MOBILE_BUILD.md](MOBILE_BUILD.md).
- Đã tạo `build/android/CityBuilder-debug.apk` (~55 MiB), ARM64 + x86_64, package prototype `com.example.citybuilder`, phiên bản 0.4.0. Chữ ký APK v2/v3 hợp lệ, cài được trên emulator API 35. Có ảnh menu và mô hình 3D thật: `build/reports/android-compatibility.png`.
- Android dùng Compatibility/OpenGL ES 3 sau khi thử Mobile/Vulkan trên emulator SwiftShader bị màn hình đen và lỗi `QueuePresentKHR`. Cấu hình iOS vẫn là Mobile. Chưa đo FPS, RAM, nhiệt hoặc nghiệm thu điện thoại thật.
- Safe area áp dụng cho cả Android/iOS. Nút Back Android lưu thay đổi và mở menu tạm dừng; khi đang trong menu không thoát game. Bộ kiểm tra mới đạt **192 passed, 0 failed**; thêm hai kiểm tra hành vi Back.
- Đã kiểm tra chạm **Thành phố mới**, xác nhận, mở lời dẫn chương 1 và bấm Back trên emulator dùng GPU Intel/GLES ở 1280 × 720. Back đưa về menu, tiến trình game vẫn chạy. Ảnh: `build/reports/android-gpu-menu.png`, `android-playing.png`, `android-back-menu.png`; log: `android-gpu-runtime.log`. Đây là kiểm tra mở game/thao tác đầu, chưa phải chơi hết chiến dịch hoặc kiểm thử điện thoại thật.
- Xuất lại `build/ios/CityBuilder.xcodeproj`; Xcode **26.5 (17F42)** ghi `BUILD SUCCEEDED` cho iPhone ARM64 và Simulator x86_64. App chưa ký nằm ở `build/derived-iphoneos/Build/Products/Debug-iphoneos/CityBuilder.app`; bản Simulator ở thư mục `build/derived-iphonesimulator/` tương ứng.
- Đã cài và launch bản Simulator trên iPhone 11 / iOS 26.5. Ảnh hiện ở màn hình splash; log ghi bước tạo context OpenGL ES 3.0. Chưa xác nhận tới menu hoặc chơi được trên iOS, không coi launch thành công là nghiệm thu gameplay. Chưa có bản ký/cài iPhone thật, IPA hay TestFlight; cần Apple Team và bundle ID riêng.
- Toolchain hiện tại: Godot `4.6.stable.official.89cea1439`, OpenJDK 17.0.21, Android SDK build-tools 35.0.0 / platform 35. Archive Godot và TPZ đã đối chiếu SHA-512 với checksum chính thức của release trước khi dùng. Engine giữ nguyên app bundle ở `build/toolchain/Godot.app`.
- Log hiện hành: `build/reports/tests.log`, `export-android.log`, `android-signature.log`, `export-ios.log`, `xcode-iphoneos.log`, `xcode-iphonesimulator.log`. Các mốc Xcode 27.2 và giới hạn kết nối Simulator bên dưới là lịch sử ở môi trường trước, không phải kết quả máy hiện tại.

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

## Phần còn thiếu trước khi nghiệm thu — hiện hành 0.4.9

1. Kiểm chứng lớp dịch vụ, dự án, xe và âm thanh bằng UI Android/iOS. 0.4.6 đã tới menu trên iPhone 17 Simulator, nhưng automation bấm trong màn game bị AXError; chưa xác nhận thao tác mobile. Template Simulator hiện chỉ có x86_64, không phải ARM64.
2. Chơi đủ vòng trên mobile; kiểm tra cảm ứng hai ngón, safe area và cảm giác pan/zoom/xây/sửa. Fixture macOS và headless không thay kết quả này.
3. Chốt Apple Team ID, bundle ID, tên game và thiết bị/iOS tối thiểu; ký bản chạy máy và phân phối TestFlight.
4. Kiểm chứng model dịch vụ mới, cân bằng giá/tăng trưởng và hoàn thiện phản hồi hình ảnh/âm thanh qua chơi thử.
5. Mở đất, nâng cấp, kéo đường và di chuyển đã có ở 0.4.2–0.4.4; mốc E có code ở 0.4.6. Mốc F đã bắt đầu ở 0.4.7; còn cân bằng, nghiệm thu lựa chọn đầu tư và đo giới hạn render trên thiết bị.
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
- Repo Git hiện đã có; mốc 0.4.4 ở commit `67f7071`. Ghi nhận “chưa có Git” trong kế hoạch gốc là hiện trạng lúc khảo sát ban đầu.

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

## Địa hình nặn tự do, phong cách hiện đại, kỳ quan — 20/12/2026
Chi tiết ở `docs/TERRAIN_AND_MODERN.md`:
- Đất nặn mượt kèm hồ và mực nước. Nhà và đường bám địa hình; đường qua nước thành cầu.
- Chuyển sang phong cách hiện đại kiểu Úc/Anh.
- Thêm ngày đêm, thời tiết, đèn đường.
- Thêm cọ trồng cây, thống kê, chụp ảnh, cài đặt và 14 kỳ quan thế giới.
- Bản lưu lên schema v6; bản lưu cũ vẫn đọc được.
- `build.py check`: 1088 bài kiểm tra đạt, 0 lỗi.
