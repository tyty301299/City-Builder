# Hai tuyến đầu tư hợp lệ — mốc C/D/F, 0.4.8

Đã kiểm tra hai cách đạt 200 cư dân và hoàn thành chiến dịch từ cùng một bản lưu kiếm được bằng luật thật. **638 passed, 0 failed**, thêm 34 kiểm tra trong `tests/investment_checks.gd`. Game giữ **0.4.8/build 12**; lần này bổ sung kiểm chứng và fixture, không đổi giá, luật kinh tế hoặc bản APK/iOS đã xuất.

## Điểm xuất phát chung

Tạo Chiến dịch mới với $10.000 và đất 16 × 16. Dùng thao tác xem trước/xác nhận thật để nối đường ngang thành 5 ô, xây 4 nhà A, điện/nước, vườn cây và cửa hàng. Chi $2.700; mô phỏng 40 giây để đạt 64 cư dân, hoàn thành chương 1 và nhận các thưởng đủ điều kiện. Checkpoint có **$9.022**, 64 cư dân và chưa mua đất/nâng nhà.

Bản lưu này được sao chép bằng SaveStore vào hai thư mục test riêng; trước phân nhánh đối chiếu đủ tiền, công trình, đất, lời nhắn và tiến trình. Không gán dân số, tiền hoặc cờ hoàn thành để vượt điều kiện.

## Kết quả sau mỗi nhánh 900 giây mô phỏng

| Chỉ số | Nâng cấp gọn | Mở khu và xây thêm |
|---|---:|---:|
| Đất | Giữ 16 × 16 | Mua 24 × 24 giá $1.200 |
| Nhà | 4 nhà A → B → C, giữ vị trí | 13 nhà A, có nhà trong vòng đất mới |
| Sức chứa / dân đang ở | 200 / 200 | 208 / 200 |
| Chi thêm từ checkpoint | $1.830 | $3.435 |
| Hoàn tiền khi thay vườn bằng đài phun nước | $40 | $40 |
| Tổng ô có công trình/đường | 13 | 34 |
| Hài lòng cuối | 95% | 89% |
| Lãi mỗi kỳ 10 giây cuối | $78 | $68 |
| Tiền cuối | $16.571 | $14.144 |
| Mục tiêu / lời nhắn | 12 / 5 | 12 / 5 |
| Dự án góc sinh hoạt gần ≥ 3 nhà | Đạt | Đạt |

Tuyến nâng cấp phải đón đủ 100 cư dân trước khi đổi B → C. Tuyến mở rộng mua đất ở mốc 50 cư dân rồi kéo đường và xây tới phần đất đã mua. Cả hai thay vườn gốc bằng đài phun nước qua giao dịch bán/xây thật, nhận đúng khoản hoàn lại và phần thưởng chiến dịch.

Sau hoàn thành, kiểm tra từng tick tới giây 900: dân số ≥ 200, hài lòng ≥ 80% và thu ≥ chi. Lưu rồi hủy scene/tạo scene mới khôi phục đúng nhà, tiền, đất và tiến trình; gọi xét mục tiêu lại không nhân đôi thưởng hoặc phát lại lời nhắn đã đọc.

## Bằng chứng và tái tạo

```sh
python3 scripts/build.py check
build/toolchain/Godot.app/Contents/MacOS/Godot \
  --path . --rendering-method gl_compatibility \
  --log-file build/reports/investment-review-engine.log \
  res://scenes/investment_review.tscn
```

`build/evidence/investment-qa/comparison.json` chứa checkpoint và số liệu hai nhánh. `compact-city.json`/`expanded-city.json` là bản lưu thật có thể nạp lại. Fixture native đọc các bản đó, tắt tick riêng và chụp `compact.png`/`expanded.png` với **cùng khung camera**, không ghi vào dữ liệu chơi của người dùng. Log hoàn tất có `INVESTMENT NATIVE CHECKS`.

## Giới hạn và việc tiếp theo

Đây là hai lời giải do người phát triển dựng có chủ đích, không phải kết quả chơi thử của người mới. Mỗi nhánh có 900 giây **mô phỏng**; thao tác xây dựng diễn ra tức thời trong harness. Con số 40/60 giây trong evidence không phải thời gian người chơi hoàn thành hướng dẫn hoặc chơi hết chiến dịch.

Tuyến nâng cấp đang rẻ hơn và có lãi cao hơn trong hai bố cục đã thử. Tuyến mở rộng có nhiều nhà và không gian hơn; bố cục này còn thiếu công suất cho 8 chỗ ở và chưa phủ công viên cho mọi nhà. Kết quả chưa chứng minh hai lựa chọn cân bằng hoặc hấp dẫn ngang nhau. Không chỉnh giá từ chỉ hai kịch bản này.

Phần kỹ thuật xác nhận chiến dịch chấp nhận hai bố cục/thứ tự đầu tư khác nhau. Nghiệm thu C/D vẫn cần quan sát người mới tự tìm cách xây, hiểu hệ quả và có lý do chọn phương án; mốc F còn cảm ứng, FPS/RAM/nhiệt và iOS ký trên thiết bị thật.
