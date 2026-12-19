# Kinh tế Chiến dịch sau hai giờ mô phỏng

Godot 4.6 stable, game 0.4.10, ngày 19/12/2026. Câu hỏi chính là vốn có cạn khi mất dịch vụ hay tích lũy quá nhanh nếu ngừng đầu tư. Sáu kịch bản tự động qua 76 kiểm tra, bao gồm các kiểm tra đầu tư gốc. Chưa có người chơi tham gia. Thời gian dưới đây là thời gian mô phỏng từ điểm phân nhánh.

## Kết quả

| Tuyến và hành động ở phút 15 | Tiền phút 15 trước hành động | Tiền phút 60 | Tiền phút 120 | Dân thấp nhất từ phút 15 | Dân cuối | Lãi cuối mỗi 10 giây |
|---|---:|---:|---:|---:|---:|---:|
| Nâng cấp, giữ nguyên | $16.571 | $37.631 | $65.711 | 200 | 200 | +$78 |
| Mở đất, giữ nguyên | $14.144 | $32.504 | $56.984 | 200 | 200 | +$68 |
| Nâng cấp, sửa sau 60 giây | $16.571 | $36.561 | $64.641 | 18 | 200 | +$78 |
| Mở đất, sửa sau 60 giây | $14.144 | $31.604 | $56.084 | 18 | 200 | +$68 |
| Nâng cấp, mất nước kéo dài | $16.571 | $10.391 | $1.751 | 0 | 0 | −$24 |
| Mở đất, mất nước kéo dài | $14.144 | $6.884 | $0 | 0 | 0 | −$28 |

**Khi đủ dịch vụ**, tuyến nâng cấp hơn $8.727 ở phút 120. Chênh lệch đến từ cả vốn đầu tư thấp hơn và lợi nhuận cao hơn. Tuyến mở đất có dư diện tích, có thể phát triển tiếp. Trong thử nghiệm này hai tuyến dừng xây sau khi đạt 12 mục tiêu nên chưa đo giá trị của diện tích dư. Tiền cuối đạt 5,7 đến 6,6 lần vốn ban đầu $10.000. Chạy lại sau khi thêm ba huy chương vẫn đạt 76/76 với cùng kết quả. Hai tuyến chưa đầu tư để vượt giới hạn 200 dân nên chưa đạt huy chương đầu tiên cần 400 dân. Cần đánh giá riêng chi phí theo đuổi ba huy chương trước khi tăng phí duy trì đại trà.

**Khi mất nước**, cả hai bán trạm ở (1, 1) được $300. Sau 20 giây bảo lưu, cư dân bắt đầu rời đi. Mua lại đúng vị trí với giá $600 sau 60 giây giúp tuyến nâng cấp phục hồi đủ 200 người sau thêm 46 giây, tuyến mở đất mất 14 giây do có nhiều nhà kết nối hơn. Thiệt hại so với giữ nguyên là $1.070 và $900, gồm $300 chênh lệch mua bán và phần lợi nhuận bị mất. Nếu không sửa, tuyến mở đất cạn vốn ở giây 6.060 (phút 101). Game chặn số dư âm, $3.196 chi phí vận hành không thể trừ thêm. Có thể còn đường phục hồi bằng bán tài sản, chưa chứng minh mắc kẹt vĩnh viễn. Nên cảnh báo mất nước trực tiếp trên nhà, kèm thời gian còn lại và hướng sửa.

## Điểm xuất phát và phương pháp

[Hai tuyến đầu tư](INVESTMENT_QA.md) dùng chung Chiến dịch mới với $10.000. Xây bằng lệnh xem trước và xác nhận, chi $2.700. Sau 40 giây có 64 cư dân, 8 mục tiêu, tổng thưởng $1.650, vận hành ròng +$72 và số dư $9.022. Từ đây tính hai giờ cho mỗi tuyến. Đặt công trình tức thời, chờ dân và chu kỳ thu bằng luật thật. Nâng cấp đợi đủ mốc 100 cư dân để lên nhà C. Mở đất mua khu mới khi đã qua mốc 50 dân. Hai tuyến xây đài phun nước ở giây 60 sau phân nhánh và đều hoàn thành 12 mục tiêu. Từ checkpoint đến phút 15 mỗi tuyến nhận $2.400 thưởng một lần, hoàn $40 do bán vườn. Nâng cấp chi $1.830, mở đất chi $3.435 gồm $1.200 tiền đất.

Ở phút 15, nâng cấp có 4/4 nhà hưởng công viên, 200 chỗ ở, hài lòng 95%. Mở đất có 12/13 nhà hưởng công viên, 208 chỗ, hài lòng 89%. Mỗi tuyến có 200 điện và 200 nước, vừa đủ cho dân hiện có. Cửa hàng đạt $15/$15 năng lực mỗi kỳ ở cả hai tuyến. Giữ nguyên thêm 630 kỳ, tuyến nâng cấp thu $69.300, chi $20.160. Tuyến mở đất thu $65.520, chi $22.680.

Runner dùng lại `InvestmentChecks` cho 900 giây đầu, rồi sao chép save đã kiếm được sang 3 ô riêng cho từng tuyến và đối chiếu trạng thái ban đầu. Từ giây 901 đến 7.200 gọi trực tiếp `CityEconomy.step` và kiểm tra tiến trình mỗi giây, bỏ qua cập nhật giao diện và diễn hoạt. Giao dịch bán và mua lại vẫn qua xác nhận thật. So sánh sổ thu chi và mở lại scene mới sau hai giờ để kiểm tra không phát thưởng lặp. Đây là thử nghiệm logic với hai bố cục và một loại sự cố, chưa đánh giá độ khó hay mức độ hứng thú của người chơi.

## Chạy lại

Chạy từ thư mục gốc sau khi import Godot 4.6. Chạy riêng với bộ kiểm tra chính vì cả hai đều ghi báo cáo đầu tư.

```sh
build/toolchain/Godot.app/Contents/MacOS/Godot --headless --path . --log-file build/reports/long-economy.log --quit-after 2000 res://tests/long_economy.tscn
```

Kiểm tra mã thoát 0, dòng `LONG ECONOMY: 76 passed, 0 failed` và không có lỗi script. Kết quả tại `build/evidence/long-economy/results.json`, 900 giây đầu tại `build/evidence/investment-qa/comparison.json`. Mốc −1 trong JSON nghĩa là sự kiện chưa xảy ra trong kỳ đo.
