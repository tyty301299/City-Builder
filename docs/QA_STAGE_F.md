# Mốc F — kiểm chứng bản chơi, 0.4.7 / build 11

Mốc F đang thực hiện, chưa nghiệm thu thiết bị thật hoặc phát hành. Bản này sửa gián đoạn thao tác, chạy chiến dịch qua một phiên mô phỏng dài và kiểm tra gói xuất độc lập với source.

**Thứ tự kiểm thử hiện tại:** ưu tiên iOS Simulator theo yêu cầu chủ dự án. Dùng bản build khớp source để thử UI, xây/hủy, dịch vụ/camera và lưu/đóng/mở lại; ghi runtime/thiết bị và bằng chứng từng bước. Chưa chuyển điều kiện nghiệm thu điện thoại thật hoặc FPS/RAM/nhiệt sang Simulator. Xem [quy trình của agent](CITY_BUILDER_AGENT.md).

Lượt agent ngày 16/12 đã [boot iPhone 17 và đối chiếu artifact 0.4.10](SIMULATOR_QA.md). Lúc đầu install timeout và app còn 0.4.7; log sau đó xác nhận guest đã cài xong 0.4.10/build 14. Đã launch/quan sát menu landscape và lưu ảnh cảnh đầu Chiến dịch; không sửa source hoặc reset. CUA từng trả `AXError.cannotComplete` khi drag; ma trận xây/hủy/gesture/save-resume và ô lưu QA vẫn chưa kiểm chứng tự động. Không dùng ảnh menu/thành phố để nghiệm thu toàn bộ gameplay.

Hiện hành **0.4.10**: [đã chơi vòng đầu Chiến dịch bằng UI Mac và sửa đường gợi ý](GUIDED_ROAD_QA.md). Phiên 0.4.9 có 32 cư dân, 95% hài lòng, giữ tiền/tiến trình qua khởi động lại. Bản sửa dùng bộ tự ghép đường; **696 ca game + 8 ca đóng gói đạt**. Mac đã xem một ô nối dài đúng hướng; APK versionCode 15/iOS build 14 đã xuất. Các mục 0.4.7–0.4.9 bên dưới là lịch sử; chưa nghiệm thu mobile/người mới.

Tiếp theo đã có [0.4.8 — hộp xác nhận, cảm ứng qua HUD và bản đồ 1.024 ô](INTERACTION_QA.md), tổng 599 kiểm tra đạt. Đã thử Android QA riêng; guest boot/cài APK được nhưng gặp hộp Process system không phản hồi, nên mốc F vẫn chưa nghiệm thu mobile.

## Sửa gián đoạn

Ngày 16/12: [bản Mac độc lập 0.4.9/build 13](MACOS_PLAYTEST.md) đã qua kiểm tra app/ZIP/PCK, boot không có source và thao tác tạo Sandbox → xây nhà → lưu → đóng/mở lại bằng UI trên Intel Mac. Bộ test giữ **685 game + 8 đóng gói đạt**. Chưa thay thế kiểm chứng touch/thiết bị mobile hoặc chơi thử người mới.

Android tiếp tục lên **0.4.9/versionCode 14**: [sửa XML icon và audit 70 file tài nguyên](ANDROID_RESOURCE_QA.md), qua chữ ký/căn chỉnh; **685 kiểm tra game + 8 kiểm tra đóng gói đạt**. iOS giữ build 13. Chưa có thiết bị Android kết nối để thử launcher hoặc cập nhật giữ save.

Ngày 15/12: [0.4.9 thêm gợi ý lựa chọn phát triển](GROWTH_CHOICES.md), **685 kiểm tra đạt**. Bản mới có thay đổi giao diện/gameplay guidance, cần dùng artifact 0.4.9/build 13 khi thử thẻ lựa chọn; các số 599/604/638 bên dưới là mốc trước.

Phần công cụ tiếp theo: [đo tải cập nhật/render](PERFORMANCE_QA.md), ba cảnh 64/1.024 ô và lớp Điện, có 900 mẫu cùng ảnh render. Ở lượt bổ sung công cụ đo, bộ test đạt **604 passed, 0 failed**; năm ca mới kiểm tra thống kê thời gian. APK/PCK 0.4.8 vẫn là artifact đã xuất ở lượt 599 test; phần bổ sung này chỉ là tooling bị loại khỏi gói chơi. Chưa đo FPS/RAM/nhiệt điện thoại thật.

