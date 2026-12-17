# City-Builder

Game xây dựng thành phố 3D phát triển từ bộ kit của Kenney, dùng Godot **4.6 stable**, hỗ trợ build **Android và iOS**.

Có [agent `city-builder` cho Codex](docs/CITY_BUILDER_AGENT.md) để tiếp tục công việc theo plan, dùng các skill phù hợp và kiểm tra kết quả trước khi bàn giao.

Định hướng đang triển khai: [kịch bản game — Từ con đường nhỏ](docs/GAME_SCENARIO.md), dựa trên [so sánh 7 game và plan tổng hợp](docs/GAME_RESEARCH_AND_MASTER_PLAN.md). Bản 0.4.0 đã có chiến dịch, gợi ý xây, model dịch vụ riêng và cư dân minh họa; xem [phạm vi bản trải nghiệm](docs/LIVING_CITY_IMPLEMENTATION.md).

Khảo sát mới ngày 13/12/2026: [bảng so sánh chức năng 7 game mobile và roadmap cải thiện](docs/MOBILE_GAME_COMPARISON_AND_ROADMAP.md), gồm công cụ xây/sửa, chế độ tự do, ưu tiên tính năng và điều kiện chơi thử. Đây là đề xuất để chốt hướng, chưa thay đổi gameplay.

Hiện hành: **0.4.10 — [đường gợi ý tự ghép](docs/GUIDED_ROAD_QA.md)**: đường nối dài đúng trục và nhánh mới ghép lại ngã ba khi xác nhận. Giữ [gợi ý lựa chọn phát triển 0.4.9](docs/GROWTH_CHOICES.md), [các sửa tương tác 0.4.8](docs/INTERACTION_QA.md), [mốc E](docs/LIFE_STAGE_E.md), [bản đồ dịch vụ](docs/SERVICE_LAYERS.md), [nâng cấp nhà/mở đất](docs/DEVELOPMENT_STAGE_D.md), [Sandbox/ô lưu](docs/SANDBOX_STAGE_C.md), [kéo đường/di chuyển](docs/BUILD_TOOLS_STAGE_B.md) và [giao diện/camera](docs/UI_STAGE_A.md). [Mốc F](docs/QA_STAGE_F.md) còn kiểm chứng thiết bị thật, chơi thử và bản iPhone có ký.

Đã triển khai tiến trình 3 chương/12 mục tiêu, lời nhắn cư dân, kết chương, công viên có vùng tác dụng, thương mại theo nhu cầu và thời gian khôi phục khi thiếu dịch vụ. Xem [luật và hành trình đã triển khai](docs/CAMPAIGN_IMPLEMENTATION.md). Nền tảng gồm xây/bán công trình, camera cảm ứng, dân số, đường kết nối, điện/nước và thuế/chi phí. Đây là prototype; trạng thái build và phần chưa nghiệm thu được ghi rõ trong [báo cáo triển khai](docs/IMPLEMENTATION_STATUS.md).

## Chạy thử

**Bản Mac độc lập 0.4.10:** giải nén `build/macos/CityBuilder-0.4.10-macos.zip` rồi mở `CityBuilder.app`, không cần cài Godot. Đã xem preview và xác nhận một đường gợi ý nối đúng trục; phiên 0.4.9 đã thử Sandbox và vòng đầu Chiến dịch qua lưu/mở lại. Đây là bản thử ký ad-hoc, chưa notarize; xem [hướng dẫn và kết quả kiểm tra Mac](docs/MACOS_PLAYTEST.md).

Chạy source 0.4.10: mở `project.godot` bằng Godot và bấm F5 hoặc chạy [file mở bản hiện hành](scripts/run_preview.command). Script dùng save riêng `build/preview-data/`; app độc lập dùng thư mục dữ liệu người dùng của Godot, không tự nhập save từ source preview.

Chạy QA trên iPhone Simulator bằng [`scripts/run_simulator.command`](scripts/run_simulator.command); app QA dùng bundle ID/data riêng để giữ thành phố của app thường nguyên vẹn. Xem [hướng dẫn và kết quả Simulator](docs/SIMULATOR_QA.md).

Các artifact Mac lịch sử: `build/macos/CityBuilderLivingPreview.app`, `CityBuilderStoryPreview.app`, `CityBuilderPreviewV2.app`; đều chưa cập nhật lên source hiện hành. Xem [phân tích UI/UX](docs/GAME_UX_REVIEW.md). Bản Mac phục vụ xem thử; đích phát hành chính vẫn là iOS.

Mở `project.godot` bằng Godot 4.6 rồi bấm F5. Trong menu chọn **Chiến dịch**, **Xây tự do** hoặc **Bản mẫu**, rồi bấm **Tạo** hoặc **Mở bản lưu**. Xây tự do mở sẵn toàn bộ công trình và không dùng tiền; nhà vẫn cần đường, điện và nước để đón cư dân.

