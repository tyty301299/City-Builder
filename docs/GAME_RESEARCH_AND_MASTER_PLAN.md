# Nghiên cứu game xây thành phố và plan tổng hợp

Bản cập nhật tập trung Android/iOS, ma trận chức năng và backlog sau khi chạy thử prototype: [so sánh mobile và roadmap ngày 13/12/2026](MOBILE_GAME_COMPARISON_AND_ROADMAP.md). Giữ tài liệu này làm cơ sở thiết kế và lịch sử quyết định trước đó.

Ngày đối chiếu nguồn: **10/12/2026**. Phạm vi: thiết kế kịch bản, vòng chơi, tiến trình, trải nghiệm và kế hoạch phát triển cho game Godot, ưu tiên iOS.

**Kết luận đề xuất:** làm game xây thành phố 3D có quản lý nhẹ, mục tiêu gắn với nhu cầu cư dân và tự do bố trí. Lấy **Pocket City 2** làm tham khảo chính về quản lý/nhiệm vụ; học **Townscaper** về niềm vui tạo hình và **Dorfromantik** về quyết định đặt công trình có ý nghĩa. Các hệ thống mùa sự kiện, chuỗi sản xuất lớn, match-3, multiplayer và mô phỏng giao thông sâu để ngoài phạm vi bản đầu.

Đây là đề xuất từ đối chiếu sản phẩm và source hiện tại, chưa phải hướng đã được chủ dự án chốt hoặc đã chứng minh bằng playtest.

**Cập nhật thực hiện:** sau yêu cầu bắt đầu triển khai, đã có [bản chơi 3 chương/12 mục tiêu](CAMPAIGN_IMPLEMENTATION.md). Phần khảo sát source ở mục 9 là hiện trạng trước lần triển khai này; xem tài liệu triển khai để biết những luật đã thay đổi. Chưa có kết quả playtest trên thiết bị.

## 1. Cách nghiên cứu và mức độ bằng chứng

- Đọc trang nhà phát triển/nhà phát hành, mô tả cửa hàng và hướng dẫn chính thức. Các chi tiết sản phẩm bên dưới có nguồn trực tiếp.
- Đã xem ba ảnh chính thức của Pocket City 2: xây dựng, nhân vật/nhiệm vụ và bảng chỉ số. Đã xem hai ảnh quảng bá Townscaper. Ảnh quảng bá không được xem là bằng chứng về toàn bộ HUD hay một phiên chơi thật.
- Chưa trực tiếp chơi hết bảy game, đo onboarding, kiểm thử điều khiển hoặc xác nhận retention. Phần đánh giá cảm giác, độ phù hợp và chi phí triển khai là **nhận định thiết kế**.
- Không sử dụng số lượt tải, doanh thu, rating hay lời quảng cáo “phổ biến nhất” để xếp hạng. Những nguồn đã đọc không đủ chứng minh hiệu quả giữ người chơi.
- Một số lần tải mới Steam bị timeout; Cities: Skylines II dùng nội dung trang Steam đã tải được trong cùng phiên. Townscaper và Dorfromantik đối chiếu qua trang nhà phát hành/nhà phát triển thay thế.
- App Store của Pocket City 2 và Township trả lỗi nội dung, nên không kết luận giá, IAP hoặc khả dụng theo vùng từ hai trang đó. Thông tin iOS lấy từ trang chính thức có liên kết tải tương ứng.

## 2. So sánh bảy game

“Động lực tiếp tục chơi” trong bảng là cơ chế mà sản phẩm cung cấp, không phải kết quả retention đã đo. Mức phù hợp là đánh giá riêng cho project này.

