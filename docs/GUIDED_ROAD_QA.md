# Đường gợi ý tự ghép — 0.4.10

Ngày kiểm tra: **16/12/2026**. Khi chạm mục tiêu nối đường đầu chiến dịch, ô mới giờ dùng cùng bộ preview/tự ghép với **Kéo đường**. Đường nối dài đúng trục; khi tạo nhánh, ô đường cũ đổi thành góc/ngã ba theo vị trí lân cận sau khi xác nhận. Giá vẫn $25 mỗi ô mới; preview, hủy hoặc vào menu không sửa thành phố.

## Lỗi tìm được khi chơi bằng UI

Trên app Mac **0.4.9/build 13**, đã tạo Chiến dịch từ ô mặc định ban đầu trống, làm theo gợi ý qua 5 mục tiêu: 5 ô đường, 2 nhà, điện, nước và vườn cây. Khu phố có **32 cư dân, 95% hài lòng**. Hủy preview không trừ tiền; vào menu hủy nhà chưa xác nhận. Sau lưu/đóng/khởi động lại, quan sát đúng **$8.775**, 32 cư dân, mục tiêu 6/12 và không lặp lời chào/cư dân đầu tiên. Bản sao JSON sau đó giữ công trình/tiến trình; tiền và đồng hồ tiếp tục đổi khi chơi.

Qua hình ảnh và JSON, hai đường gợi ý đầu tuyến có orientation 0 trong khi đường vào dùng 16: model quay ngang dù logic kết nối vẫn tính liền nhau. `Builder.show_suggestion` dùng đặt ô đơn, bỏ qua `CityBuildTools.road_plan`. Lỗi cũng xảy ra khi gợi ý nối nhánh: đường cũ không đổi model thành ngã ba.

## Sửa và kiểm tra hồi quy

`show_suggestion` chuyển gợi ý loại đường sang `begin_road`/`preview_road` cho một ô. Dùng lại giao dịch của công cụ đường để xem toàn bộ thay đổi lân cận và chỉ commit khi hợp lệ. Các loại công trình khác giữ luồng đặt ô đơn. Lời nhắc gợi ý không còn yêu cầu xoay đường thủ công.

Test [GuideRoadChecks](../tests/guide_road_checks.gd) đi qua nút mục tiêu và bộ xác nhận thật, đọc hướng model bằng basis GridMap. Repro cô lập đã chạy hai lần trước sửa, mỗi lần khoảng 2 giây: cả hai ô nối dài và ngã ba đều sai. Sau sửa, toàn bộ **696 kiểm tra game + 8 kiểm tra Python đóng gói đạt**; thêm 11 kiểm tra về:

- Preview/hủy và ngắt bằng menu giữ nguyên bản đồ/tiền.
- Hai ô nối dài đúng trục; phí và thưởng mục tiêu chỉ tính một lần.
- Nhánh mới và đường cũ có các lối ra khớp nhau sau xác nhận.
- Xác nhận lặp, thiếu tiền, lưu/mở lại không làm sai tiền hoặc hình đường.

Luồng phiên chiến dịch tự động đã cập nhật để xác nhận cả preview đường. Phiên 900 giây mô phỏng và các kiểm tra hai tuyến đầu tư tiếp tục đạt. Giá, luật kinh tế, ba ô lưu và schema 4 giữ nguyên. Không tự xoay lại đường cũ trong save; công cụ Kéo đường có thể ghép lại khi tuyến đi qua đoạn cũ và có thêm ô mới.

## Kiểm tra bản đóng gói

Mac **0.4.10/build 14** đã qua Universal 2, chữ ký ad-hoc, audit PCK, giải nén ZIP/đối chiếu hash và boot executable từ thư mục rỗng. ZIP: `build/macos/CityBuilder-0.4.10-macos.zip`; app và manifest: `build/macos/playtest-1797434168837181000/`.

Đã mở app mới với `--save-dir=build/evidence/guided-roads/native-saves` bằng đường dẫn tuyệt đối. Quan sát preview tự ghép, sau đó một ô đường đã xây nối đúng trục với đường vào, ngân sách **$9.975**. JSON QA có đúng 4 ô, tất cả orientation 16. Computer Use có lỗi `noWindowsAvailable` gián đoạn; đã đọc lại cửa sổ để xác nhận kết quả thực. Ngã ba và lưu/mở lại của bản sửa được kiểm tra tự động, chưa thử lại bằng UI native.

APK **0.4.10/versionCode 15** đã xuất, qua chữ ký/căn chỉnh và audit đủ 70 file tài nguyên. iOS **0.4.10/build 14** đã xuất project chưa ký và audit/boot PCK; **BUILD SUCCEEDED** cho iPhone ARM64 và Simulator x86_64. Plist/version/build và PCK nhúng hai app khớp export; manifest/hash tại `build/evidence/guided-roads/build-manifest.json`. Chưa có nghiệm thu thiết bị mobile thật.

Evidence cục bộ: `build/evidence/macos-campaign/` cho phiên UI 0.4.9; `build/evidence/guided-roads/` cho bản sửa. Log repro trước/sau tại `build/reports/guided-roads-*.log`; test đầy đủ `tests.log`, `python-tests.log`. Chưa thử runtime Apple Silicon, chưa notarize Mac, chưa có phiên chơi người mới hoặc TestFlight; [mốc F](QA_STAGE_F.md) còn mở.