Tiếp theo đã kiểm chứng [hai tuyến đầu tư](INVESTMENT_QA.md): nâng cấp giữ đất 16 × 16 hoặc mua đất 24 × 24/xây thêm nhà, cùng checkpoint, đủ 12 mục tiêu và giữ trạng thái qua mở lại. Source hiện đạt **638 passed, 0 failed**. Hai kịch bản tự động không thay cho điều kiện quan sát người mới tự chọn bố cục của mốc C/D.

Trước đây menu/Back/xuống nền hủy Kéo đường, Di chuyển, Nâng cấp, Mở đất và preview dự án, nhưng còn giữ **Xây từng ô/Bán**. Khi quay lại, người chơi có thể thấy lại lựa chọn chưa xác nhận của phiên trước.

0.4.7 hủy mọi công cụ đang chỉnh sửa về chế độ Xem khi vào menu, Back Android hoặc mất focus/xuống nền. Không đặt/xóa công trình, không trừ/hoàn tiền. Gesture đang nhận cũng được dọn. Chọn thông tin ở chế độ Xem vẫn được giữ vì không phải giao dịch đang chờ.

`SessionChecks` tái hiện 6 lỗi trước sửa: hai công cụ × menu/nền/Back. Đã sửa danh sách hủy tại điểm điều hướng chung, không sửa dữ liệu kinh tế hoặc save. Cả 6 ca qua sau sửa; log trước sửa trong `build/evidence/qa-stage-f/interruptions-before-fix.log`.

## Phiên chiến dịch tự động

**900 giây mô phỏng**, không phải 15 phút chơi bằng tay hoặc đo thời gian thực:

| Kết quả | Giá trị |
|---|---|
| Thành phố | Chiến dịch mới, đất 16 × 16 |
| Mục tiêu | Đủ 12/12, 5 lời nhắn xuất hiện một lần |
| Cuối phiên | 210 cư dân, $13.041, 23 ô công trình |
| Hạ tầng/ngân sách | Hài lòng ≥ 80%, thu ≥ chi, không âm tiền |
| Mở lại | 3 lần hủy scene và tạo scene mới từ bản lưu, trạng thái giữ nguyên |
| Xuống nền | 3 thời điểm; thử cộng 120 giây khi ở nền không làm tăng thời gian/tiền/hoạt động |
| Chuyển chế độ | Xây Sandbox giữa phiên rồi mở lại đúng Chiến dịch, hai ô không lẫn dữ liệu |
| Lỗi bản lưu | Làm hỏng primary trong dữ liệu test, khôi phục đúng backup mới nhất |
| Hoạt động minh họa | Không vượt 6 xe/12 người đi bộ; không ghi actor/UI vào JSON |

Dữ liệu riêng trong `build/test-data/session-*/`. Kết quả máy đọc được: `build/evidence/qa-stage-f/simulated-session.json`. Không sửa ô của người chơi. Tổng bộ kiểm tra hiện hành: **567 passed, 0 failed**, thêm 33 kiểm tra phiên chơi so với mốc E.

## Kiểm tra gói xuất

- Preset chơi bình thường Android/iOS/macOS loại `tests/`, tài liệu, helper và các scene/script `*_review`. Preset macOS UI Review chuyên dụng giữ mục đích riêng.
- APK phải có manifest, DEX, thư viện ARM64 và không chứa fixture kiểm thử; chữ ký vẫn được kiểm tra sau export.
- `audit-pack` chạy Godot với **thư mục dự án rỗng** và PCK đã xuất. Nó đối chiếu version với source, xác nhận tài nguyên gameplay và từ chối fixture. Sau đó boot chính payload ở chế độ headless. Source bên ngoài không thể bù một file bị thiếu trong gói.
- Kiểm tra trước sửa xác nhận 8 scene/script review còn nằm trong PCK 0.4.6; log `export-audit-before-fix.log` được giữ trong evidence. Kết quả gói 0.4.7 nằm trong `build/reports/audit-pack.log`, `packaged-boot.log`.
- File [mở game trên Mac](../scripts/run_preview.command) chạy project hiện hành bằng Godot cục bộ hoặc `/Applications/Godot.app`, dùng Compatibility và save riêng `build/preview-data/`. Không còn mở âm thầm gói `.app` 0.4.0 cũ. Các gói `.app` cũ vẫn được giữ.

