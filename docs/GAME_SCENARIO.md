# Kịch bản game — Từ con đường nhỏ

Trạng thái: **đã triển khai một bản chơi theo kịch bản**, sau yêu cầu bắt đầu thực hiện. Xem [luật, flow và phạm vi bản mới](CAMPAIGN_IMPLEMENTATION.md). Bản này chưa được nghiệm thu bằng chơi thử trên iPhone. Tên game, địa danh và nhân vật dưới đây là tên làm việc.

Cơ sở đối chiếu: [nghiên cứu 7 game và plan tổng hợp](GAME_RESEARCH_AND_MASTER_PLAN.md). Các bài học về quản lý nhẹ, niềm vui xây dựng và mục tiêu bố trí sẽ được dùng để tinh chỉnh kịch bản; những con số bên dưới vẫn là giả thuyết thiết kế.

Thứ tự phát triển: **kịch bản và luật chơi → hành trình người chơi → flow màn hình → UI/UX → animation và âm thanh → chơi thử, điều chỉnh**. Bản V2 hiện tại là prototype để thử cơ chế và thao tác, không phải chuẩn thiết kế cuối cùng.

## 1. Game kể chuyện gì?

Người chơi được giao một khu đất mới và khoản ngân sách khởi đầu để xây dựng một thị trấn. Những cư dân đầu tiên sẵn sàng chuyển đến, nhưng họ cần nhà ở, đường đi và dịch vụ thiết yếu. Khi thị trấn lớn lên, mong muốn của họ cũng thay đổi: có chỗ sinh hoạt, mua sắm và một môi trường sống dễ chịu.

Người chơi trở thành người quy hoạch thành phố: quyết định xây gì, ở đâu, đầu tư lúc nào và giữ lại bao nhiêu ngân sách. Thành phố dần có hình hài từ chính các quyết định đó.

**Lời hứa của game:** “Từ một con đường nhỏ, tạo nên nơi mà người dân muốn sống.”

Hướng cảm xúc đề xuất: thư giãn, có quản lý nhẹ và tăng độ khó dần. Người chơi có thời gian ngắm thành quả, nhưng vẫn có những lựa chọn về tiền, đất và dịch vụ. Đây là hướng dự thảo trong lúc chờ chọn phong cách chính.

## 2. Vai trò và nhân vật

| Vai trò | Mục đích trong trải nghiệm | Cách xuất hiện dự kiến |
|---|---|---|
| Người chơi — người quy hoạch | Sở hữu các quyết định và hình dáng thành phố | Điều khiển trực tiếp; đặt tên thành phố là tùy chọn về sau |
| Mai — trợ lý quy hoạch | Giải thích mục tiêu, nguyên nhân và cách khắc phục | Lời nhắn ngắn ở đầu chương hoặc khi cần giúp; chưa cần nhân vật 3D |
| Chú Nam — cư dân đầu tiên | Tạo lý do gần gũi cho nhà ở và không gian xanh | Một lời chào khi chuyển đến, một yêu cầu có ý nghĩa |
| Linh — người muốn mở cửa hàng | Dẫn vào phần thương mại và nguồn thu | Yêu cầu mở cửa hàng khi đã có đủ cư dân |

Nhân vật xuất hiện ở các mốc có ý nghĩa, tránh hội thoại sau mỗi lần đặt công trình. Mỗi lời nhắn chỉ nên có một ý chính và một việc người chơi có thể làm.

## 3. Vòng chơi và động lực

**Trong một thao tác:** nhận ra nhu cầu → chọn công trình → xem vị trí/chi phí/tác dụng → xác nhận → thấy thay đổi trên thành phố.

**Trong một phiên chơi:** giải quyết một nhu cầu của cư dân → thành phố hoạt động tốt hơn → nhận phần thưởng hoặc mở nội dung → lựa chọn dự án tiếp theo.

**Trong nhiều phiên:** từ nhóm nhà đầu tiên → khu phố có đời sống → thị trấn đáng sống → mở khu phát triển tiếp theo. Người chơi trở lại vì còn một dự án muốn hoàn thành và muốn nhìn thành phố của mình lớn lên.

