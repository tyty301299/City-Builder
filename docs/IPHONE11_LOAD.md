# iPhone 11 · thử tải ngày 19/12/2026

Bản đo Debug 0.4.10 build 14 trên iPhone 11, iOS 27.2.1, Godot 4.6. Chạy Sandbox ở thư mục riêng `Documents/qa-load-city`. Bản đồ 32 × 32 kín 1.024 ô, 390 nhà và 280 ô đường kết nối, 200 cư dân mô phỏng, 12 người đi bộ và 6 xe hiển thị. Camera liên tục di chuyển và zoom từ 26 đến 117,64. Đây là tải tự động, không đánh giá trải nghiệm người chơi mới.

## Đo lại sau khi bổ sung xe, cư dân và tự lưu nền

[Bảng theo phút](iphone11-async.csv) của lượt PID 1309, 1.200,013 giây liên tục. Dùng cùng bản đồ, chu kỳ di chuyển và zoom, số dân, xe và người đi bộ ở trên. Đo tín hiệu `frame_post_draw` trong bản Debug trên iPhone thật. Đây là so sánh hai bản game, có nhiều thay đổi đồng thời.

| Chỉ số | Trước | Sau |
|---|---:|---:|
| Lần vẽ mỗi giây | 59,58 | 60,00 |
| Khoảng vẽ vượt 33,33 ms | 109 / 71.500 | 1 / 72.000 |
| Khoảng vẽ vượt 80 ms | 79 | 0 |
| p99 (ms) | 19,98 | 19,35 |
| Dài nhất (ms) | 1.116,31 | 34,37 |
| Đỉnh bộ nhớ lấy mẫu (MiB) | 301,52 | 299,53 |
| Mẫu nhiệt nominal | 600/600 | 600/600 |

Trung vị bộ nhớ tăng từ 272,50 MiB ở phút đầu lên 298,16 MiB ở phút cuối. Không đủ kết luận về rò rỉ. Trong giây 735–745, 600 khoảng vẽ dài nhất 21,03 ms. Chưa tái hiện khoảng ngừng 1,12 giây, chưa xác định nguyên nhân cũ. Không có khoảng nào kích hoạt ghi chi tiết trên 50 ms. Bản đo mới ghi thời gian trước và sau `frame_pre_draw` cùng trạng thái luồng ghi để phân tích nếu lỗi tái diễn.

79 lần lưu nền thành công trước bản ghi `done`, gồm lưu định kỳ và lượt ghi thêm mỗi phút. Chi phí giao việc trung vị 0,224 ms, cao nhất 0,407 ms. Thời gian đến lúc nhận kết quả cao nhất 99,115 ms. Ghi thủ công, khi đổi ô và đọc lại vẫn đợi luồng ghi trước đó hoàn tất. Lượt lưu đồng bộ cuối bài đo nằm ngoài thống kê tốc độ vẽ và đọc lại khớp. PID 1326 mở lại đúng 1.024 ô, 200 dân. Save Chiến dịch của chủ máy khớp từng byte. Dữ liệu cục bộ lượt đầu được giữ trong `build/evidence/iphone11-before-async`.

## Lượt liên tục 20 phút trước thay đổi

Xem [số đo từng phút](iphone11-load.csv). Lượt này thực hiện trước thay đổi xử lý quay lại ứng dụng bên dưới.

Tiến trình 1132, 1.200,012 giây, 71.500 khoảng giữa các lần Godot báo vẽ xong. Không bắt đầu lại giữa phiên. Dữ liệu tải ở mọi lô đều ghi mô phỏng và chuyển động đang bật, đủ số cư dân và xe. Ghi thành công 19 lần định kỳ và một lần cuối. Đọc lại lần cuối khớp trạng thái.

