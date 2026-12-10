# Bản trải nghiệm thành phố — 0.4.0

Triển khai tiếp từ [kịch bản ba chương](CAMPAIGN_IMPLEMENTATION.md), ngày 10/12/2026. Phần này thay đổi trực tiếp game và asset, không thêm chương hoặc đổi phần thưởng.

## Từ mục tiêu đến hành động

Chạm thẻ mục tiêu để xem sẵn công trình và vị trí phù hợp. Camera chuyển tới ô gợi ý. Người chơi có thể xoay, chọn ô khác hoặc hủy; chỉ bấm Xây mới trừ tiền và đặt công trình. Gợi ý dùng đúng quy tắc đường, phạm vi công viên, mở khóa và ô trống. Khi phần đất cạnh đường gần kín, gợi ý nối thêm đường để giữ lối mở rộng. Đường vẫn đặt từng ô.

Mục tiêu đợi cư dân hoặc 3 kỳ ổn định sẽ giải thích thời gian chờ, không bắt xây thêm công trình không cần thiết. Nếu đường bị công trình bao kín, hướng dẫn bán một ô ở đầu đường để mở lối. Đây là trợ giúp theo luật, không ép người chơi sao chép một bố cục cố định.

## Nhìn bản đồ để hiểu trạng thái

- **Trạm điện:** nhà điều hành, tấm pin và bộ biến áp.
- **Trạm nước:** bồn nước trên giá đỡ, ống và bơm.
- **Cửa hàng:** mặt kính, mái hiên sọc và bảng hiệu; giữ ID tài nguyên cũ để tương thích save.
- GridMap ghép đầy đủ các bộ phận và transform của model; catalog, bản xem trước và công trình đã xây cùng dùng một asset.
- Nhà/công trình thiếu đường có nhãn Đường; nhà thiếu điện/nước/công suất có nhãn tương ứng. Cửa hàng chưa có cư dân có nhãn Chờ dân. Nhãn được bỏ/cập nhật khi điều kiện thay đổi, giới hạn 16 nhãn 3D trên màn hình.

Asset được tạo bằng mesh cơ bản trong project, không lấy thêm asset có giấy phép bên ngoài. Phong cách và mức dễ nhận biết vẫn cần kiểm chứng bằng ảnh render và người chơi.

## Thành phố có hoạt động

Cư dân minh họa xuất hiện theo dân số được phục vụ, tối đa 12 nhân vật. Họ đi dọc các cạnh đường thuộc mạng đã nối, đổi hướng và có chuyển động chân. Xóa/cắt đường sẽ tính lại đường đi; thêm nhà hoặc công viên giữ người đang đi nếu mạng đường không đổi. Không đi chéo qua ô nhà hoặc nhảy sang đoạn đường rời.

Đây là lớp hình ảnh; không phải tác nhân mô phỏng từng người, dân số chính xác ở từng căn nhà hoặc hệ thống giao thông. Không thêm chi phí, thu nhập, phần thưởng hoặc dữ liệu save cho các nhân vật này.

Menu, lời nhắn và nền app tạm dừng cả mô phỏng lẫn người đi bộ/hiệu ứng. Với Giảm chuyển động, cư dân hiện ở tư thế tĩnh; gợi ý chuyển camera trực tiếp và không tạo vòng sáng chuyển động. Các cảnh báo và số liệu vẫn đầy đủ.

## Kiểm tra và giới hạn

Bộ kiểm tra có đường phát triển theo gợi ý từ thành phố mới đến hết 12 mục tiêu, không âm tiền hoặc bế tắc. Có kiểm tra gợi ý không tự xây/trừ tiền; model giữ đủ bộ phận và nằm trong ô; đường đi chỉ dùng cạnh đường đã nối; cảnh báo đúng; pause và giảm chuyển động; lớp hình ảnh không sửa dữ liệu kinh tế.

Build Mac: `build/macos/CityBuilderLivingPreview.app`. Bản StoryPreview cũ được giữ để đối chiếu. Project iOS: `build/ios/CityBuilder.xcodeproj`.

Chưa có kết quả nghiệm thu hình render, cảm ứng hoặc FPS/RAM trên iPhone cho bản này. Mở đất, kéo đường hàng loạt, nâng cấp, xe và mô phỏng từng cư dân vẫn là các phần việc riêng.
