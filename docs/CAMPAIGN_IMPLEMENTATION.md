# Bản chơi theo kịch bản — triển khai 10/12/2026

Tên làm việc: **Từ con đường nhỏ**. Hướng dùng cho bản này: quản lý nhẹ, tự do bố trí, nhu cầu cư dân dẫn dắt. iOS là đích chính; giá, tốc độ và độ khó vẫn cần chơi thử trên thiết bị.

## Luật đã triển khai

- Bắt đầu với 10.000 tiền và 3 ô đường. Có 5 ô **nối tới đường vào**, không tính các đoạn rời.
- Nhà, cửa hàng, điện và nước phải cạnh mạng đường vào mới hoạt động. Model đường vẫn xét kề bốn hướng, chưa xét hướng nối của từng hình đường.
- Nhà tăng dân mỗi giây, tối đa theo sức chứa và công suất điện/nước. Thu/chi được thanh toán mỗi 10 giây đang chơi; menu, lời nhắn và nền app tạm dừng mô phỏng.
- Công viên phục vụ nhà đã nối đường trong khoảng cách Manhattan 3 ô. Xem trước hiển thị đúng 25 ô trong phạm vi, cắt theo biên bản đồ; ô có nhà được tô rõ hơn. Công viên không cần cạnh đường.
- Thu nhà ở = phần nguyên của `dân × 0,5 × hài lòng / 100`. Doanh thu thương mại là số nhỏ hơn giữa năng lực các cửa hàng đã nối và phần nguyên của `min(dân, năng lực phục vụ) × 0,35`. Xây thêm cửa hàng có thể tăng chi mà không tăng khách.
- Mất đường/dịch vụ không đuổi dân ngay. Có 20 giây mô phỏng để khôi phục, sau đó mỗi giây dân giảm 5% làm tròn lên, ít nhất 1 người, cho đến năng lực mới. Khôi phục đủ sẽ hủy đếm ngược. Mở khóa theo dân số cao nhất được giữ lại.
- “Ổn định” nghĩa là đạt đủ điều kiện của mục tiêu trong **3 kỳ thanh toán liên tiếp**. Chỉ tiêu tốt tức thời không đủ; thay đổi công trình làm mất điều kiện sẽ xóa chuỗi. Kỳ ổn định chỉ bắt đầu tính khi đến mục tiêu tương ứng.
- Giữ công cụ bán hoàn 50% để sửa bố cục và giảm chi. Trước khi bán, xem tác động đến năng lực phục vụ và thời gian khôi phục. Chưa có cơ chế vay/cứu trợ tự động.

## Mục tiêu, phần thưởng và nhịp chương

| ID ổn định | Điều kiện | Thưởng |
|---|---|---|
| `c1_road` | 5 ô đường đã nối | 100 |
| `c1_homes` | 2 nhà cạnh đường đã nối | 200 |
| `c1_services` | Điện và nước mỗi loại đủ 32 người | 150 |
| `c1_neighbors` | 20 dân, năng lực phục vụ đủ dân hiện tại | 150 |
| `c1_green` | Ít nhất 1 nhà được hưởng công viên | 150 |
| `c1_neighborhood` | Ít nhất 50 dân, có nhà hưởng công viên, đủ dịch vụ, thu ≥ chi qua 3 kỳ | 400 |
| `c2_commerce` | Cửa hàng đã nối, có doanh thu từ nhu cầu thật | 250 |
| `c2_green` | Ít nhất 2 nhà được hưởng công viên | 250 |
| `c2_neighborhood` | Ít nhất 100 dân, hài lòng ≥80%, đủ dịch vụ, thu ≥ chi qua 3 kỳ | 600 |
| `c3_capacity` | Sức chứa, điện và nước mỗi loại đạt 200 | 300 |
| `c3_stable` | Ít nhất 200 dân, hài lòng ≥80%, đủ dịch vụ, thu ≥ chi qua 3 kỳ | 1.000 |
| `c3_square` | Đài phun nước cạnh đường, trong 3 ô quanh ít nhất một nhà đã nối | 500 |

Người chơi được xây trước; mục tiêu đã thỏa sẽ được ghi nhận khi đến lượt. Một công trình hợp lệ có thể phục vụ nhiều mục tiêu, không ép phá rồi xây lại để nhận thưởng. Hai nhánh “thương mại/khu xanh” hiện là lựa chọn thứ tự đầu tư; chưa có hệ thống hội thoại phân nhánh hoặc nội dung độc quyền theo lựa chọn.

## Hành trình và trạng thái

