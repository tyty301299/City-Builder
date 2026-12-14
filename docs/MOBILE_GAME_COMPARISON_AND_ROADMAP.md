# So sánh game xây thành phố mobile và plan cải thiện City-Builder

Ngày kiểm tra nguồn: **13/12/2026**. Phạm vi: Android và iOS; sáu game quản lý/xây thành phố và một game xây sáng tạo để tham khảo. Đây là khảo sát có chọn lọc, không phải bảng xếp hạng toàn thị trường.

**Đề xuất:** phát triển game **xây khu phố 3D thư giãn, có quản lý nhẹ**, với hai cách chơi rõ ràng: **Tự do xây** và **Chơi theo mục tiêu**. Ưu tiên cảm giác đặt/sửa công trình, diện tích nhìn bản đồ và thành phố có hoạt động. Sau đó mới mở thêm đất, nâng cấp và nội dung dài hạn.

Đây là đề xuất thiết kế để anh xem xét, chưa phải quyết định thay đổi game. Lượt này chỉ nghiên cứu và viết plan.

**Cập nhật triển khai lần lượt:** [bước 1 — giao diện và camera 0.4.1](UI_STAGE_A.md) đã có build chạy simulator. Đã bổ sung [bước 2 — kéo đường và di chuyển 0.4.2](BUILD_TOOLS_STAGE_B.md); kết quả kiểm chứng nằm ở báo cáo triển khai. Bảng chức năng dưới đây giữ hiện trạng tại thời điểm khảo sát; phần triển khai được ghi riêng để không nhầm kế hoạch với tính năng đã hoàn thành.

Tiếp theo đã triển khai [bước 3 — Sandbox và ô lưu riêng 0.4.3](SANDBOX_STAGE_C.md). Chưa coi đây là nghiệm thu phiên chơi 15 phút với người mới hoặc thiết bị thật.

Đã bổ sung [bước 4 — nâng cấp nhà và mở đất 0.4.4](DEVELOPMENT_STAGE_D.md): A → D giữ ô/hướng, chiến dịch mới 16 → 24 → 32, save cũ giữ đất đầy đủ. Các bảng đánh giá bên dưới là ảnh chụp phạm vi tại thời điểm khảo sát; trạng thái mới nhất xem [báo cáo triển khai](IMPLEMENTATION_STATUS.md). Còn chơi thử để cân bằng và nghiệm thu lựa chọn đầu tư của mốc D.

Ngày 14/12 bổ sung [bản đồ dịch vụ 0.4.5](SERVICE_LAYERS.md), hoàn thiện phần chức năng lớp dịch vụ còn thiếu của mốc C: đường, điện/nước và công viên có ký hiệu trên bản đồ, lý do ở nhà được chọn và vùng phục vụ đúng luật. Giữ schema 4. Mốc E (người/xe/âm thanh/dự án) là phần tiếp theo; không đánh dấu nghiệm thu C/D trước khi có chơi thử và kiểm chứng mobile.

Tiếp theo đã có [mốc E — thành phố có sức sống 0.4.6](LIFE_STAGE_E.md): tối đa 6 xe trên mạng đường, nhóm sinh hoạt tối đa 4 người, dự án bố trí đài phun nước gần 3 nhà và phản hồi/cài đặt âm thanh. Mốc F là phần kiểm chứng/phân phối tiếp theo; E chưa được nghiệm thu FPS, thiết bị thật hoặc chơi thử chỉ từ các kiểm tra kỹ thuật.

[Mốc F đang thực hiện ở 0.4.7](QA_STAGE_F.md): sửa preview Xây/Bán khi gián đoạn, 567 kiểm tra với 900 giây mô phỏng/ba lần mở lại, kiểm tra gói xuất và menu iOS Simulator. Chưa có phiên chơi bằng tay/hiệu năng trên thiết bị thật hoặc TestFlight; không đánh dấu F đã qua chỉ từ kết quả này.

[0.4.8 tiếp tục QA tương tác](INTERACTION_QA.md): hộp xác nhận tạm dừng và chỉ chấp nhận một lần, chặn cử chỉ vắt qua HUD, kiểm tra đầy 1.024 ô. 599 kiểm tra đạt; Android QA mới trong workspace boot/cài APK được nhưng vẫn gặp Process system không phản hồi. Chơi thử/thiết bị thật còn mở.