| Game và nhóm | Cách chơi được nguồn xác nhận | Kịch bản/mục tiêu được tổ chức ra sao | Động lực tiếp tục chơi có thể học | Mức phù hợp và giới hạn |
|---|---|---|---|---|
| **Pocket City 2** — city builder, có iOS [S1] | Khu dân cư/thương mại/công nghiệp; quản lý thuế, việc làm, hài lòng, giao thông; có nhiệm vụ, XP, quan hệ, khám phá và minigame | Vai trò thị trưởng; nhiệm vụ gắn với phát triển và hoạt động của thành phố | Thành phố lớn lên, chỉ số cải thiện, hoàn thành nhiệm vụ và mở nội dung | **Tham khảo chính.** Bản đầu học quản lý gọn và nhiệm vụ; khám phá bằng nhân vật/minigame sẽ làm tăng phạm vi đáng kể |
| **SimCity BuildIt** — city builder mobile, có iOS [S2] | Bố trí công trình, dịch vụ, thuế, giao thông/ô nhiễm; sự kiện, landmark, vùng mới, câu lạc bộ và cạnh tranh | Trọng tâm theo nguồn là phát triển đô thị và hoạt động theo mùa/cộng đồng | Mốc mở khóa, công trình đặc biệt, thành phố có bản sắc và sự kiện | **Học trình bày nhu cầu và thành quả.** Vận hành mùa sự kiện/cộng đồng cần nội dung và hệ thống riêng |
| **Township** — xây thị trấn kết hợp sản xuất và match-3, có iOS [S3–S6] | Trồng trọt → sản xuất → đơn hàng → tiền/XP/vật liệu → xây và mở đất; hướng dẫn hiện tại có match-3, sự kiện và thám hiểm | Các yêu cầu và điều kiện mở khóa liên kết thành chuỗi; level/dân số mở nhà máy | Dự án tiếp theo rõ ràng, đơn hàng có đầu ra, vật liệu phục vụ công trình mới | **Học cách nối mục tiêu.** Không nên lấy toàn bộ chuỗi kho/nguyên liệu/chờ/match-3 cho bản city builder hiện tại |
| **TheoTown** — mô phỏng đô thị, có iOS [S7] | Quy hoạch, hạ tầng, tăng trưởng, địa hình; plugin và cộng đồng chia sẻ thành phố | Trang chính thức nhấn mạnh phát triển từ thị trấn đến đô thị và khả năng tùy chỉnh | Tự đặt mục tiêu quy hoạch, mở rộng và thử bố cục/nội dung khác | **Học quan hệ hạ tầng–tăng trưởng.** Plugin/địa hình là những dự án kỹ thuật lớn; nguồn đã đọc không dùng để kết luận game không có nhiệm vụ |
| **Townscaper** — công cụ xây sáng tạo, có iOS [S8] | Chọn màu, đặt khối; thuật toán tạo nhà, mái vòm, cầu/thang/sân theo cấu hình | Nhà phát hành chủ đích mô tả không có mục tiêu bắt buộc; gần một món đồ chơi xây dựng | Bản thân mỗi lần tạo hình và công trình đẹp hơn là phần thưởng | **Rất đáng học về cảm giác xây.** Không cung cấp mẫu kinh tế/dân số cho game của mình; thuật toán hình học của họ cũng không có sẵn trong GridMap hiện tại |
| **Dorfromantik** — xây cảnh quan kết hợp strategy/puzzle; desktop/console [S9–S10] | Đặt tile tạo cảnh quan, hoàn thành quest, mở tile/biome, lập kế hoạch để đạt điểm; có các mode khác nhau và creative mode | Mục tiêu nhỏ và quyết định không gian tạo ra tình huống chơi; không cần coi đây là mẫu cốt truyện NPC | Tối ưu một vị trí, hoàn thành mục tiêu, mở lựa chọn và thử một phiên mới | **Học thiết kế mục tiêu vị trí.** Đây là tham khảo gần ngành, không phải đối thủ iOS trực tiếp được xác nhận bởi nguồn đã đọc; không biến game thành puzzle hex chỉ để sao chép |
| **Cities: Skylines II** — mô phỏng đô thị sâu; bản Windows trên Steam đã đối chiếu [S11] | Đường/điện/nước, kinh tế, dân cư, giao thông và các hệ thống ảnh hưởng lẫn nhau | Tình huống nảy sinh từ hậu quả của quy hoạch, ngân sách và sự phát triển | Giải được vấn đề do mình tạo ra, thử phương án khác và vận hành đô thị lớn | **Tham khảo dài hạn.** Học tính nhân–quả; mô phỏng sâu/quy mô lớn vượt xa phạm vi prototype iOS hiện tại |

