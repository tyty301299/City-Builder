# iOS Simulator QA — 0.4.10 / build 14

## Kiểm tra logic trên iOS Simulator — 19/12/2026

Chạy `python3 scripts/simulator_session.py --device UDID` sau khi đã build Simulator. Lệnh dùng một bản sao riêng có hậu tố `.simulatorqa.session`, thay PCK bằng bản kiểm thử và lưu dưới thư mục riêng theo PID. Kịch bản gọi logic game và tắt vòng vẽ trong thời gian mô phỏng. Không dùng kết quả này để xác nhận chạm, hiệu năng hay thời lượng chơi của người thật.

Đạt 33/33 kiểm tra sau 900 giây mô phỏng, 12/12 mục tiêu, 210 dân, $13.312, 20 ô, 5 lời nhắn, 3 lần tạo lại scene để mở save. Kết quả và manifest nằm ở `build/evidence/ios-simulator/run-1797682778516959000/`. stderr có cảnh báo tạo marker khôi phục của iOS khi khởi động.

## Menu trên Apple Software Renderer — 19/12/2026

Godot 4.6 debug, iPhone 17 iOS 26.5 x86_64, cửa sổ 2622 × 1206. Helper `run-simulator` truyền `CITY_BUILDER_RENDER=light` khi mở bundle QA. Trên iOS Simulator dùng renderer phần mềm, game giữ HUD ở độ phân giải cũ, đặt tỉ lệ 3D 0,5, tắt MSAA 3D và bóng mặt trời, giới hạn 30 FPS. Menu bỏ cảnh mẫu và tạm tắt 3D. Hàm `_start()` bật lại 3D khi chơi.

Mỗi lần mở mới bỏ qua 3 tín hiệu `process_frame` rồi ghi 30 khoảng thời gian bằng đồng hồ đơn điệu vào `user://simulator-light.jsonl`. Đơn vị trong file là µs. Bảng dùng ms, P95 và P99 lấy theo thứ hạng làm tròn lên. Đây là nhịp xử lý đầu phiên của Godot, chưa đo FPS hiển thị hoặc thời gian phản hồi chạm.

| Menu | PID | Trung vị | P95 | P99 | Vượt 33,3 ms |
|---|---:|---:|---:|---:|---:|
| Chế độ nhẹ còn nền 3D | 41453 | 1864,4 | 3916,6 | 17040,8 | 30/30 |
| Bỏ nền 3D | 42114 | 333,4 | 486,0 | 1199,4 | 30/30 |
| Bỏ nền 3D, mở lại | 42375 | 329,5 | 1029,0 | 1838,0 | 30/30 |

Lượt `baseline` giữ cấu hình gốc chưa ghi đủ nhóm 10 mẫu đầu trước khi cập nhật. Không ước tính mức cải thiện so với bản gốc. Dữ liệu cục bộ trong `build/evidence/ios-simulator/` ở `run-1797679588336705000/light.jsonl` và `run-1797681545463998000/{flat,repeat}.jsonl`.

24 kiểm tra Python và 696 kiểm tra game đạt. Đã audit PCK, build, cài và quan sát menu. CUA chọn cửa sổ iPhone 17 qua Window nhưng mục chuyển phím trong I/O vẫn bị vô hiệu hóa. KP Enter và chạm Mở bản lưu chưa đưa vào thành phố. Save QA còn $9.910 và 6 ô đường. Cần kiểm chứng chuyển sang 3D khi mở save và thao tác gameplay. Chưa đo trên máy thật.

## Luồng QA riêng — 17/12/2026