## 1. Bằng chứng và giới hạn

Android 0.4.9 tiếp tục có [versionCode 14 sửa tài nguyên APK](ANDROID_RESOURCE_QA.md): đủ 70 file được tham chiếu, chữ ký/căn chỉnh qua kiểm tra, thêm tám ca đóng gói. Gameplay giữ nguyên; mốc F vẫn cần thiết bị thật và chơi thử.

Ngày 15/12 có [luồng gợi ý đầu tư 0.4.9](GROWTH_CHOICES.md): chạm mục tiêu để so phương án nâng nhà/xây thêm/mở đất bằng giá và preview thật; ưu tiên khôi phục dịch vụ đang thiếu. 685 kiểm tra đạt. Đây là cải thiện khả năng tìm thấy lựa chọn của mốc D, chưa thay cho nghiệm thu người mới hoặc cân bằng.

[Kiểm chứng hai tuyến đầu tư](INVESTMENT_QA.md) đã bổ sung: nâng cấp 4 nhà trong đất 16 × 16 và mua đất 24 × 24/xây 13 nhà, đều đạt 200 dân/12 mục tiêu từ cùng checkpoint kiếm được. Source có 638 kiểm tra đạt; vẫn cần người mới tự tìm và đánh giá lựa chọn, chưa nghiệm thu cân bằng C/D.

Ngày 14/12 bổ sung [bài đo workload của mốc F](PERFORMANCE_QA.md): ba cảnh render, 900 mẫu và số liệu allocator/draw call. Source có 604 kiểm tra đạt. Chưa coi workload đồng bộ trên Mac là FPS/hiệu năng mobile; phiên bản game vẫn 0.4.8.

- Chức năng đối thủ lấy từ nhà phát triển, hướng dẫn chính thức và mô tả do nhà phát triển đăng trên cửa hàng. Có nguồn ngay trong bảng.
- Chưa trực tiếp chơi và đo đầy đủ bảy sản phẩm; nhận định về độ vui, phạm vi phù hợp và rủi ro triển khai là phân tích của bản báo cáo.
- Không suy ra doanh thu, retention hoặc “tính năng thắng thị trường” từ lượt tải/rating. Không lấy giá của một storefront làm giá tại Việt Nam.
- “Chưa xác minh” nghĩa là nguồn đã đọc chưa đủ, không có nghĩa sản phẩm không có chức năng đó. Tính năng mạng và khả dụng có thể khác theo phiên bản/vùng.
- Hiện trạng project được đối chiếu với source, ảnh kit gốc `screenshots/screenshot.png`, ảnh runtime iOS `build/reports/ios-current-review.png` và các tài liệu triển khai. Việc vào menu Simulator không thay cho nghiệm thu một phiên chơi trên điện thoại thật.
- Khảo sát ngày 10/12 vẫn được giữ ở [báo cáo trước](GAME_RESEARCH_AND_MASTER_PLAN.md). Bản mới bổ sung hai đối thủ mobile, công cụ sửa thành phố, ma trận chức năng và backlog gắn với prototype hiện tại.

## 2. Bảy game đáng đối chiếu

Mỗi hàng phân biệt chức năng được nguồn xác nhận với bài học **đề xuất cho project** ở cột cuối.