## 3. Phân tích kỹ những phần đáng học

### Pocket City 2: mục tiêu và thông tin phục vụ quyết định

Trang chính thức mô tả nhiệm vụ, XP, quan hệ và quản lý chỉ số [S1]. Trong các ảnh đã xem, bản đồ chiếm phần lớn màn hình, hành động Build dễ nhận ra; bảng chỉ số chi tiết là một lớp xem riêng.

**Bài học cho mình:** người chơi cần biết việc đang làm và nguyên nhân thành phố chưa phát triển. Trên HUD chỉ giữ thông tin cần cho quyết định hiện tại; chi tiết thu/chi và dịch vụ có nơi xem sâu hơn. Nhiệm vụ nên dẫn tới việc giải quyết nhu cầu, không chỉ yêu cầu đặt thêm X công trình.

Giới hạn: ảnh nhiệm vụ có nhân vật không chứng minh mình phải làm hệ thống đi bộ, hội thoại 3D hoặc quan hệ ngay trong bản đầu.

### Townscaper: thao tác xây tự nó phải có phần thưởng

Raw Fury mô tả việc đặt khối kết hợp thuật toán tạo hình, công cụ trực quan từ đầu, phong cách dịu và âm thanh thỏa mãn [S8]. Các ảnh quảng bá cho thấy kết quả xây dựng nhiều tầng, nhiều màu và có bố cục rõ.

**Bài học cho mình:** khi đặt nhà/đường, kết quả trên bản đồ phải đẹp và dễ hiểu ngay. Chọn vị trí, xoay, xác nhận và sửa sai cần nhẹ nhàng. Người chơi có thể tiếp tục chỉnh trang ngay cả khi không có nhiệm vụ.

Giới hạn: cảm giác này không đến chỉ từ một animation bật nảy; nó còn phụ thuộc bộ model, cách ghép đường, camera và khả năng sửa bố cục.

### Dorfromantik: quyết định vị trí có thể tạo chiều sâu nhẹ

Nhà phát triển xác nhận quest, mở tile/biome, mục tiêu điểm số và nhiều mode, gồm creative mode [S9–S10].

**Bài học cho mình:** thay vì chỉ “xây một công viên”, dùng mục tiêu “công viên phục vụ được hai cụm nhà”; thay vì chỉ “đạt 100 dân”, yêu cầu “khu dân cư có đủ hạ tầng và ngân sách ổn định”. Người chơi phải suy nghĩ về bố trí, không chỉ tích tiền.

Giới hạn: các mục tiêu công viên/khu phố trên là đề xuất của mình, không phải nhiệm vụ đã được xác nhận trong Dorfromantik.

### Township: nhu cầu này tạo lý do cho dự án tiếp theo

Hướng dẫn hiện tại xác nhận đơn hàng đổi thành tài nguyên xây dựng/mở đất; level và dân số mở nhà máy; nhà máy cần nguyên liệu và thời gian [S4–S5]. Kho đầy cũng có cách xử lý: bán bớt hoặc hoàn thành đơn hàng [S6].

**Bài học cho mình:** hoàn thành một việc cần mở ra một lựa chọn mới có lý do. Ví dụ người dân đến → cần nơi mua sắm → mở thương mại → có nguồn thu cho khu mới.

Giới hạn: chuỗi sản xuất còn kéo theo kho, nhiều loại tiền/vật liệu, thời gian và cân bằng. Trước khi chọn hướng đó phải xác định mô hình sản phẩm; không đưa dần các hệ thống này vào city builder mà thiếu thiết kế tổng thể.

## 4. Quyết định hướng sản phẩm

Ba lựa chọn để đánh giá:

