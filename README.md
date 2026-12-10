# City-Builder

Game xây dựng thành phố 3D phát triển từ bộ kit của Kenney, dùng Godot **4.6 stable**. Hướng phát hành đầu tiên: iOS.

Định hướng đang triển khai: [kịch bản game — Từ con đường nhỏ](docs/GAME_SCENARIO.md), dựa trên [so sánh 7 game và plan tổng hợp](docs/GAME_RESEARCH_AND_MASTER_PLAN.md). Bản 0.4.0 đã có chiến dịch, gợi ý xây, model dịch vụ riêng và cư dân minh họa; xem [phạm vi bản trải nghiệm](docs/LIVING_CITY_IMPLEMENTATION.md).

Đã triển khai tiến trình 3 chương/12 mục tiêu, lời nhắn cư dân, kết chương, công viên có vùng tác dụng, thương mại theo nhu cầu và thời gian khôi phục khi thiếu dịch vụ. Xem [luật và hành trình đã triển khai](docs/CAMPAIGN_IMPLEMENTATION.md). Nền tảng gồm xây/bán công trình, camera cảm ứng, dân số, đường kết nối, điện/nước và thuế/chi phí. Đây là prototype; trạng thái build và phần chưa nghiệm thu được ghi rõ trong [báo cáo triển khai](docs/IMPLEMENTATION_STATUS.md).

## Chạy thử

Bản trải nghiệm mới cho Mac: `build/macos/CityBuilderLivingPreview.app`. Bản kịch bản trước vẫn ở `build/macos/CityBuilderStoryPreview.app`. Bản V2 trước đó vẫn nằm ở `build/macos/CityBuilderPreviewV2.app`. Xem [phân tích UI/UX](docs/GAME_UX_REVIEW.md). Bản Mac phục vụ xem thử; đích phát hành chính vẫn là iOS. Nếu double-click app không mở, chạy [file mở bằng Terminal](scripts/run_preview.command); bản xem thử này lưu riêng trong `build/preview-data/`.

Mở `project.godot` bằng Godot 4.6 rồi bấm F5. Chọn **Thành phố mới** để chơi theo mục tiêu, hoặc **Khám phá thành phố mẫu** để xem bố cục có sẵn.

1. Kéo dài đường vào hiện có; chọn một loại công trình ở thanh dưới.
2. Chạm/click một ô đất để xem trước, dùng **Xoay**, rồi **Xây** để xác nhận.
3. Đặt nhà cạnh đường đã nối; đặt trạm điện và trạm nước cạnh đường để đón cư dân.
4. Theo mục tiêu từng chương: đón cư dân, xây công viên gần nhà, theo dõi thu/chi qua 3 kỳ, rồi mở cửa hàng và phát triển thị trấn.
5. Bấm **Bán** rồi chọn công trình; xem tác động trước khi xác nhận để hoàn 50% giá xây. Khi thiếu dịch vụ, có 20 giây mô phỏng để khôi phục trước khi dân bắt đầu rời đi.
6. Chạm mục tiêu bên trái để xem sẵn công trình và vị trí gợi ý; có thể chọn ô khác, xoay hoặc hủy. Chỉ trừ tiền khi bấm **Xây**.
7. Lời nhắn ở các mốc sẽ tạm dừng game. Chọn tiếp tục hoặc lưu/tạm dừng; tiến trình và lời nhắn đã xem được giữ khi mở lại. Menu có tùy chọn **Giảm chuyển động**.

Điện, nước và cửa hàng đã có model riêng. Cư dân minh họa đi trên đường đã nối khi thành phố có người ở; dấu báo trên công trình chỉ rõ thiếu đường/điện/nước/công suất. Đường trung tâm có nhãn **Đường vào** là điểm nối của thành phố.

## Điều khiển

| Thao tác | Hành vi |
|---|---|
| Kéo một ngón / kéo chuột trái trên bản đồ | Di chuyển camera |
| Chụm hai ngón / con lăn chuột | Zoom |
| Chạm/click ngắn trên bản đồ | Chọn ô hoặc xem thông tin |
| Thanh công trình | Chọn loại và xem giá |
| Nút Xây / Bán | Xác nhận thao tác, kiểm tra lại tiền và ô đất |
| Nút Xoay | Xoay công trình 90 độ |
| Nút Hủy | Quay về chế độ xem |
| Nút Xoay góc / Về tâm | Điều khiển góc nhìn |
| WASD / F | Di chuyển / đưa camera về tâm trên desktop |
| Q / E | Đổi loại công trình |
| Chuột phải / Enter / Esc | Xoay / xác nhận / hủy |
| Delete | Chuyển sang công cụ bán |
| F1 / F2 / F3 | Lưu / mở save / mở bản đồ mẫu |

Kéo camera và pinch không tự xây công trình. Mọi thao tác mua/bán đều cần xác nhận.

## Lưu tiến trình

Save mới: `user://city-v1.json`, có bản dự phòng `.bak`. Tự lưu sau chỉnh sửa xây dựng, định kỳ và khi app chuyển nền; có nút **Lưu** chủ động. Menu/chuyển nền tạm dừng mô phỏng; bản đầu không tích lũy thu nhập khi tắt game.

File `map.res` của kit cũ không bị ghi đè và không tự chuyển đổi. Bản đồ mẫu trong project vẫn dùng được.

## Kiểm tra và xuất iOS

```sh
python3 scripts/build.py doctor
python3 scripts/build.py check
```

Xem [hướng dẫn setup/build iOS](docs/IOS_BUILD.md), [kế hoạch phát triển](GAME_DEVELOPMENT_PLAN.md) và [trạng thái nghiệm thu](docs/IMPLEMENTATION_STATUS.md). `build/` chứa toolchain và artifact cục bộ, không đưa vào Git.

## Thêm công trình

Tạo Resource `Structure` trong `structures/`, gán model, giá, loại, sức chứa/công suất, chi phí và mức mở khóa. Thêm vào mảng `structures` của node `Builder` trong scene chính. Tên file tài nguyên là ID của save; khi đổi tên cần xử lý migration. Giá trị kinh tế nằm ở `.tres`, không cần đổi thuật toán để cân bằng.

### License

MIT License

Copyright (c) 2026 Kenney

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

Assets included in this package (2D sprites, 3D models and sound effects) are [CC0 licensed](https://creativecommons.org/publicdomain/zero/1.0/)