- Thêm `./scripts/run_simulator.command` và `python3 scripts/build.py run-simulator`. Helper đối chiếu source fingerprint, version/build, kiến trúc, PCK và executable; cài app clone có bundle ID `com.example.citybuilder.simulatorqa` để dữ liệu QA tách khỏi app thường. Cache clone được kiểm tra trước khi dùng. Không reset/erase, gỡ hoặc terminate app thường.
- Lượt đầu: export iOS lại theo source hiện hành, audit **696 kiểm tra game**; Python **24/24** đạt; Xcode **BUILD SUCCEEDED** cho Simulator x86_64. `simctl install` host timeout sau 60 giây, nhưng lần đọc sau xác nhận guest đã cài đúng bundle/version/build và hash PCK/executable. `simctl launch` trả PID 20623. Manifest: `build/evidence/ios-simulator/run-1797517563539217000/manifest.json`.
- Đọc container xác nhận app thường dùng `6E3C33BF-4E22-490C-A26B-C39735D9A1BF`, QA dùng `8E3C2652-5860-4613-A346-466B634DD531`; bundle app cũng khác nhau. Lượt thứ hai bỏ qua install đúng, đọc lại identity cài và launch trả PID trong 3,2 giây: `build/evidence/ios-simulator/run-1797517841808338000/manifest.json`.
- CUA ban đầu thấy splash Kenney StarterKit; sau thời gian chờ dài menu đã hiện. Chạm **Tạo chiến dịch** thành công, lời chào Chương 1 mở; tiếp tục vào thành phố được và bảng **Xây dựng → Đường sá** hiện. HUD cho thấy $10.000, dân số 0 và tiến độ 3/5 đoạn đường, gồm ba đoạn đầu. Bảng hiện nút **Kéo đường · $25/ô**.
- Đã commit được một đoạn đường nối với lối vào; toast xác nhận `Đã xây 1 ô đường · -$25`, HUD còn $9.975 và mục tiêu lên 4/5. Một loạt chạm sau bị trễ/`AXError.cannotComplete`; có thêm một đoạn đường ở vị trí rời. Đọc save QA xác nhận cash $9.950, 5 ô road, chỉ 4 road nối với lối vào; ô rời ở `(-4,-1)`. Không sửa trực tiếp save. Hiện chưa đạt 5/5.
- Thao tác chạm tiếp theo vào danh mục/ô đất tiếp tục thất bại hoặc được xử lý trễ; chưa đặt nhà, điện/nước/công viên. Không suy ra hoàn tất vòng gameplay từ việc bảng xây dựng đã hiện.
- Lượt tiếp tục: save QA vẫn ở $9.950, 5 đoạn đường, 4 đoạn nối. Cửa sổ Simulator có lúc mất focus; gọi `Raise`/đưa Simulator lên trước làm cửa sổ active lại nhưng chạm **Nhà ở** vẫn trả `AXError.cannotComplete`. Không xác nhận thêm build, không sửa save; dừng tại danh mục đường để giữ trạng thái có thể xem lại.
- Lượt kiểm tra kế tiếp: mở **I/O → Send Keyboard Input to Device** cho phép dùng `Tab` để chuyển sang **Nhà ở** và chọn preview **Nhà phố A ($180)**. Không chọn được ô bản đồ vì thao tác tọa độ gặp `noWindowsAvailable`/`AXError.cannotComplete`; chưa bấm xác nhận xây và không trừ tiền. Đã tắt lại chế độ capture; game trở về màn thành phố với $9.950.
- Lượt kiểm tra tiếp theo: trong keyboard capture, phím `E` chuyển sang preview **Nhà phố B ($350)**; `Escape` hủy preview và đưa game về màn thành phố, không thay đổi tiền/save. Tap tọa độ để chọn ô vẫn gặp `noWindowsAvailable`; capture đã được tắt lại.
- Lượt kiểm tra sau cập nhật input: `python3 scripts/build.py check` đạt **696/696**; Xcode Simulator x86_64 build, cài đúng bundle QA và launch thành công. Manifest: `build/evidence/ios-simulator/run-1797525407089358000/manifest.json` (PCK SHA-256 `e45d19700c0492a8af09a9ed1981dbc5f5da21cf6a73c45ceb263fbf5c0ab86d`). `KP_Enter` mở save campaign; mũi tên chọn ô và xác nhận đặt **Đường có đèn · -$40**. Save xác nhận cash **$9.910**, 6 ô đường tổng cộng; ô mới ở **(5,0)** không nối mạng nên nhiệm vụ vẫn **4/5**. Đây là kiểm tra đến bước commit, nhưng đường mới chưa nối với lối vào. Capture và hardware keyboard đã tắt, Simulator đã trả về landscape; app thường không bị sửa. Tap tọa độ CUA vẫn lỗi `noWindowsAvailable`.
- Save `city-v1.json` có trong Documents của container QA, với `play_mode=campaign`, cash $10.000, population 0 và story `welcome` đã xem. Đã terminate/launch **chỉ bundle QA**; simctl trả PID 21183. Sau thời gian render, menu hiện **Đã có bản lưu riêng · Mở để tiếp tục**. Chạm **Mở bản lưu** đưa trở lại thành phố và hiện toast **Đã mở · Chiến dịch**, HUD $10.000, 0 dân và tiến độ 3/5 đoạn đường. Đây là kiểm chứng save/resume cho trạng thái ban đầu của chiến dịch, chưa phải tiến trình xây dựng nhà/dịch vụ.
- Một truy vấn `simctl` giữa lượt báo CoreSimulatorService mất kết nối; `simctl list devices` sau đó hoạt động lại. Chưa kết luận splash dài do app hay dịch vụ Simulator.
- Thành phố thường không bị thao tác. Install/container-isolation, mở save, preview/chọn ô bằng bàn phím và commit xây trên iOS Simulator đã đạt. Save QA hiện $9.910 với 6 ô đường, 4 ô nối mạng; ô rời cũ ở `(-4,-1)` và đoạn mới ở `(5,0)`. Nhà/dịch vụ/cư dân và hoàn tất mục tiêu vẫn chưa nghiệm thu.