| Hướng | Người chơi chủ yếu thích điều gì? | Ưu điểm với project | Rủi ro/phần việc thêm | Khuyến nghị |
|---|---|---|---|---|
| A — Xây sáng tạo tự do | Tạo thành phố đẹp, ít áp lực | Gần bộ model/GridMap hiện tại | Phải đầu tư mạnh vào công cụ, thẩm mỹ và sự đa dạng; có thể không đáp ứng mong muốn quản lý | Có thể là chế độ phụ về sau |
| B — Quản lý nhẹ có mục tiêu | Vừa tạo thành phố riêng vừa giải quyết nhu cầu | Tận dụng được dân số, dịch vụ, kinh tế và HUD đã có | Cần sửa luật/nhiệm vụ, cân bằng và làm rõ thành quả | **Hướng chính đề xuất** |
| C — Sản xuất/đơn hàng/live events | Hoàn thành chuỗi hàng hóa và dự án liên tục | Có nhiều loại mục tiêu để khai thác | Cần kho, tài nguyên, chờ sản xuất, nội dung, save và có thể backend | Chỉ chọn khi chủ động đổi phạm vi sản phẩm |

Hướng B không bảo đảm thành công thị trường. Nó là phương án phù hợp nhất với yêu cầu city builder iOS và phần nền tảng đã làm, theo đánh giá hiện tại.

## 5. Định nghĩa game của mình

**Lời hứa:** “Từ một con đường nhỏ, xây nên nơi mà cư dân muốn sống.”

**Người chơi:** người thích xây thành phố trên điện thoại, muốn mục tiêu dễ hiểu và có quyền tự bố trí. Đây là giả thuyết người dùng cần kiểm chứng.

**Vòng chơi:** thấy một nhu cầu → lựa chọn đầu tư/vị trí → xây hoặc điều chỉnh → quan sát hệ quả → nhận thành quả → quyết định dự án tiếp theo.

**Điểm riêng đề xuất:** yêu cầu cư dân gắn với một khu phố và vị trí công trình. Người chơi nhận ra “những căn nhà này đã có chỗ sinh hoạt” thay vì chỉ thấy tổng điểm tăng.

**Cốt truyện:** bối cảnh thị trấn mới và một người hướng dẫn ở giai đoạn đầu. Cư dân/chủ cửa hàng xuất hiện bằng lời nhắn khi có lý do. Ba nhân vật trong bản kịch bản trước là lựa chọn nội dung, không phải yêu cầu phải triển khai đủ trước khi có đoạn chơi tốt.

**Động lực trở lại:** một dự án chưa xong, một nhu cầu mới hoặc một khu phố muốn chỉnh trang. Bản đầu ưu tiên động lực này; lịch sự kiện và phần thưởng đăng nhập là quyết định riêng sau khi vòng chơi cốt lõi được kiểm chứng.

## 6. Kịch bản ba chương sau đối chiếu

| Chương | Tình huống | Quyết định chính | Điều kiện thành quả dự kiến | Mở tiếp điều gì? |
|---|---|---|---|---|
| 1 — Những người hàng xóm đầu tiên | Khu đất có lối vào nhưng chưa có đời sống | Đặt nhà, nối đường, cung cấp dịch vụ, giữ tiền để vận hành | 50 dân; hạ tầng có tác dụng; ngân sách đạt điều kiện ổn định được chốt | Một dự án thương mại và lựa chọn khu xanh |
| 2 — Khu phố bắt đầu sống | Dân cư có nhu cầu mua sắm và sinh hoạt | Ưu tiên nguồn thu hay chất lượng sống; bố trí phục vụ đúng cụm nhà | 100 dân; thương mại có nhu cầu; công viên có phạm vi phục vụ rõ | Mở một khu phát triển mới |
| 3 — Nơi mọi người muốn ở lại | Phát triển nhanh gây áp lực lên dịch vụ | Đầu tư năng lực trước hay mở thêm nhà; giữ thành phố cân đối | 200 dân, đủ dịch vụ, hài lòng và thu/chi ổn định qua nhiều chu kỳ | Quảng trường/khu sinh hoạt chung; tiếp tục tự xây |

Không chỉ đổi số 50 → 100 → 200. Mỗi chương phải giới thiệu một loại quyết định mới. Số dân và tiêu chí cụ thể là giả thuyết cân bằng, chưa phải thông số cuối cùng.

## 7. Đoạn chơi đầu tiên cần làm hoàn chỉnh