| Chỉ số | Phút đầu | Phút cuối | Cả phiên |
|---|---:|---:|---:|
| Lần vẽ mỗi giây | 59,76 | 59,67 | 59,58 |
| p95 khoảng vẽ (ms) | 18,74 | 18,69 | 18,71 |
| Trung vị bộ nhớ (MiB) | 273,35 | 301,31 | 296,85 |
| Đỉnh bộ nhớ lấy mẫu (MiB) | 274,03 | 301,41 | 301,52 |

iOS báo nominal ở cả 600 mẫu, khoảng lấy mẫu lớn nhất 2,02 giây. Không đo nhiệt độ theo °C. Bộ nhớ tăng khoảng 28 MiB từ trung vị phút đầu đến phút cuối. Chưa đủ cơ sở kết luận rò rỉ. Nhịp vẽ của engine không đo trực tiếp thời điểm màn hình hiển thị.

109 khoảng vẽ vượt 33,33 ms, p99 là 19,98 ms. Khoảng dài nhất 1.116,31 ms ở giây 739,3, giữa hai lần lưu ở giây 720,2 và 780,2. Chưa xác định nguyên nhân. Lượt đầu PID 1067 bị gián đoạn 162,49 giây ở giây 172,3, thiếu cả mẫu bộ nhớ, đã tách khỏi kết quả trên. Không suy ra nguyên nhân chỉ từ việc tiến trình còn tồn tại.

### Điểm cần xử lý trước

Trong 79 khoảng vẽ dài hơn 80 ms, 19 khoảng bắt đầu đúng lúc gọi lưu chủ động mỗi phút, 59 khoảng lặp lại cách nhau gần 20 giây, trùng chu kỳ tự lưu trong `scripts/builder.gd`. Khoảng còn lại là lần khựng 1,12 giây. `SaveStore.write` mã hóa, đọc lại và kiểm tra nhiều file đồng bộ. Cần đo riêng thời gian từng bước và so sánh cùng cảnh có và không có lần lưu bổ sung của công cụ trước khi quy nguyên nhân. Không bỏ kiểm tra dữ liệu hay backup để tăng tốc. Bộ nhớ ổn định quanh 301 MiB trong 6 phút cuối, nên kiểm tra thêm nhiều lần đóng và tải thành phố lớn.

## Tái hiện

Dựng [bản đo iPhone](MOBILE_ARTIFACTS.md) và chạy với biến môi trường `CITY_QA_SESSION=load`. Mỗi lần chạy sẽ tạo lại ô Sandbox dành riêng cho thử tải. Đợi sự kiện `done`, sao chép `Documents/qa-load.jsonl` và `Documents/qa-load-memory.csv`. Lệnh tổng hợp trên máy phát triển dùng các đường dẫn cục bộ sau.

```sh
python3 scripts/load_metrics.py build/evidence/iphone11-qa-load.jsonl build/evidence/iphone11-qa-load-memory.csv
```

Bộ phân tích yêu cầu đủ 1.200 giây và bản ghi kết thúc. Tiêu chí kiểm tra tính liên tục của bài đo loại khoảng ngừng vẽ từ 5 giây hoặc mất mẫu từ 6 giây. Kiểm tra riêng số xe, người, lưu, khoảng khựng và mức nhiệt. Nếu ứng dụng mất focus giữa phiên thì tính lại từ lần trở về cuối cùng.

## Gián đoạn trên iOS

Chạy `CITY_QA_SESSION=interrupt` để mở lại Sandbox và tạo đường xem trước chưa xác nhận. Đối chiếu `qa-native.csv` với `qa-interrupt.jsonl`. Sau mỗi lần kiểm tra trạng thái foreground, công cụ tạo lại preview để chuẩn bị lượt tiếp. Chạy `CITY_QA_SESSION=reload` để đọc lại từ tiến trình mới, sau đó mở không truyền biến để dùng slot chính.

