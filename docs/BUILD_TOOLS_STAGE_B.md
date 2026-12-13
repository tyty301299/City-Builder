# Bước 2 — Kéo đường và di chuyển, bản 0.4.2 / build 6

Tiếp sau [giao diện/camera 0.4.1](UI_STAGE_A.md), theo [roadmap mobile](MOBILE_GAME_COMPARISON_AND_ROADMAP.md).

## Kéo đường

1. Vào **Xây dựng → Đường sá → Kéo đường**. Các mẫu đặt từng ô vẫn có trong danh mục.
2. Kéo một ngón hoặc chuột trái từ ô đầu đến ô cuối. Tuyến gồm hai đoạn vuông góc; **Đổi góc** đổi thứ tự rẽ. Đây chưa phải công cụ vẽ tự do nhiều khúc.
3. Xem số ô mới, tổng tiền và bản xem trước xanh/đỏ. **Xây** xác nhận cả tuyến một lần; **Hủy** bỏ bản xem trước.

Đơn giá lấy từ tài nguyên đường thẳng, hiện $25/ô mới. Ô đã có đường không tính lại tiền. Đường thường trong tuyến và các ô kề tự đổi model/hướng thành đường thẳng, góc, ngã ba hoặc ngã tư theo bốn ô kề. Đường có đèn đã có sẵn giữ model và giá trị bán lại; công cụ này chưa tự tạo biến thể có đèn tại góc/ngã ba.

Chỉ một ô bị công trình chặn, một đầu tuyến ngoài đất hoặc không đủ tiền cho cả tuyến cũng làm toàn giao dịch bị từ chối. Thả tay không trừ tiền. Hai ngón điều chỉnh camera/thu phóng và hủy nét đang kéo; sau đó có thể vẽ lại tuyến ở góc nhìn mới. Trong các công cụ khác, một ngón vẫn kéo camera như trước.

## Di chuyển

Chạm công trình ở chế độ khám phá → **Di chuyển** → chạm ô trống → tùy chọn **Xoay** → **Chuyển · $0**. Di chuyển miễn phí trong prototype này. Model xem trước xanh/đỏ, công trình gốc vẫn ở chỗ cũ và vẫn thuộc mô phỏng cho tới xác nhận. Thông tin dự báo cho biết vị trí mới chưa nối đường hoặc việc chuyển sẽ làm thiếu dịch vụ cho cư dân đang ở.

Ô đích bị chiếm, ngoài đất, trùng nguồn hoặc nguồn đã thay đổi sẽ không được xác nhận. Chỉ sau khi kiểm tra lại mới đặt đích và gỡ nguồn, không có khoảng chờ hoặc thao tác lưu xen giữa. Hủy, vào menu hoặc chuyển nền giữ lại nguồn. Đường vào ở ô trung tâm được bảo vệ cả khi nó đã trở thành ngã ba/ngã tư.

## Dữ liệu và phạm vi

- Planner trong `city_build_tools.gd` chỉ tạo đề xuất. GridMap/tiền chỉ thay đổi khi xác nhận; autosave trong lúc xem trước lưu bản đã chốt, không lưu model xem trước.
- Giữ schema save 2, ID tài nguyên, giá công trình, phần thưởng chiến dịch và luật kinh tế. Ba ô đường của thành phố mới được xoay cho khớp trục nối ban đầu; save cũ giữ nguyên bố cục/hướng đã lưu.
- Đường vẫn nối theo ô kề bốn hướng trong luật kinh tế. Chưa có xe giao thông, mạng hướng riêng, cất kho, undo nhiều bước hoặc di chuyển nhiều công trình cùng lúc.

## Kiểm chứng

Bộ kiểm tra bao gồm giao dịch nguyên tuyến, tuyến qua đường cũ, giá tuyến bị chặn, thiếu tiền, ngoài đất, đủ 16 cấu hình ô kề và hướng mesh, di chuyển/xoay/hủy, nguồn thay đổi, bảo vệ đường vào, lưu/mở, chuyển nền/menu và quyền sở hữu gesture. Thanh xác nhận được kiểm ở ba kích thước landscape.

Kết quả cuối: **282 passed, 0 failed**. Có thêm kiểm tra bảng thông tin/nút Di chuyển không bị ẩn/hiện lại khi kinh tế cập nhật; lỗi này được phát hiện qua thao tác Android, không qua giả lập tín hiệu `pressed`.

Trên Android Emulator API 35 đã mở công cụ bằng UI, kéo tuyến 3 ô mới với giá $75, xác nhận xây và đọc lại JSON thấy đủ ô/hướng đường. Đã chọn nhà, thử ô đích bị chiếm (model đỏ/nút khóa), chọn ô trống (model xanh), xác nhận chuyển từ (1,0) sang (3,0). JSON sau autosave giữ đúng 7 ô, một căn nhà, vị trí nguồn trống và hướng nhà không đổi. Hai file save gốc được sao lưu trước khi dùng fixture; kết quả khôi phục ghi ở báo cáo triển khai. Thao tác đa điểm hiện mới kiểm tra bằng logic gesture, chưa thao tác hai ngón thật trên điện thoại.

Ảnh render thật dùng fixture và save riêng:

```sh
build/toolchain/Godot.app/Contents/MacOS/Godot \
  --path . --rendering-method gl_compatibility \
  res://scenes/ui_review.tscn -- \
  --capture-dir=/duong/dan/City-Builder/build/evidence/build-tools \
  --tools-review --capture-only
```

Có ảnh danh mục, tuyến hợp lệ/thiếu tiền/bị chặn, kiểm tra công trình, di chuyển hợp lệ/bị chặn và sau chuyển. Đây là render của game trên macOS; kết quả build và thao tác simulator được ghi riêng tại [trạng thái triển khai](IMPLEMENTATION_STATUS.md). Chưa dùng các kiểm tra kỹ thuật để kết luận người mới đã chơi thuận tay hoặc đạt FPS trên điện thoại thật.