Các thời gian dưới đây là **mục tiêu thiết kế để chơi thử**, không phải thời lượng đã đo ở game tham khảo hay prototype.

| Giai đoạn | Điều người chơi cần hiểu và làm | Phản hồi cần có |
|---|---|---|
| 0–30 giây | Hiểu vai trò và nhìn thấy đường vào; một lời dẫn ngắn | Nhìn ra khu vực bắt đầu và một mục tiêu hiện tại |
| 30–90 giây | Nối thêm đường; chọn ô, xoay và xác nhận | Đường đã nối rõ ràng, chỉ trừ tiền khi xác nhận |
| Khoảng 1,5–3 phút | Xây nhà và dịch vụ cần thiết | Biết vì sao có/không có cư dân; có một biểu hiện cư dân đến ở |
| Khoảng 3–8 phút | Có kỳ thu đầu, thêm khu xanh, xem tác dụng | Phân biệt thu nhập với lãi; thấy nhà được phục vụ |
| Khoảng 8–15 phút | Cân nhắc mở rộng hoặc đầu tư; hoàn thành khu phố đầu | Một thành quả nhìn thấy được và một dự án tiếp theo |

Khả năng sửa sai phải đi cùng hướng dẫn. Hủy trước khi xác nhận không mất tiền; ô không hợp lệ có lý do; sau khi gặp thiếu dịch vụ hoặc hụt ngân sách có đường phục hồi rõ.

## 8. Ma trận tính năng cho bản đầu

P0/P1/P2 dưới đây là mức ưu tiên thiết kế trong tài liệu này, không phải các mốc P0–P5 của kế hoạch build cũ.

| Phần việc | Tham khảo | Ưu tiên | Prototype hiện có | Kết quả cần đạt |
|---|---|---|---|---|
| Xây/chọn/xoay/sửa sai thoải mái | Townscaper [S8] | P0 | Đã có chọn/xoay/xây/bán | Đoạn chơi không bị khó điều khiển phá nhịp |
| Nhu cầu và quan hệ nhân–quả | Pocket City 2, TheoTown, Cities II [S1,S7,S11] | P0 | Đường, điện/nước, dân số tổng hợp | Biết công trình hoạt động hay không và lý do |
| Nhiệm vụ có mục đích và tiến trình | Pocket City 2, Dorfromantik [S1,S9–S10] | P0 | Bảy mục tiêu tuyến tính | Mỗi mục tiêu dạy hoặc mở một quyết định mới |
| Kết chương/dự án tiếp theo | Bài học tiến trình từ S1–S5 | P0 | Chưa có | Có thành quả hữu hình sau khu phố đầu |
| Kinh tế có ý nghĩa | S1,S4,S11 | P0 | Thu/chi; thương mại còn đơn giản | Có ít nhất hai cách đầu tư hợp lệ; hạn chế kiếm tiền bằng xây lặp không có nhu cầu |
| Gợi ý và phục hồi | Luật mới đề xuất | P0 | Có lỗi vị trí/tiền và refund | Không kẹt hướng dẫn hoặc mất cư dân đột ngột mà không hiểu |
| Yêu cầu phục vụ một khu phố | Kết hợp mục tiêu vị trí từ S9–S10 với luật công viên hiện tại | P1 | Đã tính khoảng cách công viên | Thấy trước phạm vi và tác dụng sau khi xây |
| Animation thành phố có đời sống | Tinh thần phản hồi xây từ S8; đề xuất riêng | P1 | Chủ yếu model tĩnh và số liệu | Có nhịp xây xong, đến ở và hoạt động; không cần mô phỏng từng cư dân |
| Mở đất/nâng cấp/thêm hình thái công trình | S1–S5,S7 | P1 | Mở loại nhà theo dân; đất chưa khóa | Mở rộng tạo lựa chọn và thay đổi hình ảnh |
| Cài đặt, lưu và tiếp tục đáng tin | Yêu cầu sản phẩm | P0 | Save/backup đã có | Giữ thành phố, thưởng, tiến trình và sự kiện đã xem |
| Free-build riêng, photo mode | Townscaper, creative mode của Dorfromantik [S8,S10] | P2 | Có bản đồ mẫu để xem | Bổ sung khi quản lý nhẹ đã chơi tốt |
| Chuỗi sản xuất, kho, match-3, mùa sự kiện, câu lạc bộ, plugin, traffic AI sâu | S2–S7,S11 | Để sau | Chưa có | Không đưa vào bản đầu chỉ vì game lớn có |

