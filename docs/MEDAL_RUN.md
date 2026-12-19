# Chiến dịch mới đến 800 dân

Ngày 19/12/2026, Godot 4.6 stable, phiên bản 0.4.10. Kiểm tra tính khả thi của ba huy chương sau chiến dịch và khả năng khôi phục tiền thưởng từ bản tự lưu.

```sh
build/toolchain/Godot.app/Contents/MacOS/Godot --headless --path . --quit-after 1800 res://tests/medal_run.tscn
```

Cần thấy dòng `MEDAL RUN` có `errors` rỗng, không có lỗi script và mã thoát 0. [Kịch bản](../tests/medal_run.gd) ghi kết quả tại `build/medal-run.json` và dùng ô Chiến dịch riêng trong `build/test-data/medals-*`.

## Lộ trình

Bắt đầu với $10.000 và ba đoạn đường mặc định. Dùng thao tác xem trước và xác nhận qua Builder, mở hội thoại rồi tiếp tục, tăng từng giây bằng mô phỏng kinh tế của game. Nâng bốn nhà A thành B rồi C sau khi đạt mốc dân số. Đặt đài phun nước từ đầu cạnh đường, bổ sung điện, nước và cửa hàng. Sau 12 mục tiêu, kéo thêm đường trên khu đất ban đầu. Bổ sung ba cặp trạm điện nước, cây xanh và nhà. Chờ đủ giá công trình cộng $500 dự phòng trước mỗi lần mua mới sau khi kéo đường. Thành phố cuối có 8 nhà C, 12 nhà B, 1 nhà A và 800 công suất mỗi dịch vụ.

| Mốc | Giây mô phỏng | Dân / công suất | Nhà có cây xanh | Tổng chi | Tiền còn | Thu ròng mỗi 10 giây |
|---|---:|---:|---:|---:|---:|---:|
| 12 mục tiêu | 100 | 200 / 200 | 4 | $4.450 | $10.037 | $54 |
| Đô thị 400 dân | 120 | 420 / 424 | 11 | $11.970 | $3.071 | $40 |
| Phố xanh | 320 | 784 / 784 | 20 | $16.120 | $1.185 | $104 |
| Thành phố thịnh vượng | 330 | 800 / 800 | 21 | $16.380 | $1.531 | $106 |
| Mở lại và qua một kỳ | 340 | 800 / 800 | 21 | $16.380 | $1.637 | $106 |

Mức hài lòng là 95% tại cả năm mốc. Thuế dân cư tính 0,50 cho mỗi người trong 100 người đầu, 0,25 cho phần còn lại rồi nhân hệ số hài lòng. Không bán hoặc nhận hoàn tiền. Mỗi huy chương thưởng $500 một lần.

Đã đọc được ba huy chương và đúng số tiền trong bản tự lưu ngay sau khi thắng, trước khi đóng scene. Mở scene mới khôi phục toàn bộ trạng thái đã mã hóa, không phát lại truyện. Kỳ kế tiếp chỉ cộng $106 vận hành. Bài thử xây tức thời, dùng một bố cục định trước và không tính thời gian đọc hoặc thao tác. Cần chơi thử với người mới để biết có dễ tìm ra phương án này hay không.