Ba nguồn động lực cần cùng có:

- **Tiến bộ hữu hình:** nhà mới, khu phố mới, đường phố và không gian xanh thay đổi.
- **Quyết định có ý nghĩa:** mở rộng nhà ở hay đầu tư dịch vụ; kiếm thêm tiền hay làm đẹp khu sống.
- **Gắn bó:** yêu cầu đến từ cư dân và có lời đáp khi được giải quyết; người chơi nhận ra đây là thành phố của mình.

## 4. Hành trình ba chương của bản đầu

| Chương | Câu hỏi người chơi giải quyết | Mốc kết thúc đề xuất | Thành quả cảm nhận |
|---|---|---|---|
| 1 — Những người hàng xóm đầu tiên | “Làm sao để nơi này có người ở và bắt đầu vận hành?” | 50 cư dân, có điện/nước, có khu xanh và bắt đầu cân đối thu/chi | Một khu phố đầu tiên có thể tự vận hành |
| 2 — Khu phố bắt đầu sống | “Làm sao để cư dân có nơi mua sắm và thành phố phát triển bền hơn?” | 100 cư dân, thương mại có nhu cầu thực và kinh tế ổn định | Thành phố có hoạt động, có lựa chọn phát triển |
| 3 — Nơi mọi người muốn ở lại | “Mở rộng thế nào để không mất chất lượng sống?” | 200 cư dân, dịch vụ đáp ứng, hài lòng và ngân sách ổn định qua nhiều chu kỳ | Hoàn thành quảng trường/khu sinh hoạt chung; được công nhận là thị trấn |

Sau chương 3, cho người chơi tiếp tục xây và chỉnh trang. Nội dung mở rộng đến 500/1.000 cư dân, trường học, bệnh viện hoặc khu vực mới được thiết kế sau khi ba chương đầu chơi vui và cân bằng. Chưa đưa các hệ thống đó vào phạm vi đã có.

Các mốc trên là mục tiêu thiết kế, chưa phải kết quả cân bằng hay thời lượng chơi đã đo.

## 5. Kịch bản chi tiết chương 1

### C1-00 — Nhận khu đất

**Bối cảnh:** người chơi thấy khu đất và đoạn đường vào. Camera đặt ở góc nhìn giúp nhận ra khu vực bắt đầu.

**Lời Mai:** “Khu đất này đang chờ những người hàng xóm đầu tiên. Mình bắt đầu bằng một con đường và vài ngôi nhà nhé.”

**Mục tiêu:** hiểu mình đang xây một nơi để người dân đến ở. Chỉ dẫn một thao tác quan sát/kéo camera, sau đó chuyển sang mục tiêu đường đi.

**Kết thúc:** người chơi có thể tự bắt đầu; không yêu cầu đọc hết một bảng hướng dẫn dài.

### C1-01 — Con đường đầu tiên

**Lời Mai:** “Nối dài đường vào để những ngôi nhà mới có lối đi.”

**Việc làm:** thêm đường nối vào mạng đường hiện có; điều kiện đề xuất là có ít nhất 5 ô đường **đã nối**, gồm 3 ô khởi đầu.

**Điều người chơi học:** chọn loại, đặt theo ô, xác nhận và hiểu công trình cần kết nối.

**Phản hồi:** phần đường mới hiện rõ; tiến độ cập nhật; nhận khoản hỗ trợ đầu tiên. Không ngắt chơi bằng hội thoại dài.

**Nếu sai:** chỉ rõ đoạn chưa nối. Cho phép hủy trước khi xác nhận mà không mất tiền. Nhiệm vụ không hoàn thành nhờ đặt đường rời rạc ở xa.

### C1-02 — Những mái nhà đầu tiên

**Lời Chú Nam:** “Chúng tôi muốn chuyển đến. Có một căn nhà cạnh đường là bước khởi đầu tốt rồi.”