## 9. Khoảng cách cụ thể trong source cần giải quyết

Đây là kết quả đọc project, không phải suy đoán từ game khác:

1. `city_economy.gd`: mục tiêu đầu kiểm tra `roads >= 5`, không phải số ô trong mạng đã nối. Luật hướng dẫn cần thống nhất với lời giải thích.
2. `revenue()`: cộng thu nhập thương mại cố định khi có dân. Cần thiết kế giới hạn theo nhu cầu trước khi thương mại trở thành một lựa chọn chính.
3. `rebuild()`: dân số có thể giảm ngay về năng lực mới khi mất dịch vụ. Cần chốt cảnh báo/thời gian phục hồi để hậu quả dễ hiểu và vừa với độ khó.
4. Mốc 50/100/200 dân thiếu đủ loại quyết định khác nhau; điều kiện cuối hiện chỉ nhìn thu/chi tức thời.
5. `DataMap`/`SaveStore` hiện lưu `quest_step` 0–7 và thưởng theo tiến trình đó. Chương, sự kiện một lần và lựa chọn mới cần hợp đồng save/migration; không thay ý nghĩa index âm thầm.
6. Toàn bộ bản đồ 32 × 32 hiện có sẵn; mở đất trong kịch bản chưa phải tính năng đã làm.
7. Model trạm điện/nước vẫn là đại diện tạm. Trải nghiệm và hình ảnh cuối cần thay asset phù hợp.

## 10. Plan thực hiện theo thứ tự

| Mốc | Công việc | Đầu ra cụ thể | Điều kiện chuyển bước |
|---|---|---|---|
| **M0 — Nghiên cứu** | So sánh bảy game và source, xác định bài học/giới hạn | Tài liệu này và danh sách nguồn | Phân biệt rõ hướng sản phẩm, không ghép tất cả tính năng tham khảo |
| **M1 — Chốt kịch bản** | Chốt lời hứa, cảm xúc, vai trò, ba chương, đoạn chơi đầu | `GAME_SCENARIO.md` được chỉnh theo định hướng đã chọn | Mỗi chương có tình huống, lựa chọn, thành quả và việc muốn làm tiếp |
| **M2 — Chốt luật và cân bằng** | Nhiệm vụ, dịch vụ, thương mại, chi phí, phục hồi, mở khóa, save | Bảng luật/giá/triggers; các ca mô phỏng và hợp đồng migration | Có hai tuyến phát triển hợp lệ, không kẹt tiền trong hướng dẫn; thưởng không nhận lặp |
| **M3 — Hành trình và flow** | Từ người mới đến kết chương; trạng thái bình thường/lỗi/hủy/tiếp tục | Sơ đồ flow và state/action cho chương 1 | Mỗi trạng thái có đường đi tiếp hoặc cách phục hồi; không có bước thừa chỉ để mở một màn |
| **M4 — UI/UX theo flow** | Chọn thông tin, phân cấp, thao tác và trợ giúp | Wireframe rồi giao diện thực; tái sử dụng V2 khi phù hợp | Người mới tìm được việc cần làm và hiểu lý do thất bại trên iPhone mục tiêu |
| **M5 — Đoạn chơi hoàn chỉnh** | Ghép chương 1 với phản hồi xây/dân đến/kết chương và âm thanh | Một build đi từ khu đất đến khu phố đầu | Hoàn tất cả vòng trên thiết bị; dữ liệu không phụ thuộc thời lượng animation |
| **M6 — Chơi thử và mở rộng** | Quan sát người chơi, sửa luật/flow, rồi làm chương 2–3 | Ghi nhận playtest, thay đổi có lý do, build tiếp theo | Có bằng chứng người chơi hiểu, có lựa chọn và muốn làm tiếp trước khi tăng lượng nội dung |
| **M7 — Hoàn thiện và bàn giao iOS** | Kiểm tra ba chương, save/tiếp tục, gián đoạn app, điều khiển, hiệu năng; hoàn thiện asset và ký bản phát hành | Build trên iPhone thật, bản TestFlight và hồ sơ phát hành theo phạm vi đã chốt | Không còn lỗi chặn vòng chơi/lưu dữ liệu; kiểm chứng trên thiết bị mục tiêu; đạt checklist phát hành |