Ngày thực hiện: **16/12/2026**. Agent `city-builder` tiếp tục mốc F theo ưu tiên Simulator. Lượt đầu bị chặn bởi install timeout và điều khiển UI; **lượt kiểm tra tiếp theo đã mở được app 0.4.10/build 14 và quan sát menu/thành phố ban đầu**. Chưa nghiệm thu toàn bộ gameplay bằng thao tác tự động.

## Cập nhật: app đã mở được

- Log `MobileInstallation/mobile_installation.log.0` xác nhận cài Developer thành công lúc **23:04:42** (11 → 14), sau đó retry 14 → 14 thành công lúc **23:04:53**, LaunchServices lưu lúc **23:04:55**. Các lệnh host đã timeout trước đó nhưng giao dịch guest vẫn tiếp tục và hoàn tất muộn; không cần cài lại hoặc reset máy ảo.
- Bundle mới `12193444-8184-4DF9-9FF9-4C25AE1C7228/CityBuilder.app` có version **0.4.10/build 14**; executable x86_64, Mach-O platform IOSSIMULATOR, minOS 15/SDK 26.5. PCK nhúng giữ hash hiện hành đã đối chiếu. Không tìm thấy crash CityBuilder trong các thư mục crash đã quét; đây không phải bảo đảm mọi luồng đều không crash.
- `simctl launch` trả exit 0/PID **17251**. Phiên cha dùng CUA quan sát menu thật ở landscape với ba chế độ và nút Tạo chiến dịch. Ảnh Simulator lưu sau đó tại `build/evidence/simulator-launch-fix/opened.png` cho thấy cảnh đầu Chiến dịch, $10.000, 3 ô đường, mục tiêu 1/12. PNG từ simctl giữ hướng buffer dọc; cửa sổ Simulator đã hiển thị landscape.
- Phiên cha chỉ đọc cửa sổ/ảnh, không bấm Tạo hoặc tiếp tục lời chào. Save trong Documents có 3 đường/0 dân và welcome đã xem, nhưng chưa xác định người thực hiện thao tác đó; không tính thành kiểm thử UI tự động. Không xác nhận pinch, xây/hủy hoặc save/resume chỉ từ ảnh này.
- Đã truyền đối số dự định lưu QA khi launch, nhưng file hiện ở Documents gốc; chưa chứng minh iOS/phiên app đang chạy nhận đối số `--save-dir`. Giữ nguyên save này; cần kiểm tra chuyển tiếp đối số riêng trước phiên QA cô lập sau.

Evidence bổ sung: `build/evidence/simulator-launch-fix/launch-verification.json`, `installed-before-launch.json`, `child-artifact-inventory.json`, `child-installer-events.log`, `child-final-data-container.json`, `opened.png`. Không đổi gameplay, engine, renderer, version hoặc signing; giữ nguyên phiên game đang mở. Các mục dưới ghi lại **lượt đầu trước khi guest cài xong**, không còn mô tả trạng thái install hiện tại.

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

## Kết quả lượt đầu và bước tiếp theo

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

Khi chốt lượt đầu đã giữ Simulator mở, chưa launch bản hiện hành. Sau cập nhật ở đầu trang, app 0.4.10 đã cài và mở được; việc tiếp theo là xác minh ô QA và khả năng điều khiển Simulator rồi thực hiện ma trận thao tác. Các timeout cài app cần đối chiếu lại bundle/log trước khi retry, vì guest có thể vẫn đang xử lý.

Evidence cục bộ: `build/evidence/simulator-qa/artifact-preflight.json`, `environment.json`, `runtime-manifest.json`, `save-inventory-before.json`, `save-inventory-after.json`, `installed-bundles-after.json`, `install-result.json`, `install-retry.log`, `guest-log-result.json`, `guest-installd.log`. Không đổi source, version, signing, TestFlight hoặc trạng thái nghiệm thu mốc F từ kết quả môi trường này.