**Việc làm:** xây hai nhà ở cạnh mạng đường đã nối. Người chơi được chọn vị trí, không buộc chép một bản đồ mẫu chính xác.

**Điều người chơi học:** sức chứa, giá xây và trạng thái chưa hoạt động.

**Phản hồi:** nhà xuất hiện; thông tin cho biết đã có chỗ ở nhưng còn thiếu điện/nước. Không tạo ảo giác rằng xây xong nhà là cư dân phải đến ngay.

### C1-03 — Bật đèn, mở nước

**Lời Mai:** “Nhà đã sẵn sàng. Thêm điện và nước để mọi người có thể chuyển đến.”

**Việc làm:** đặt một trạm điện và một trạm nước cạnh đường đã nối; bản triển khai kiểm tra mỗi loại đủ cho ít nhất 32 người. Trước khi xây, người chơi thấy công suất, chi phí xây và chi phí vận hành.

**Điều người chơi học:** thành phố là các hệ thống liên kết; cần tính cả chi phí duy trì.

**Phản hồi:** dấu hiệu thiếu dịch vụ được giải quyết; nhà chuyển sang trạng thái sẵn sàng đón cư dân. Giữ biểu hiện này dễ nhận ra ngay trên công trình.

### C1-04 — Chào những người hàng xóm

**Lời Chú Nam:** “Chúng tôi đến rồi! Cảm ơn đã giúp nơi này trở thành một khu phố.”

**Việc làm:** đón 20 cư dân. Khi điều kiện đã đủ, tiến trình đến ở tự diễn ra; không bắt người chơi liên tục bấm thu người hoặc đợi mà không biết lý do.

**Phản hồi quan trọng:** đây là lần đầu thành phố có sức sống. Cần một biểu hiện cư dân đến ở, nhà sáng lên hoặc hoạt động đầu tiên, đi kèm thay đổi dân số và âm thanh ngắn.

**Kinh tế:** giải thích kỳ thuế đầu tiên và chi phí dịch vụ. Có nguồn thu không đồng nghĩa đã có lãi; thông tin phải phản ánh đúng số liệu.

### C1-05 — Một khoảng xanh để gặp nhau

**Lời Chú Nam:** “Có một chỗ ngồi chơi gần nhà thì khu phố sẽ dễ chịu hơn nhiều.”

**Việc làm:** đặt công viên trong phạm vi tác dụng của ít nhất một khu nhà.

**Quyết định:** dành một ô đất thuận tiện để xây thêm nhà hay dùng làm công viên. Người chơi nhìn thấy vùng tác dụng trước khi xác nhận.

**Phản hồi:** nhà được hưởng lợi có dấu hiệu rõ; mức hài lòng tăng theo tác dụng thật. Một lời cảm ơn ngắn thay cho thông báo thưởng tiền chung chung.

### C1-06 — Khu phố tự vận hành

**Lời Mai:** “Bây giờ mình có thể mở rộng. Hãy giữ dịch vụ đủ dùng và theo dõi ngân sách trước khi xây thêm.”

**Việc làm:** tăng đến 50 cư dân và kiểm tra thu nhập không thấp hơn chi phí trong một số chu kỳ liên tiếp. Bản triển khai dùng 3 chu kỳ liên tiếp; vẫn cần cân bằng qua chơi thử.

**Quyết định:** thêm nhà, cải thiện khu xanh hoặc giữ tiền cho hạ tầng. Không mở toàn bộ danh mục mới cùng lúc.

**Kết chương:** ghi nhận khu phố đầu tiên; cho xem trước một công trình/mục tiêu của chương 2. Người chơi được chọn tiếp tục hoặc dừng; tiến trình được lưu.

## 6. Chương 2 và 3 cần thêm lựa chọn gì?

### Chương 2 — Nơi buôn bán đầu tiên

Linh muốn mở cửa hàng phục vụ khu phố. Người chơi cân nhắc chi phí đầu tư, nhu cầu từ dân số và phần đất có thể dành cho nhà ở.