Tái tạo:

```sh
python3 scripts/build.py check
python3 scripts/build.py export-android
python3 scripts/build.py export-ios --unsigned
python3 scripts/build.py audit-pack --pack build/ios/CityBuilder.pck
python3 scripts/build.py compile-ios --sdk iphoneos
python3 scripts/build.py compile-ios --sdk iphonesimulator
```

## Thiết bị và giới hạn kiểm chứng

- Android: `adb devices -l` không có thiết bị kết nối. Không khởi động lại AVD đang có lịch sử System UI/Process system ANR. APK build không thay cho chơi trên Android.
- iOS: iPhone 17 Simulator/iOS 26.5 đang mở, chưa có app/save game trước lượt này. Đã cài/mở 0.4.6, qua splash và quan sát menu có Khu phố/Âm thanh; đã xoay khung sang ngang. Ảnh: `build/evidence/qa-stage-f/ios-046-first.png`.
- Computer Use đọc được cửa sổ và menu hệ thống Simulator, nhưng bấm vào màn game trả `AXError.cannotComplete`, kể cả sau Raise/Fit Screen. Chưa xác nhận tạo Sandbox, đặt công trình, pinch hoặc lưu/mở bằng touch iOS. Không dùng ảnh menu làm bằng chứng các thao tác này.
- Đã kiểm tra container app trước cập nhật: chưa có 6 file thành phố/backup hoặc `preferences.cfg`; manifest tại `ios-save-manifest.json`. Không chép hoặc tạo thành phố giả trong container để thay cho chơi thật.
- APK 0.4.7/build 11 đã xuất và xác minh chữ ký; Xcode build thành công iPhone ARM64 chưa ký và Simulator x86_64. Đã cập nhật Simulator lên 0.4.7, đọc đúng Plist/build và đối chiếu PCK trùng export. Container data đổi UUID sau cập nhật, đã đọc container mới để xác nhận không phát sinh/thay file save. Ảnh cuối `ios-047-final.png` còn ở splash; chưa kiểm chứng menu hoặc thao tác của 0.4.7. Manifest/hash nằm trong `build-manifest.json` cùng thư mục evidence.
- `devicectl` báo một iPad (A16) available/paired; hai iPhone được ghép đôi hiện unavailable. Chưa có Apple Team ID trong preset. Bản ARM64 chưa ký không cài được lên thiết bị thật; chờ Team ID/bundle ID do chủ dự án chọn trước bước ký. Chưa upload TestFlight/store.
- Chưa đo FPS, RAM hoặc nhiệt trên thiết bị thật. Không suy ra kết quả đó từ số actor giới hạn, headless hoặc Simulator.

## Phiên chơi bằng tay còn cần thực hiện

Dùng ô thử riêng và ghi thiết bị/phiên bản. Nếu thử lại một ô đã có dữ liệu, chỉ tạo lại khi chủ ô xác nhận.

1. Tạo Chiến dịch; đi từ lời chào đến cư dân, kỳ thu đầu và khu xanh, ghi chỗ mắc mà không hướng dẫn miệng.
2. Tạo Sandbox khác ô; kéo đường, đặt nhà/dịch vụ, pan/pinch; thử hủy một preview, thiếu tiền trong Chiến dịch và ô bị chiếm.
3. Xem bốn lớp dịch vụ; bỏ một trạm nước rồi phục hồi, kiểm tra có hiểu nguyên nhân và phạm vi công viên không.
4. Nâng cấp nhà, di chuyển và xem mở đất; vào menu/xuống nền khi đang xem trước, xác nhận không mất tiền hoặc công trình.
5. Tạo góc sinh hoạt quanh 3 nhà, xem xe/nhóm cư dân; bật/tắt Giảm chuyển động và Âm thanh.
6. Lưu, đóng app, mở lại; chuyển qua ba ô, đối chiếu tiền, công trình, tiến trình và cài đặt.
7. Chơi đủ phiên 15 phút trên máy thật; ghi thời gian đến các mốc, thao tác sai, lý do dừng và việc muốn làm tiếp. Đo FPS/RAM/nhiệt ở cảnh đã ghi số công trình.

Giữ các mục trên là **chưa kiểm chứng** cho đến khi có kết quả thực; một người/phiên tự động không đại diện cho nhóm playtest mới trong roadmap.