Chưa đặt ngày cam kết. Thời gian triển khai phụ thuộc định hướng được chốt, asset, ký iOS và kết quả chơi thử. Không đánh dấu một mốc UX hoàn thành chỉ vì build được.

Build và kiểm tra iOS phải đi cùng các mốc triển khai, bắt đầu từ đoạn chơi chương 1; M7 là bước tổng nghiệm thu. Theo dõi giới hạn toolchain và việc chưa kiểm chứng tại [hướng dẫn build iOS](IOS_BUILD.md) và [trạng thái triển khai](IMPLEMENTATION_STATUS.md). Các bản đã compile chưa tự chứng minh thao tác, hình ảnh hoặc hiệu năng đạt yêu cầu trên iPhone.

## 11. Ví dụ nối kịch bản → flow → UI/UX → animation

| Sự kiện | Kịch bản và luật cần chốt trước | Flow và UI cần phục vụ | Animation/âm thanh có mục đích |
|---|---|---|---|
| Xây nhà đầu tiên | Căn nhà phục vụ ai, cần điều kiện gì, tốn bao nhiêu | Chọn nhà → xem ô/giá → xác nhận; lỗi giữ nguyên lựa chọn | Phản hồi công trình đã hình thành; một âm đặt nhà |
| Dịch vụ chưa đủ | Phần nào thiếu và hậu quả xảy ra khi nào | Dấu hiệu tại nhà → giải thích → mở nhóm dịch vụ | Thu hút chú ý vừa đủ; hết cảnh báo khi được xử lý |
| Cư dân đầu tiên đến | Điều kiện đến ở, thay đổi thật, sự kiện nhận một lần | Cho thấy dân số và nhà hoạt động; dẫn tới nhu cầu tiếp theo | Đến ở/nhà có sức sống; không chỉ tăng một con số |
| Hoàn thành khu phố | Tổ hợp mục tiêu đã đạt; phần thưởng có ý nghĩa | Ghi nhận thành quả → chọn tiếp tục hoặc ngắm thành phố | Nhịp thành tựu rõ hơn nhiệm vụ nhỏ, có thể bỏ qua |

Không suy ra thời lượng/easing của hiệu ứng từ ảnh quảng bá. Các thông số đó được thử trên build sau khi xác định sự kiện và mục đích.

## 12. Chơi thử để biết game có “ổn” hay chưa

Đề xuất vòng đầu với 3–5 người chưa chơi prototype; đây là kế hoạch nghiên cứu, chưa có kết quả:

- Họ có tự hiểu mục tiêu đầu và đặt công trình mà không cần hướng dẫn miệng không?
- Khi không có cư dân, họ có tìm được nguyên nhân và sửa đúng không?
- Có nhận ra thu nhập khác với lợi nhuận không?
- Có lựa chọn bố cục hoặc thứ tự đầu tư khác nhau mà vẫn tiến được không?
- Khi kết thúc khu phố đầu, họ có nhận ra thành quả và biết dự án tiếp theo không?
- Họ muốn làm thêm việc gì, hay chỉ tiếp tục vì còn thông báo phải bấm?

Ghi lại chỗ mắc, số lần thao tác sai, thời gian đến thành quả đầu và lý do dừng. Ngưỡng thời gian ở mục 7 cần sửa theo kết quả thực tế. Không dùng feedback “đẹp” thay cho kiểm tra toàn bộ vòng chơi.

## 13. Các quyết định còn mở