Một tuyến phát triển ưu tiên thương mại để tăng nguồn thu; tuyến khác ưu tiên khu xanh để nâng chất lượng sống. Cả hai quay về cùng mục tiêu thành phố ổn định, không khóa vĩnh viễn tuyến còn lại.

**Luật cần thiết kế thêm:** doanh thu thương mại phải phụ thuộc vào nhu cầu dân cư. Cơ chế hiện tại cho thu nhập cố định khi thành phố có dân; nếu giữ nguyên, có thể xây lặp công trình thương mại mà không có giới hạn nhu cầu. Chưa chốt công thức mới trong tài liệu này.

### Chương 3 — Đủ lớn và vẫn đáng sống

Khu phố đông hơn tạo áp lực lên điện/nước và ngân sách. Người chơi cần đầu tư năng lực phục vụ trước khi mở rộng thêm. Mục tiêu cuối kết hợp dân số, dịch vụ, hài lòng và sự ổn định thay vì chỉ đạt một con số dân.

Thành quả cuối là một quảng trường/khu sinh hoạt chung có thể dùng model hiện tại. Một công trình biểu tượng riêng có thể bổ sung sau, không là điều kiện để thử được chương đầu.

## 7. Thách thức và cách giúp người chơi phục hồi

| Tình huống | Người chơi cần hiểu | Cách phản hồi đề xuất |
|---|---|---|
| Có nhà nhưng không có người ở | Thiếu đường hoặc dịch vụ nào | Chỉ rõ nguyên nhân; dẫn tới nhóm công trình cần dùng |
| Thiếu tiền xây tiếp | Chi phí, tiền dự phòng và tài sản hiện có | Cho xem cách giảm chi, bán công trình và kế hoạch phục hồi; không buộc reset save |
| Dịch vụ hết công suất | Nhà mới chưa được phục vụ đủ | Cảnh báo trước khi xác nhận; cho xem mức thiếu và chi phí nâng năng lực |
| Thu lớn nhưng vẫn mất tiền | Phải tính chi phí vận hành | Hiện thu, chi và chênh lệch ở nơi dễ xem |
| Bán/cắt đường làm mất dịch vụ | Các công trình có liên kết | Báo các ảnh hưởng quan trọng; thiết kế thời gian cảnh báo trước khi cư dân rời đi |
| Quay lại sau khi thoát | Đang ở đoạn nào và làm gì tiếp | Giữ tiến trình, lời nhắn đã xem và phần thưởng đã nhận; nhắc một mục tiêu hiện tại |

Ngân sách khởi đầu và thưởng chưa chốt. 10.000 hiện tại là giá trị prototype; cần thử các cấu hình thấp hơn để tạo lựa chọn mà vẫn tránh kẹt tiền trong hướng dẫn. Không thay số trong code chỉ để tạo cảm giác khó hơn.

## 8. Từ kịch bản sang flow, UI và animation

Ví dụ một sự kiện xuyên suốt — **20 cư dân đầu tiên đến ở**:

| Lớp thiết kế | Điều cần xác định |
|---|---|
| Kịch bản | Đây là khoảnh khắc khu đất trở thành nơi có người sống; Chú Nam gửi lời chào |
| Luật chơi | Chỉ xảy ra khi dân số đạt điều kiện, đường và dịch vụ có hiệu lực; thưởng nhận một lần |
| Hành trình | Người chơi vừa xây xong hạ tầng và cần thấy nỗ lực có kết quả |
| Flow | Hoàn tất điều kiện → ghi nhận sự kiện → phản hồi thành quả → dẫn tới nhu cầu khu xanh |
| UI/UX | Người chơi nhận ra dân số tăng, hiểu lý do và biết việc tiếp theo; không phải đóng nhiều popup |
| Animation/âm thanh | Biểu hiện đến ở, nhà có sức sống, số dân cập nhật và một âm thanh chào mừng; tương ứng đúng sự kiện |

Animation không quyết định tiền, phần thưởng hay tiến trình. Các thay đổi dữ liệu cần được ghi nhận đúng một lần dù người chơi bỏ qua hiệu ứng, chuyển màn hình hoặc đóng app.