1. Vào **Xây dựng → Đường sá → Kéo đường**, kéo từ ô đầu đến ô cuối, xem tổng giá rồi bấm **Xây**. **Đổi góc** đổi hướng rẽ; **Hủy** giữ nguyên bản đồ.
2. Chạm/click một ô đất để xem trước, dùng **Xoay**, rồi **Xây** để xác nhận.
3. Đặt nhà cạnh đường đã nối; đặt trạm điện và trạm nước cạnh đường để đón cư dân.
4. Theo mục tiêu từng chương: đón cư dân, xây công viên gần nhà, theo dõi thu/chi qua 3 kỳ, rồi mở cửa hàng và phát triển thị trấn.
5. Bấm **Bán** rồi chọn công trình; xem tác động trước khi xác nhận để hoàn 50% giá xây. Khi thiếu dịch vụ, có 20 giây mô phỏng để khôi phục trước khi dân bắt đầu rời đi.
6. Chạm mục tiêu bên trái để xem sẵn công trình và vị trí gợi ý; có thể chọn ô khác, xoay hoặc hủy. Chỉ trừ tiền khi bấm **Xây**.
7. Lời nhắn ở các mốc sẽ tạm dừng game. Chọn tiếp tục hoặc lưu/tạm dừng; tiến trình và lời nhắn đã xem được giữ khi mở lại. Menu có tùy chọn **Giảm chuyển động**.
8. Chạm công trình → **Di chuyển** → chọn ô trống, xoay nếu cần rồi **Chuyển · $0**. Công trình gốc chỉ chuyển sau xác nhận; đường vào trung tâm được giữ lại.
9. Chạm nhà → **Nâng cấp** → xem mẫu/chỗ ở/phí vận hành mới rồi xác nhận. Trong Chiến dịch trả chênh lệch giá và cần mốc dân số; Xây tự do miễn phí.
10. Bấm **Đất** để xem khu hiện tại và vòng đất sắp mở. Chiến dịch mới bắt đầu 16 × 16; mở 24 × 24 từ 50 cư dân/$1.200, rồi 32 × 32 từ 100 cư dân/$2.400. Save cũ và Xây tự do có sẵn toàn bộ đất.
11. Bấm **Dịch vụ** trên thanh dưới → chọn **Đường / Điện / Nước / Công viên**. Mỗi công trình có màu và ký hiệu trạng thái; chạm nhà để xem lý do. Lớp công viên tô vùng phục vụ, điện/nước báo công suất chung của thành phố. Đóng bằng × hoặc chuyển sang xây/Ngắm phố.
12. Bấm **Khu phố → Chọn vị trí** để xem trước góc sinh hoạt phục vụ ít nhất 3 nhà. Chiến dịch mở dự án khi từng đạt 50 cư dân; Xây tự do/Bản mẫu mở sẵn. Xây đài phun nước vẫn cần xác nhận, có thể hủy; đạt bố cục thì có nhóm cư dân minh họa khi hạ tầng hoạt động. **Menu → Âm thanh** để bật/tắt âm nền và phản hồi.
13. Khi mục tiêu cần thêm chỗ ở và có từ hai phương án, chạm mục tiêu để mở **Phát triển khu phố**: xem giá/sức chứa/phí vận hành của xây hoặc nâng nhà, và giá/diện tích mở đất. Chọn thẻ chỉ mở preview, nút xác nhận chính mới mua. Thiếu dịch vụ sẽ gợi ý khôi phục trước; ×/Escape/Back đóng thẻ.

Điện, nước và cửa hàng đã có model riêng. Cư dân minh họa đi trên đường đã nối khi thành phố có người ở; dấu báo trên công trình chỉ rõ thiếu đường/điện/nước/công suất. Đường trung tâm có nhãn **Đường vào** là điểm nối của thành phố.

## Điều khiển