| Game | Chức năng và vòng chơi chính đã xác minh | Tiến trình/nội dung | Mô hình được nguồn công bố | Nên học cho game của mình |
|---|---|---|---|---|
| [Pocket City 2](https://pocketcitygame.com/) | Phân khu nhà ở/thương mại/công nghiệp; thuế, việc làm, hài lòng, giao thông; khám phá bằng avatar | Quest/XP, quan hệ, công trình lớn; [Sandbox](https://play.google.com/store/apps/details?id=com.codebrewgames.pocketcity2) | Game trả phí trên store; hãng công bố không microtransaction | Một vòng quản lý hoàn chỉnh và chế độ tự do; chưa cần avatar/minigame |
| [SimCity BuildIt](https://www.ea.com/games/simcity/simcity-buildit) | Bố trí công trình, dịch vụ, giao thông, ô nhiễm; thiết kế đô thị | Vùng mới, landmark, Design Challenges, mùa, club và giao thương | [Miễn phí, quảng cáo/IAP](https://play.google.com/store/apps/details?id=com.ea.game.simcitymobile_row) | Thành phố lớn lên có thành quả rõ; tránh kéo toàn bộ vận hành mùa/club vào bản đầu |
| [TheoTown](https://www.theotown.com/) | Phân khu, hạ tầng, địa hình; [đường/sắt/sân bay, dịch vụ và plugin](https://play.google.com/store/apps/details?id=info.flowersoft.theotown.theotown) | Đô thị mở rộng, landmark, nội dung cộng đồng | Store Android công bố offline, quảng cáo/IAP | Mạng hạ tầng có quan hệ nhân–quả; mô phỏng giao thông và plugin để sau |
| [Designer City 2](https://www.spheregamestudios.com/games/designercity2/FAQ.htm) | Di chuyển, nhân bản, cất công trình; lớp thông tin vùng phục vụ, nhà ở/việc làm | Mở đất, nâng cấp, thành tích, tham quan thành phố | [Offline, không timer/energy; miễn phí/IAP](https://apps.apple.com/us/app/designer-city-2/id1383676844) | Công cụ chỉnh trang và thông tin trước khi đầu tư; đây là bản chọn để đối chiếu, không phải bản mới nhất của series |
| [City Island 6](https://sparklingsociety.net/frequently-asked-questions-city-island-6/) | Nhà ở–việc làm–hài lòng; kéo để vẽ đường, nâng cấp/cất công trình | Đất/đảo mới, quest, keys, sự kiện; giới hạn xây đồng thời bằng crane | [Offline, miễn phí/IAP](https://apps.apple.com/us/app/city-island-6-building-town/id1667827548); cash/gold và chờ nâng cấp | Kéo đường, mở khu mới và thay đổi nhìn thấy được; chưa cần thêm nhiều loại tiền |
| [Township](https://playrix.helpshift.com/hc/en/3-township/faq/15991-how-to-play/) | Nông trại → nhà máy → đơn hàng → tiền/XP/vật liệu → xây/mở đất | Match-3, thám hiểm, sự kiện, [regatta/cộng đồng](https://play.google.com/store/apps/details?id=com.playrix.township) | Miễn phí/IAP; listing hiện tại công bố chơi offline, tính năng bổ sung/cuộc thi cần mạng | Nối một nhu cầu với dự án tiếp theo; không thêm sản xuất/match-3 nếu vẫn chọn city builder |
| [Townscaper](https://rawfury.com/games/townscaper/) | Chọn màu, đặt khối; thuật toán tự ghép hình kiến trúc | Nhà phát hành chủ đích không đặt mục tiêu bắt buộc | [Game trả phí trên mobile](https://apps.apple.com/us/app/townscaper/id1549531491) | Niềm vui tạo hình và công cụ trực tiếp; không dùng làm mẫu kinh tế/dân số |

Cả bảy đều có bản Android/iOS được xác nhận qua website hoặc liên kết cửa hàng. Bổ sung đối chiếu [TheoTown iOS](https://apps.apple.com/us/app/theotown-city-simulator/id1459639864), [Township iOS](https://apps.apple.com/us/app/township/id638689075), Designer City 2 [Android](https://play.google.com/store/apps/details?id=com.spheregamestudios.designercity2) và [iOS](https://apps.apple.com/us/app/designer-city-2/id1383676844). Đây là xác nhận có sản phẩm, chưa phải thử cài tại storefront Việt Nam.

## 3. Ma trận chức năng

**✓**: nguồn xác nhận có. **?**: chưa xác minh trong nguồn đã đọc. **Ngoài lõi**: chức năng đó không thuộc vòng chơi mà sản phẩm công bố. Ma trận không chấm “hay hơn” bằng số dấu ✓.

| Chức năng | [Pocket City 2](https://pocketcitygame.com/) | [SimCity BuildIt](https://www.ea.com/games/simcity/simcity-buildit) | [TheoTown](https://play.google.com/store/apps/details?id=info.flowersoft.theotown.theotown) | [Designer City 2](https://www.spheregamestudios.com/games/designercity2/FAQ.htm) | [City Island 6](https://sparklingsociety.net/frequently-asked-questions-city-island-6/) | [Township](https://playrix.helpshift.com/hc/en/3-township/faq/15991-how-to-play/) | [Townscaper](https://rawfury.com/games/townscaper/) |
|---|---|---|---|---|---|---|---|
| Nhà ở và phát triển đô thị | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | Ghép kiến trúc |
| Dịch vụ/hạ tầng ảnh hưởng vận hành | ✓ | ✓ | ✓ | ✓ | Cân bằng thành phố | Công trình cộng đồng | Ngoài lõi |
| Chỉ số kinh tế/nhu cầu | ✓ | ✓ | ✓ | ✓ | ✓ | Đơn hàng/sản xuất | Ngoài lõi |
| Mở vùng/đất/đảo | ? | ✓ | Vùng đô thị | ✓ | ✓ | ✓ | Xây mở tự do |
| Nâng cấp công trình tại chỗ | ? | [✓](https://help.ea.com/en/articles/simcity/simcity-buildit/beginner-guide/) | ? | ✓ | ✓ | ? | Ghép khối thay đổi hình |
| Di chuyển/cất công trình | ? | [Di chuyển](https://help.ea.com/en/articles/simcity/simcity-buildit/beginner-guide/) | ? | ✓ | ✓, cất công trình | ? | ? |
| Kéo để vẽ nhiều ô đường | ? | [✓](https://help.ea.com/en/articles/simcity/simcity-buildit/beginner-guide/) | ? | ? | ✓ | ? | Ngoài lõi |
| Quest/thử thách/thành tích | ✓ | ✓ | ? | ✓ | ✓ | ✓ | Không mục tiêu bắt buộc |
| Chế độ Sandbox riêng | [✓](https://play.google.com/store/apps/details?id=com.codebrewgames.pocketcity2) | ? | ? | ? | ? | ? | Xây sáng tạo là lõi |
| Sản xuất/giao dịch tài nguyên | ? | [Chế tạo vật liệu](https://help.ea.com/en/articles/simcity/simcity-buildit/beginner-guide/) | ? | Giao dịch tài nguyên | ? | Sản xuất/đơn hàng | Ngoài lõi |
| Cộng đồng/online | [Co-op thời gian thực](https://apps.apple.com/us/app/pocket-city-2/id1533709428) | Club/giao thương | Plugin/chia sẻ | Tham quan | Leaderboard | Regatta/cộng đồng | ? |

**Chi tiết dễ kết luận sai:** trang hỗ trợ City Island 6 vẫn mô tả Mayor’s Club bằng “sắp có”; bản báo cáo chỉ xác nhận leaderboard, không coi club là chức năng đã ra mắt. [Nguồn hỗ trợ](https://sparklingsociety.net/support-city-island-6/).

## 4. So với prototype hiện tại

Các trạng thái dưới đây là hiện trạng source, không phải tính năng mới đã được làm trong lượt nghiên cứu này.

| Nhóm chức năng | City-Builder hiện có | Khoảng trống cần giải quyết | Ưu tiên đề xuất |
|---|---|---|---|
| Xây/xoay/bán | Preview, xác nhận giá, kiểm tra ô/tiền, bán hoàn 50% | Đổi bố cục đang phải bán/xây lại | P1: di chuyển an toàn |
| Đường | Đặt từng ô; xét mạng nối về đường vào | Kéo đường, tự chọn model góc/T/ngã tư theo hàng xóm | P1: công cụ nền tảng |
| Bản đồ và HUD | Bản đồ 32 × 32; thẻ thông tin/catalog theo nhóm | UI chiếm nhiều vùng nhìn; người chơi mới bắt đầu từ đất gần trống | P0: bố cục và camera |
| Kinh tế | Dân số tổng hợp, thuế, vận hành, thương mại theo nhu cầu | Chưa có nhiều lựa chọn đầu tư khác nhau | P2: quyết định nhỏ có hệ quả |
| Dịch vụ | Điện/nước tổng công suất và đường nối; công viên có vùng tác dụng | Chưa có lớp hiển thị tổng quan phục vụ/thiếu hụt toàn bản đồ | P1: giải thích; P2: nâng chiều sâu |
| Tiến trình | Ba chương, 12 mục tiêu, lời nhắn cư dân | Nhiều nội dung đã có; cần chứng minh vòng đầu vui trước khi thêm chương | P0: chơi thử và chỉnh flow |
| Cảnh thành phố sống | Người đi bộ minh họa trên đường nối, tối đa 12 | Thiếu xe/hoạt động tại công trình; mô phỏng không theo từng người | P2: lớp hình ảnh có giới hạn |
| Nâng cấp | Có loại công trình mở khóa theo tiến trình | Chưa có nâng cấp tại chỗ | P2: thử trên vài công trình |
| Mở đất | Toàn khu đất hiện dùng được | Chưa có mua/mở từng phần | P2: sau khi công cụ xây ổn |
| Tự do xây | Có bản đồ mẫu để khám phá | Chưa có Sandbox riêng với luật/slot rõ ràng | P1: chế độ sáng tạo |
| Lưu/tiếp tục | JSON versioned, backup, autosave, pause khi nền | Nhiều slot riêng cho mẫu/campaign/sandbox; migration khi thêm đất/cấp nhà | P1: nền tảng dữ liệu |
| Phát hành | APK thử, Xcode project; đã thấy runtime hai simulator | Ký/cài iPhone, thử Android/iPhone thật, đo FPS/RAM và gián đoạn | P0: đi cùng mọi mốc |

Nguồn nội bộ: [builder](../scripts/builder.gd), [kinh tế](../scripts/city_economy.gd), [lưu dữ liệu](../scripts/save_store.gd), [vòng chiến dịch](CAMPAIGN_IMPLEMENTATION.md), [lớp thành phố sống](LIVING_CITY_IMPLEMENTATION.md), [trạng thái build](IMPLEMENTATION_STATUS.md).

Nếu anh đang so với ảnh kit Kenney: ảnh đó là một **thành phố mẫu đã dựng**, còn “Thành phố mới” hiện bắt đầu với ba ô đường và các bảng mục tiêu. Đây là khác biệt giữa cảnh giới thiệu và trạng thái bắt đầu. Cần thống nhất hình ảnh mong muốn trước khi kết luận phải đổi engine hoặc viết lại toàn bộ game.

## 5. Hướng sản phẩm đề xuất

**Lời hứa:** “Tự tay tạo một khu phố nhỏ đẹp và có đời sống; mỗi lần chỉnh bố cục đều thấy kết quả.”

Tham khảo Pocket City 2 cho quản lý/mục tiêu, Designer City 2 cho công cụ sửa, City Island 6 cho thao tác đường/mở đất và Townscaper cho phản hồi tạo hình. Đây là cách kết hợp đề xuất, chưa có bằng chứng rằng nó độc nhất trên thị trường hoặc bảo đảm giữ người chơi.

Ba trụ cột:

1. **Xây và chỉnh trang dễ:** kéo đường, xoay, di chuyển, cất/đặt lại theo lộ trình; preview rõ và sửa sai không gây nản.
2. **Nhìn bản đồ là hiểu:** thấy nơi thiếu dịch vụ, nhà hoạt động và thay đổi sau đầu tư; thông tin chi tiết chỉ xuất hiện khi cần.
3. **Thành phố có đời sống:** công trình thay đổi hình khi lớn lên, có người/xe và vài sự kiện địa phương gắn với khu phố.

Hai chế độ cần phân biệt ngay từ menu:

| Chế độ | Mục đích | Quy tắc đề xuất |
|---|---|---|
| **Tự do xây** | Tạo bố cục đẹp, thử công cụ | Tài chính không giới hạn, không hội thoại bắt buộc; dùng slot riêng, không phát thưởng campaign |
| **Chơi theo mục tiêu** | Học và giải quyết nhu cầu | Giữ luật tiền/dịch vụ và chiến dịch đang có; cho phép bỏ qua lời dẫn đã đọc |

“Xem thành phố mẫu” là lối xem nhanh, dùng dữ liệu riêng. Không tự ghi đè thành phố đang chơi. Chốt mẫu thị giác bằng cùng một bố cục thành phố, rồi so UI mới/cũ trên đúng góc camera đó.

## 6. Backlog theo giá trị và chi phí

P0 là việc cần kiểm chứng trước; P1 là phạm vi bản chơi tốt tiếp theo; P2 mở rộng sau khi vòng đầu đạt yêu cầu. Chi phí **nhỏ/vừa/lớn** là ước lượng tương đối từ source, không phải cam kết thời gian hay báo giá.

| Hạng mục | Cải thiện cho người chơi | Chi phí tương đối và phụ thuộc | Phạm vi đầu / cách nghiệm thu |
|---|---|---|---|
| **P0 — Chốt cảnh mẫu và UI** | Nhận ra đúng game và thấy thành phố rõ | Vừa; cần anh chọn hình ảnh/nhịp chơi | Cùng một map, so hai layout; thu gọn HUD ở trạng thái khám phá, không che điểm đang đặt |
| **P0 — Chơi thử vòng đầu** | Hướng dẫn phục vụ việc xây | Vừa; dùng campaign hiện có | Quan sát người chưa chơi; sửa chỗ mắc trước khi thêm chương |
| **P1 — Kéo đường + tự ghép** | Xây mạng đường bằng một thao tác | Vừa–lớn; gesture, preview nhiều ô và model kết nối | Preview toàn tuyến + tổng giá; xác nhận một lần; hủy không mất tiền; không charge hai lần tại nút giao |
| **P1 — Di chuyển công trình** | Được sửa bố cục đã xây | Vừa; giao dịch map/save | Xem vị trí mới trước; ô cũ chỉ trống khi commit hợp lệ; hủy/thiếu chỗ giữ nguyên trạng thái |
| **P1 — Sandbox và slot riêng** | Có chỗ sáng tạo, thử đồ ngay | Vừa; SaveStore và menu | Campaign, sandbox và mẫu không ghi đè nhau; load đúng luật của từng slot |
| **P1 — Lớp thông tin dịch vụ** | Hiểu vì sao nhà không hoạt động | Vừa; dùng dữ liệu kinh tế có sẵn | Chọn một lớp: đường, điện/nước, công viên; hình/icon đi kèm màu; chạm nhà chỉ đúng nguyên nhân |
| **P2 — Nâng cấp có hình ảnh** | Nhận ra khu phố đang lớn lên | Vừa–lớn; asset, kinh tế và migration | Thử hai cấp ở vài nhà/cửa hàng; hiện giá, công suất và vận hành trước khi mua |
| **P2 — Mở đất theo khu** | Có dự án mở rộng nhìn thấy được | Vừa; phụ thuộc slot/save và luật vị trí | Tận dụng bản đồ 32 × 32 trước; mở từng phần nhỏ, không làm mất công trình trong save cũ |
| **P2 — Lựa chọn khu phố** | Bố trí có nhiều đáp án | Vừa–lớn; cần cân bằng | Ví dụ chọn thêm sức chứa hoặc thêm thương mại/khu xanh; cả hai tuyến đều có thể tiến, không có một đáp án bắt buộc |
| **P2 — Người/xe/hoạt động** | Thành phố có chuyển động và phản hồi | Vừa; graph đường và ngân sách render | Xe minh họa chạy theo đường nối, có giới hạn số lượng; chưa mô phỏng kẹt xe; pause/nền app dừng đúng |
| **P2 — Dự án và sự kiện nhỏ** | Có lý do chỉnh trang tiếp | Vừa; sau khi vòng cơ bản ổn | Một dự án công viên/chợ/quảng trường gắn bố cục; không cần lịch máy chủ hoặc mất phần thưởng vì bỏ một ngày |
| **Sau P2 — Undo nhiều bước** | Mạnh dạn thử bố cục | Lớn hơn vẻ ngoài: tiền, chu kỳ kinh tế, phần thưởng | Thiết kế giao dịch/rollback trước; không nhân đôi thưởng hoặc hoàn tiền sau khi đã nhận lợi ích |

Không tăng số công trình trước khi có công cụ bố trí tốt. Một catalog lớn nhưng đặt/sửa khó sẽ làm nặng thêm vấn đề hiện tại; đây là nhận định thiết kế cần kiểm tra bằng chơi thử.

## 7. Thứ tự thực hiện và điều kiện chuyển mốc

Không đặt ngày phát hành khi chưa biết thời gian làm asset, nhân lực và kết quả chơi thử. Mỗi mốc cho ra một build có thể đánh giá trên Android/iOS.

| Mốc | Đầu ra | Điều kiện qua mốc | Nhóm phụ thuộc |
|---|---|---|---|
| **A — Thống nhất trải nghiệm** | Một map tham chiếu, hai phương án HUD, bản mô tả hai chế độ | Anh nhận ra đúng hướng game mong muốn; khớp cảnh trong ảnh với build thật | Trước thay đổi art/luật lớn |
| **B — Công cụ xây tốt** | HUD đã chọn, kéo đường/tự ghép, di chuyển | Người mới dựng và sửa được một cụm phố; không mất tiền/ô khi hủy hoặc app bị ngắt | A + kiểm tra gesture/transaction |
| **C — Bản chơi 15 phút** | Sandbox/slot riêng, campaign vòng đầu, lớp dịch vụ | Hiểu lý do nhà không hoạt động; có hai bố cục hợp lệ; lưu/mở không mất tiến trình | B + save/migration |
| **D — Thành phố phát triển** | Nâng cấp, mở khu, thêm một lựa chọn đầu tư | Các thay đổi tạo lựa chọn và thành quả khác nhau; không chỉ tăng số phải chờ | C + thử cân bằng |
| **E — Thành phố có sức sống** | Người/xe, âm thanh/phản hồi, một dự án khu phố | Người chơi hiểu hoạt động nào phản ánh luật thật; hiệu ứng không làm tụt hiệu năng mục tiêu | D + ngân sách render |
| **F — Bản thử nghiệm rộng** | APK thử và bản iPhone ký/TestFlight theo tài khoản | Qua thiết bị thật, save/resume, lỗi gián đoạn; có kết quả chơi thử trước khi thêm live service | Tất cả; kiểm tra thiết bị chạy song song từ A |

**Việc nên bắt đầu trước:** mốc A rồi B. Phần dân số, điện/nước, campaign và save đã có nền tảng; không cần viết lại chúng chỉ để thay giao diện.

## 8. Vòng chơi mục tiêu để thử

Các thời lượng là **giả thuyết thiết kế**, không phải số đo từ đối thủ.

| Thời điểm dự kiến | Việc người chơi làm | Thành quả cần thấy |
|---|---|---|
| 0–1 phút | Chọn cách chơi; xem khu đất/cảnh mẫu; nối đường | Hiểu mình được xây gì, nhìn ra lối vào và phản hồi kéo đường |
| 1–3 phút | Đặt nhóm nhà đầu, cấp hạ tầng | Nhà hoạt động, cư dân đến, biết công suất còn lại |
| 3–7 phút | Sửa bố cục; thêm công viên hoặc thương mại | Vị trí phục vụ đúng nhà; nhìn rõ cái được/cái tốn |
| 7–12 phút | Chọn nâng cấp hoặc mở khu | Hai cách đầu tư khác nhau, không chỉ một chuỗi nút phải bấm |
| 12–15 phút | Hoàn thành khu phố đầu, lưu/ảnh thành phố | Thành quả đẹp và một dự án muốn làm tiếp; có thể dừng thoải mái |

Không triển khai cả bảng như một chuỗi nhiệm vụ khóa cứng. Mục tiêu là thử cảm giác tiến bộ; cho người chơi chọn cách đạt kết quả.

## 9. Cách biết bản mới có tốt hơn

Vòng đầu đề xuất **5 người chưa chơi prototype**. Đây là kiểm thử định tính nhỏ, không đủ đo retention hoặc đại diện thị trường.

| Điều cần kiểm chứng | Cách quan sát | Mục tiêu thử nghiệm ban đầu |
|---|---|---|
| Nhìn đúng bản game | Cho xem cảnh mẫu rồi build thật | Ít nhất 4/5 người nhận ra cùng phong cách/thành phố; ghi cụ thể chi tiết gây cảm giác khác |
| Dễ xây và sửa | Không hướng dẫn miệng; yêu cầu nối đường, đặt nhà, đổi vị trí | Ít nhất 4/5 tự làm được; không có trường hợp mất tiền do thao tác hủy/kéo camera |
| Hiểu dịch vụ | Tạo một tình huống thiếu dịch vụ có thể khôi phục | Ít nhất 4/5 xác định và sửa đúng nguyên nhân |
| Có quyền lựa chọn | Quan sát hai người giải cùng một mục tiêu | Có ít nhất hai bố cục/thứ tự đầu tư hợp lệ, không bị hướng dẫn ép thành bản sao |
| Muốn tiếp tục xây | Kết thúc phiên và hỏi muốn làm gì tiếp | Ghi câu trả lời cụ thể và lý do dừng; không biến lời khen thành số retention |
| Chạy được trên điện thoại | Chọn một Android và một iPhone mục tiêu; đo khi pan/zoom/xây và tải save | Mục tiêu ban đầu 30 FPS ở cảnh kiểm tra đã chốt; ghi thiết bị, số công trình, RAM và nhiệt; Simulator không dùng làm chuẩn FPS |

Các ngưỡng 4/5, 15 phút và 30 FPS là mục tiêu dự án đề xuất, không phải benchmark hay tiêu chuẩn ngành đã nghiên cứu. Nếu không đạt, sửa trải nghiệm hiện có trước khi tăng lượng nội dung.

## 10. Mô hình kiếm tiền và phạm vi để sau

Nguồn xác nhận hai kiểu sản phẩm cùng tồn tại: Pocket City 2 công bố không microtransaction, trong khi nhiều đối thủ dùng IAP/quảng cáo. Việc tồn tại của các mô hình này chưa chứng minh mô hình nào phù hợp với người chơi của anh. [Pocket City 2](https://pocketcitygame.com/), [Designer City 2](https://play.google.com/store/apps/details?id=com.spheregamestudios.designercity2).

Đề xuất ban đầu: thiết kế vòng chơi offline không bắt chờ bằng thời gian thật; thử một bản demo đủ vui rồi mới kiểm chứng lựa chọn mua game/mở bản đầy đủ. Nếu sau này chọn miễn phí + cosmetic, cần kế hoạch tạo asset và thử khả năng người chơi muốn mua. Chưa thêm thanh toán trong phạm vi plan tính năng đầu.

Các phần nên để sau: multiplayer thời gian thực, club/war, plugin do người dùng tải, chuỗi sản xuất nhiều vật liệu, match-3, lịch mùa có máy chủ, giao thông theo từng cư dân và bản đồ khổng lồ. Chúng có thể tạo giá trị nhưng kéo thêm backend, nội dung, cân bằng hoặc chi phí render/vận hành. Chỉ mở lại khi có nhu cầu được chứng minh và nguồn lực phù hợp.

Rủi ro của hướng đề xuất cũng cần nhìn rõ: quản lý quá nhẹ có thể thiếu chiều sâu; Sandbox thiếu công cụ/asset sẽ chóng hết việc; người/xe đẹp chưa tự tạo quyết định; chế độ kép tăng chi phí save/QA. Vì vậy bản 15 phút và kiểm thử so sánh là điều kiện trước khi mở rộng.

## 11. Quyết định cần chốt sau bản so sánh

**Đề xuất mặc định:** gần ảnh kit về cảm giác ngắm thành phố, gần Pocket City 2 về quản lý vừa phải, có Sandbox ngay trong phạm vi bản chơi tiếp theo.

Ba lựa chọn để anh cân nhắc:

| Hướng | Ưu tiên lớn nhất | Cái phải đầu tư thêm |
|---|---|---|
| **Xây sáng tạo là chính** | Công cụ, model/biến thể, màu sắc, cảnh quan, chụp thành phố | Nhiều nội dung hình ảnh và công cụ sửa; giảm trọng số nhiệm vụ/kinh tế |
| **Xây sáng tạo + quản lý nhẹ — đề xuất** | Công cụ tốt, vài nhu cầu rõ và lựa chọn phát triển | Cân bằng kinh tế vừa đủ, hướng dẫn gọn, hai chế độ/slot riêng |
| **Quản lý sâu** | Giao thông, việc làm, môi trường, nhiều loại dịch vụ | Mô phỏng, dữ liệu, giải thích hệ thống và kiểm thử lớn hơn |

Chọn hướng này trước khi chốt backlog lớn. Báo cáo là cơ sở quyết định; không tự chuyển prototype sang một game khác trong lúc anh đang chơi thử.