1. Mức ưu tiên giữa thư giãn và thử thách quản lý. Bản đề xuất hiện nghiêng về kết hợp, tăng độ khó dần.
2. Bản sắc nội dung: thị trấn hiện đại trung tính hay có nét địa phương. Đây ảnh hưởng asset và lời dẫn, không buộc thay toàn bộ luật.
3. Mô hình thương mại của sản phẩm. Pocket City 2 công bố không có microtransactions [S1]; Township có IAP/Town Pass và rút ngắn thời gian bằng T-Cash [S5–S6]. Chưa mặc định mô hình nào cho game của mình và chưa thiết kế chờ để bán tăng tốc.

Trước mắt cần thống nhất M1 và M2; các mốc sau phụ thuộc hai phần này. Lượt nghiên cứu này chỉ cập nhật tài liệu, không đổi gameplay, UI hoặc build đang chạy.

## 14. Nguồn và nội dung đã đối chiếu

| ID | Nguồn | Nội dung sử dụng |
|---|---|---|
| S1 | [Pocket City 2 — Codebrew Games](https://pocketcitygame.com/) | Quản lý, nhiệm vụ/XP/quan hệ, khám phá, minigame, sự kiện, iOS/Android, không microtransactions; đã xem ảnh `1_build.jpg`, `4_quests.jpg`, `6_stats.jpg` trên trang |
| S2 | [SimCity BuildIt — EA](https://www.ea.com/games/simcity/simcity-buildit) | Thuế, dịch vụ, giao thông/ô nhiễm, thiết kế, landmark, mùa sự kiện, vùng mới và câu lạc bộ; có liên kết iOS |
| S3 | [Township — Playrix](https://playrix.com/games/township) | Xây thị trấn, hạ tầng, thu hoạch, khai thác và giao thương; liên kết iOS |
| S4 | [Township — How to play?](https://playrix.helpshift.com/hc/en/3-township/faq/15991-how-to-play/) | Vòng đơn hàng, tài nguyên, dân số, nhà máy, mở đất; hướng dẫn hiện tại có match-3 |
| S5 | [Township — Factories](https://playrix.helpshift.com/hc/en/3-township/faq/10055-how-do-i-find-and-unlock-factories/) và [Farming & Production](https://playrix.helpshift.com/hc/en/3-township/faq/15993-farming-production/) | Điều kiện level/dân số, nguyên liệu, thời gian xây, T-Cash; sản xuất và các kiểu đơn hàng |
| S6 | [Township — My barn is full](https://playrix.helpshift.com/hc/en/3-township/faq/130-my-barn-is-full/) | Giới hạn kho, cách bán/hoàn thành đơn, nâng kho và perk Town Pass |
| S7 | [TheoTown — blueflower](https://www.theotown.com/) | Quy hoạch, hạ tầng, địa hình, tăng trưởng, plugin/cộng đồng và liên kết tải iOS |
| S8 | [Townscaper — Raw Fury](https://rawfury.com/games/townscaper/) | Chủ đích không có mục tiêu bắt buộc, đặt khối/thuật toán, công cụ, màu/âm thanh, danh sách nền tảng; đã xem hai ảnh quảng bá |
| S9 | [Dorfromantik — Toukana](https://www.toukana.com/dorfromantik) | Đặt tile, quest, tile/biome và nền tảng |
| S10 | [Dorfromantik — presskit chính thức](https://www.toukana.com/dorfromantik/presskit) | Các mode, creative, mục tiêu điểm, mở nội dung và nền tảng; phần board game được tách khỏi phân tích videogame |
| S11 | [Cities: Skylines II — Steam](https://store.steampowered.com/app/949230/Cities_Skylines_II/) | Mô tả của nhà phát hành về hạ tầng, kinh tế, dân cư và hệ thống tương tác; bản Windows đã đối chiếu |

Nguồn nội bộ: `scripts/city_economy.gd`, `scripts/data_map.gd`, `scripts/save_store.gd`, `structures/*.tres`, `docs/GAME_SCENARIO.md`, `docs/GAME_UX_REVIEW.md` và kế hoạch phát triển gốc.

Các trang nhà phát hành có mục đích quảng bá; bản này chỉ sử dụng chúng để xác nhận đặc điểm sản phẩm, không coi những tuyên bố về độ vui/thành công là bằng chứng độc lập.