```mermaid
flowchart TD
    A[Thành phố mới] --> B[Lời Mai: bối cảnh và thao tác]
    B --> C[Đường và nhà]
    C --> D[Điện và nước]
    D --> E[20 cư dân: lời chào của Chú Nam]
    E --> F[Công viên và 50 dân, cân đối 3 kỳ]
    F --> G[Ghi nhận khu phố đầu, dẫn vào cửa hàng]
    G --> H[Chương 2: mua sắm, không gian chung, 100 dân]
    H --> I[Chương 3: năng lực, ổn định, quảng trường]
    I --> J[Thành quả thị trấn, tiếp tục tự xây]
    B --> P[Lưu và tạm dừng]
    E --> P
    G --> P
    P --> R[Tiếp tục: lời nhắn chưa xác nhận còn nguyên]
```

Lời nhắn xuất hiện tại mở đầu, cư dân đầu tiên, kết chương 1, kết chương 2 và kết chương 3. Mỗi lần chỉ một thẻ. Lưu/tạm dừng không tự đánh dấu đã đọc. Chuyển nền và trở lại không vượt qua thẻ đang mở. Các lời dẫn ngắn theo mục tiêu nằm trên thẻ nhiệm vụ. Chạm thẻ để chọn sẵn công trình và một ô gợi ý, đưa camera tới vị trí đó. Người chơi vẫn tự chọn ô khác, xoay/hủy và xác nhận xây. Khi cần chờ cư dân hoặc kỳ thu, thẻ giải thích điều đang chờ; nếu hết chỗ cạnh đường, gợi ý nối dài đường trước.

HUD hiện tiến độ mục tiêu, lời dẫn cư dân, thu/chi và thời gian tới kỳ sau. Khi chọn công viên, có vùng tác dụng; công trình không cạnh đường vẫn được xây nhưng có giải thích chưa hoạt động. Có vòng sáng khi đặt và lúc đón cư dân đầu; đây là hiệu ứng, không làm thay đổi dữ liệu. Menu có lựa chọn giảm chuyển động, lưu riêng trong `preferences.cfg`.

## Lưu và chuyển bản cũ

Schema mới là **2**, giữ đường dẫn `city-v1.json` để tìm được save cũ. Lưu ID mục tiêu đã nhận thưởng, ID lời nhắn đã xác nhận, chuỗi kỳ ổn định và thời gian thiếu dịch vụ. Phần thưởng ghi vào dữ liệu trước khi trình bày thành quả; animation không điều khiển tiền hoặc tiến trình.

Save schema 1 được đọc và chuyển an toàn trong bộ nhớ, không trả thưởng lại. Ánh xạ `quest_step` 0–7 sang số mục tiêu được công nhận: `0, 1, 2, 4, 5, 6, 9, 12`. Tiến trình cũ được ưu tiên: một số mục tiêu mới được công nhận để không buộc người chơi quay lại đoạn đã vượt qua. Lời nhắn tương ứng được coi đã xem. Không tự đặt công trình mới vào thành phố cũ. Lần lưu sau ghi schema 2; bản chính hợp lệ trước đó được giữ làm backup.

Thành phố mẫu là chế độ khám phá, có thể xây tiếp, không phát thưởng hoặc lời nhắn chiến dịch.

## Kiểm chứng và phần còn lại

Logic, save, migration, layout và vòng xây thật chương 1 được kiểm qua scene headless `tests/verify_game.tscn`. Các kiểm tra mô phỏng còn đi hết 12 mục tiêu. Đây không phải playtest của người dùng và không chứng minh hiệu ứng/cảm ứng đã tốt trên iPhone.

Đã có model riêng cho điện, nước và cửa hàng; cư dân minh họa, dấu báo dịch vụ và gợi ý vị trí. Chi tiết ở [bản trải nghiệm thành phố](LIVING_CITY_IMPLEMENTATION.md). Cần tiếp tục: quan sát bản render và điều khiển trên thiết bị; cân bằng bằng người chơi mới; đánh giá UI ở safe area thật; đo hiệu năng; chốt signing và phân phối iOS. Mở đất, kéo đường hàng loạt, nâng cấp tại chỗ, mô phỏng từng cư dân/xe và cốt truyện phân nhánh chưa nằm trong bản này.

Nguồn kế hoạch: [nghiên cứu và master plan](GAME_RESEARCH_AND_MASTER_PLAN.md), [kịch bản](GAME_SCENARIO.md). Nội dung chỉnh được trong `content/campaign.tres`; luật ở `scripts/city_scenario.gd` và `scripts/city_economy.gd`.