Trước khi sửa, PID 1221 ghi nhận sự kiện nền và trở lại từ UIKit. Godot không ghi nhận thông báo mất focus, preview còn sau cả chuyển sang Máy tính và khóa máy. Helper xuất iOS trong `scripts/build.py` bổ sung observer UIKit để game nhận biết lần quay lại ngay cả khi vòng vẽ đã ngừng. Game dọn thao tác dở và lưu trạng thái đã cam kết khi quay lại. Chỉnh sửa đã xác nhận trên iOS cũng được lên lịch lưu cuối khung hình. Chưa kiểm tra trường hợp hệ điều hành chấm dứt game ngay giữa một thao tác.

Sau khi sửa, PID 1248 ghi nhận một lần chuyển ứng dụng (6,70 giây ở nền) và hai lần khóa máy (33,44 và 18,90 giây ở nền). Cả ba lần đều có đường xem trước trước khi vào nền. Khi quay lại, game hủy đường, bật điều khiển, mô phỏng và chuyển động. Các ô trên bản đồ và trong tệp lưu vẫn khớp với lúc mở. Phép so sánh này chỉ kiểm tra các ô. Lần vào nền cuối chưa có sự kiện trở lại trong dữ liệu đã sao chép.

Để đối chiếu tự động, chạy lệnh sau với hai tệp cùng phiên.

```sh
python3 scripts/interrupt_metrics.py build/evidence/iphone11-qa-interrupt.jsonl build/evidence/iphone11-qa-native.csv
```

Công cụ yêu cầu cả lượt chuyển ứng dụng và lượt có cặp sự kiện khóa/mở dữ liệu được bảo vệ của UIKit. Mỗi lượt hoàn tất cần đúng một báo cáo khôi phục trước lần vào nền tiếp theo. Trường `pending` ghi riêng lần vào nền cuối nếu chưa quay lại. Bài đo tải hiện tính lại 20 phút từ khung đầu sau khi UIKit báo quay lại, kể cả khi Godot bỏ sót thông báo tạm dừng.

Sau sửa, PID 1248 đã qua một lượt chuyển sang Máy tính và hai lượt khóa/mở khóa. UIKit ghi nhận dữ liệu được bảo vệ mất khả dụng rồi khả dụng lại sau khoảng 34 và 19 giây. Cả ba bản ghi foreground đều xác nhận hủy preview, trạng thái nhận input và mô phỏng bật, ô bản đồ trong bộ nhớ và file lưu khớp ảnh chụp ban đầu. PID 1286 khởi động lại, đọc đúng 1.024 ô, 200 cư dân, chu kỳ 4, 6 xe và 12 người đi bộ. Đã mở lại chế độ thường. Save Chiến dịch khớp từng byte khi đối chiếu trong lượt thử. Bộ kiểm tra đạt 702 ca Godot và 28 ca Python.

## Buộc dừng và dự phòng

Bản kế tiếp dùng `CITY_QA_SESSION=force` trên iPhone 11. Trong `Documents/qa-force`, từ ba ô đường, công cụ xác nhận thêm hai ô lần lượt, đợi game tự lưu và để hai ô khác ở dạng xem trước. PID 1306 báo 5 ô đã xây và còn preview. Gửi SIGKILL bằng devicectl và kiểm tra tiến trình biến mất trước khi chạy `CITY_QA_SESSION=recover`. PID 1307 mở lại đúng toàn bộ trạng thái 5 ô, không còn preview. Thử file JSON bị cắt trên đường dẫn phụ với bản sao .bak trả về đúng trạng thái trước thao tác cuối (4 ô). Lưu và nạp lại bản phục hồi thành công. Mở lại bản gốc của phép thử vẫn đúng 5 ô. Đã so sánh save chiến dịch chính khớp từng byte và mở lại ứng dụng không truyền biến. Bằng chứng cục bộ trong `build/evidence/iphone11-qa-force.json` và `build/evidence/iphone11-qa-recover.json`.

Phép thử dừng tiến trình sau khi đã ghi xong. Lỗi dữ liệu được tạo riêng trên bản sao. Chưa đo trường hợp SIGKILL đúng lúc ghi file hoặc khi cả bản chính và dự phòng cùng mất.