Mục đích hiệu ứng theo nhóm:

- **Chọn và đặt:** giúp nhận ra vị trí, hướng và trạng thái hợp lệ.
- **Hoàn tất xây:** tạo cảm giác vật thể đã trở thành một phần thành phố.
- **Dân đến ở:** làm thành phố có sức sống, không chỉ tăng số trên HUD.
- **Thiếu dịch vụ:** thu hút chú ý vừa đủ, tránh nhấp nháy liên tục hoặc khiến người chơi hoảng.
- **Kết chương:** có nhịp ghi nhận thành tựu rõ hơn các nhiệm vụ nhỏ.

Chưa chọn thời lượng, easing hoặc bộ hiệu ứng cụ thể trước khi flow và nhịp chơi được chốt. Với Reduce Motion, vẫn phải truyền đạt đủ trạng thái.

## 9. Khoảng cách ghi nhận trước triển khai

Đã có nền tảng: xây/bán theo lưới, đường kết nối, sức chứa, điện/nước, dân số, hài lòng, thu/chi, lưu và bảy mục tiêu đến 200 dân.

Danh sách thiếu tại thời điểm soạn kịch bản, được xử lý tiếp trong [bản triển khai](CAMPAIGN_IMPLEMENTATION.md):

- Bối cảnh mở đầu, nhân vật và lời nhắn theo sự kiện.
- Cấu trúc chương, thành quả kết chương và dự án tiếp theo.
- Nhiệm vụ đường kiểm tra mạng đã nối; hiện mục tiêu đầu chỉ đếm tổng ô đường.
- Điều kiện ổn định qua nhiều chu kỳ; hiện mục tiêu cuối kiểm tra chênh lệch tức thời.
- Nhu cầu thương mại, vùng tác dụng được thể hiện rõ và cân bằng kinh tế.
- Phản hồi cư dân đến ở/công trình hoạt động; hiện chủ yếu thay số liệu.
- Phục hồi mềm khi mất dịch vụ; hiện dân số có thể giảm ngay khi tính lại năng lực.

Khi triển khai cần dùng ID sự kiện/nhiệm vụ ổn định, lưu trạng thái đã nhận thưởng và đã xem lời nhắn. Không chỉ dựa vào việc UI vừa hiện một mốc để phát thưởng hoặc phát lại hội thoại. Việc chuyển dữ liệu save cũ cần được thiết kế riêng.

## 10. Cách thực hiện sau khi chốt kịch bản

1. Chốt lời hứa của game, mức thử thách, vai trò và ba chương. Chỉnh lại bản này trước nếu hướng cảm xúc chưa phù hợp.
2. Chốt luật chương 1: điều kiện, phần thưởng, thứ tự mở khóa, kết thúc và phục hồi khi làm sai.
3. Viết hành trình và state/action cho chương 1; sau đó mới vẽ flow màn hình.
4. Dùng flow đã chốt để chỉnh UI/UX. Chỉ xây các màn và thông tin cần cho đoạn chơi đó.
5. Thêm animation/âm thanh theo sự kiện, đồng thời chơi thử toàn bộ một đoạn hoàn chỉnh.
6. Cân bằng và sửa theo quan sát người chơi; sau đó mở rộng chương 2 và 3.

Đoạn cần làm hoàn chỉnh đầu tiên: **khu đất → đường → nhà → điện/nước → cư dân đến → công viên → khu phố vận hành**. Đây là phần dùng để kiểm chứng game có cuốn hút trước khi tăng số lượng công trình.

Khi chơi thử, quan sát người mới có trả lời được: mình đóng vai ai; mục tiêu hiện tại là gì; vì sao cần xây công trình này; vừa thay đổi điều gì; còn điều gì khiến mình muốn chơi tiếp. Mốc thời gian ấn tượng đầu, phiên chơi ngắn và tốc độ mở khóa là mục tiêu cần đo, không phải thông số đã được xác nhận.
