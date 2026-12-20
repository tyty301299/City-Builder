# Làm mới hình ảnh — "phố Việt tí hon" (19/12/2026)

Chủ dự án thấy giao diện chán so với các game xây thành phố trên iOS và đồng ý "sửa hết". Hướng đã chọn: một thị trấn Việt thu nhỏ, nắng chiều ấm, có người và xe qua lại. Đích chính là iPhone nằm ngang (renderer Mobile). Chỉ đổi hình ảnh và cảm giác thao tác; luật chơi, giá, save và chiến dịch giữ nguyên.

## Đã làm

**Cảnh và ánh sáng** — `scripts/city_scenery.gd`, `sprites/ground.gdshader`, `sprites/scenery.gdshader`, `sprites/water.gdshader`, `sprites/kit_grass.gdshader`, `scenes/main-environment.tres`
- Nắng chiều, bóng mềm, tonemap ACES, sương xa tan vào chân trời. Bỏ SSAO/SDFGI vì Mobile không dùng.
- Làng quê quanh khu đất (không xây được): ruộng lúa nhiều màu, sông có cầu và thuyền, đồi chè, tre, cây bàng, làng nhà ống với cổng làng, nông dân đội nón lá, đàn vịt. Seed cố định, dựng một lần, MultiMesh cho vật lặp lại.
- Đất đã mở là bãi cỏ, đất chưa mở là đồng cỏ hoa; lưới ô chỉ hiện khi đang xây.
- Con đường đất từ làng dẫn vào lối vào thành phố; cạnh lối vào có cây đa, quán nước, cột km… Các vật trang trí này tự ẩn khi xây lên ô của chúng, không lưu vào save.
- Ô cỏ/cây của bộ Kenney được đổi màu theo bảng màu mới.

**Giao diện** — `scripts/game_hud.gd`, `scripts/hud_theme.gd`, `scripts/city_growth_panel.gd`, `sprites/ui/*`
- Bốn ô số liệu nhỏ (tiền, cư dân, hài lòng, lãi), thẻ mục tiêu một dòng có vòng tiến độ, nút tròn bên phải, thanh dưới dạng biểu tượng.
- Danh mục xây có hình 3D lớn, giá dạng chip vàng; thanh đặt công trình có một nút xác nhận nổi bật.
- Màn mở đầu dạng màn tiêu đề game; lời nhắn nhân vật dạng thẻ hội thoại.
- Cỡ chữ tối thiểu 21 đơn vị (~11 pt trên iPhone ngang), vùng chạm ≥ 84 đơn vị (44 pt).
- Báo lỗi trên nhà là bong bóng biểu tượng (điện, nước, đường, chờ dân, công suất), gom nhóm theo khu vực, có số đếm.

**Đời sống và cảm giác chơi** — `scripts/city_feedback.gd`, `scripts/city_traffic.gd`, `scripts/city_life.gd`, `scripts/city_ambient.gd`, `scripts/view.gd`, `scripts/toy_mesh.gd`, `models/*`
- Xây: công trình nảy lên, bụi, rung nhẹ trên iPhone; bán: thu nhỏ thành bụi; nâng cấp: lấp lánh; nhà có thu nhập bay "+$"; cư dân đầu tiên có pháo giấy.
- Camera trượt có quán tính, co giãn ở mép, chạm hai lần để phóng to (chỉ khi đang xem).
- Xe máy có người lái đội nón lá/mũ bảo hiểm, ô tô, taxi, xe buýt chạy làn phải; người đi trên vỉa hè; chim én, bóng mây.
- Thành phố mẫu thêm trạm điện và trạm nước để có cư dân và xe.
- Mọi hiệu ứng tôn trọng "Giảm chuyển động".

## Kiểm tra

- `python3 scripts/build.py check`: Python, import, **739 kiểm tra game đạt, 0 lỗi** (699 cũ + kiểm tra cảnh và đời sống mới), boot đạt; export iOS và audit PCK đạt.
- Benchmark (Compatibility, M4) không chậm hơn bản trước; số đo trên Mobile chỉ là số đo máy Mac, chưa phải iPhone.
- **Chưa thử trên iPhone thật.** iOS Simulator trên Mac Apple Silicon không chạy được Godot 4.6: thư viện simulator chính thức chỉ có x86_64; khi tự dựng bản arm64, renderer Mobile báo GPU simulator thiếu image cube arrays, còn Compatibility (GLES3) bị crash trong engine. Cần kiểm tra trên iPhone thật: hiệu năng, safe area, rung.

## Còn mở

- Ngày/đêm và đèn cửa sổ chưa làm.
- Mô hình nhà trong thành phố vẫn là bộ Kenney; bản sắc Việt mới có ở cảnh làng bên ngoài.
- Bong bóng báo lỗi vẽ đè lên mọi thứ; nhóm gom theo kiểu tham lam.