| Thao tác | Hành vi |
|---|---|
| Kéo một ngón / kéo chuột trái trên bản đồ | Di chuyển camera; trong Kéo đường thì vẽ tuyến xem trước |
| Hai ngón / con lăn chuột | Hai ngón kéo camera và thu/phóng; con lăn zoom |
| Chạm/click ngắn trên bản đồ | Chọn ô hoặc xem thông tin |
| Thanh công trình | Chọn loại và xem giá |
| Xây dựng | Mở danh mục công trình theo nhóm |
| Ngắm phố / Hiện giao diện | Ẩn/hiện HUD và nhãn để ngắm thành phố |
| Chạm thanh chỉ số trên cùng | Xem thu/chi, công suất và hướng dẫn |
| Nút Xây / Bán | Xác nhận thao tác, kiểm tra lại tiền và ô đất |
| Nút Xoay | Xoay công trình 90 độ |
| Nút Đổi góc trong Kéo đường | Đổi thứ tự hai đoạn vuông góc |
| Di chuyển trong bảng thông tin công trình | Chọn đích mới, xác nhận hoặc hủy; miễn phí |
| Nâng cấp trong bảng thông tin nhà | Xem mẫu kế tiếp tại ô cũ rồi xác nhận hoặc hủy |
| Đất bên phải | Xem phạm vi đất và xác nhận mua phần mở rộng |
| Dịch vụ trên thanh dưới | Xem mạng đường, công suất điện/nước, vùng công viên và lý do của từng nhà |
| Khu phố | Dự án góc sinh hoạt tùy chọn, xem trước vị trí hoặc xem đài phun nước đã đạt |
| Nút Hủy | Quay về chế độ xem |
| Nút xoay / nút tâm | Xoay góc nhìn / lấy toàn thành phố vào khung hình |
| WASD / F | Di chuyển / lấy toàn thành phố vào khung hình trên desktop |
| Q / E | Đổi loại công trình |
| Chuột phải / Enter / Esc | Xoay / xác nhận / hủy |
| Delete | Chuyển sang công cụ bán |
| F1 / F2 / F3 | Lưu / mở save / mở bản đồ mẫu |

Kéo camera và pinch không tự xây công trình. Mọi thao tác mua/bán đều cần xác nhận.

## Lưu tiến trình

Ba ô riêng: `user://city-v1.json` (Chiến dịch, giữ tên cũ), `city-sandbox-v1.json` (Xây tự do), `city-showcase-v1.json` (Bản mẫu); mỗi ô có `.bak`. Schema 4 lưu chế độ và cấp đất. Schema 1/2 đọc như Chiến dịch; schema 1/2/3 giữ toàn bộ đất 32 × 32 và chuyển sang schema 4 khi lưu. Chuyển chế độ lưu thay đổi hiện tại trước; chọn tab chưa ghi file. Tự lưu sau chỉnh sửa, định kỳ và khi xuống nền; có nút **Lưu hiện tại**. Menu/nền app hủy preview chưa xác nhận và tạm dừng mô phỏng; không tích lũy lúc tắt.

File `map.res` của kit cũ không bị ghi đè và không tự chuyển đổi. Bản đồ mẫu trong project vẫn dùng được.

## Build Android và iOS

```sh
python3 scripts/build.py doctor
python3 scripts/build.py check
python3 scripts/build.py benchmark
python3 scripts/build.py export-macos
python3 scripts/build.py export-android
python3 scripts/build.py audit-android
python3 scripts/build.py export-ios --unsigned
python3 scripts/build.py audit-pack --pack build/ios/CityBuilder.pck
python3 scripts/build.py compile-ios --sdk iphoneos
```

APK cài thử: `build/android/CityBuilder-debug.apk`, hiện **0.4.10/versionCode 15**, giữ [sửa và audit tài nguyên icon](docs/ANDROID_RESOURCE_QA.md). Project iOS: `build/ios/CityBuilder.xcodeproj`, **0.4.10/build 14**; cần chọn Apple Team và bundle ID thật trong Xcode trước khi ký/cài iPhone.

Xem [hướng dẫn setup/build hai nền tảng](docs/MOBILE_BUILD.md), [chi tiết iOS](docs/IOS_BUILD.md), [kế hoạch phát triển](GAME_DEVELOPMENT_PLAN.md) và [trạng thái nghiệm thu](docs/IMPLEMENTATION_STATUS.md). `build/` chứa toolchain và artifact cục bộ, không đưa vào Git.

[Bài đo tải render của mốc F](docs/PERFORMANCE_QA.md) chạy riêng ba cảnh 64/1.024 ô và lớp dịch vụ, ghi percentile/mẫu gốc/ảnh trong `build/evidence/performance/`. Đây là chi phí workload đồng bộ trên máy chạy, chưa phải FPS hoặc tổng RAM điện thoại.

[Hai tuyến đầu tư đã kiểm chứng](docs/INVESTMENT_QA.md): nâng cấp nhà trong khu cũ hoặc mua đất và xây thêm nhà đều hoàn thành chiến dịch từ cùng checkpoint. Source hiện có **696 kiểm tra game + 8 kiểm tra đóng gói đạt**, gồm [luồng chọn phương án 0.4.9](docs/GROWTH_CHOICES.md) và đường gợi ý; còn chơi thử người mới và kiểm chứng mobile.

## Thêm công trình

Tạo Resource `Structure` trong `structures/`, gán model, giá, loại, sức chứa/công suất, chi phí và mức mở khóa. Thêm vào mảng `structures` của node `Builder` trong scene chính. Tên file tài nguyên là ID của save; khi đổi tên cần xử lý migration. Giá trị kinh tế nằm ở `.tres`, không cần đổi thuật toán để cân bằng.

### License

MIT License

Copyright (c) 2026 Kenney

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

Assets included in this package (2D sprites, 3D models and sound effects) are [CC0 licensed](https://creativecommons.org/publicdomain/zero/1.0/)
