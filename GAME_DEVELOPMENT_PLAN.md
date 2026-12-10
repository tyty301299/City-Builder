# Kế hoạch phát triển game xây dựng thành phố — iOS trước

Ngày lập: 10/12/2026. Đây là kế hoạch gốc; đã bắt đầu triển khai prototype. Xem [trạng thái và bằng chứng kiểm tra](docs/IMPLEMENTATION_STATUS.md) cùng [hướng dẫn build iOS](docs/IOS_BUILD.md) để biết phần đã làm và phần còn thiếu.

Ưu tiên mới theo phản hồi: chốt [kịch bản và thiết kế game](docs/GAME_SCENARIO.md) trước khi mở rộng flow, UI/UX và animation. Giao diện V2 hiện dùng để thử cơ chế; thiết kế cuối sẽ bám vào kịch bản đã chốt.

Bản nghiên cứu cập nhật: [so sánh 7 game và plan tổng hợp](docs/GAME_RESEARCH_AND_MASTER_PLAN.md). Tài liệu đó bổ sung Townscaper, Dorfromantik, hướng dẫn Township hiện tại và lộ trình thiết kế M0–M7; dùng làm tham chiếu chính cho quyết định sản phẩm tiếp theo. Các mốc build bên dưới vẫn dùng để theo dõi việc bàn giao kỹ thuật.

Bản triển khai tiếp theo đã có [3 chương, 12 mục tiêu và luật cụ thể](docs/CAMPAIGN_IMPLEMENTATION.md). Các bảng phạm vi ban đầu bên dưới là lịch sử kế hoạch; xem báo cáo triển khai để đối chiếu tính năng hiện hành.

## 1. Mục tiêu và quyết định

**Yêu cầu đã chốt:** phát triển game xây dựng thành phố từ project hiện có; nền tảng phát hành đầu tiên là iOS.

**Đề xuất để triển khai:** game 3D low-poly, iPhone màn hình ngang, một người chơi, offline, xây thành phố hiện đại. Người chơi xây đường và nhà, đón cư dân, thu thuế, đáp ứng dịch vụ và mở rộng thành phố. Giữ bộ model hiện tại để tập trung làm gameplay trước.

Các đề xuất chưa phải yêu cầu đã được anh xác nhận: màn hình ngang, offline, bối cảnh, tên game, mức hỗ trợ iPad và mô hình thu phí. Không mặc định thêm quảng cáo, IAP, tài khoản hoặc backend vào bản đầu.

**Đích bản 1.0:** cài được trên iPhone, có hướng dẫn, có vòng chơi kinh tế hoàn chỉnh, có mục tiêu tăng trưởng, lưu được tiến trình, có thể gửi TestFlight và chuẩn bị hồ sơ App Store. Đạt các mốc dưới đây mới xem là hoàn thành; mở được scene trong editor chưa đủ.

## 2. Game tham khảo và cách áp dụng

Các mô tả dưới đây dựa vào trang chính thức kiểm tra ngày 10/12/2026. Mức độ phù hợp và lựa chọn tính năng là đánh giá cho project này, không phải xếp hạng chất lượng hoặc doanh thu.

| Game | Cách chơi cốt lõi | Điểm nên học | Khó khăn nếu làm theo đầy đủ | Áp dụng cho mình |
|---|---|---|---|---|
| [SimCity BuildIt](https://www.ea.com/games/simcity/simcity-buildit) — có iOS | Phát triển đô thị, bố trí dịch vụ, quản lý tài nguyên; có giao thương, câu lạc bộ và sự kiện | Thành phố phát triển trực quan, nhu cầu dịch vụ rõ ràng, mục tiêu mở khóa | Nội dung sự kiện và hệ thống xã hội làm tăng chi phí phát triển/vận hành | Học vòng xây dựng → phát triển → mở khóa và cách báo thiếu dịch vụ |
| [Pocket City 2](https://pocketcitygame.com/) — iOS/Android | Quy hoạch nhà ở, thương mại, công nghiệp; cân bằng kinh tế, hoàn thành nhiệm vụ; có khám phá thành phố và minigame | Mô hình city builder gọn, nhiệm vụ dẫn dắt, chỉ số kinh tế có ý nghĩa | Khám phá bằng nhân vật và minigame tạo thêm nhiều hệ thống | Tham khảo chính cho gameplay quản lý quy mô nhỏ; khám phá bằng nhân vật để sau |
| [TheoTown](https://www.theotown.com/) — có iOS | Quy hoạch khu vực, hạ tầng và phát triển đô thị; có công cụ địa hình và plugin | Tính liên kết giữa đường, công trình và tăng trưởng; nội dung mở rộng | Địa hình và plugin tăng yêu cầu kỹ thuật; phong cách hình ảnh khác project | Học quy tắc kết nối đường và cách thể hiện nhu cầu |
| [Township](https://playrix.com/games/township) — có iOS | Xây thị trấn kết hợp trồng trọt, sản xuất, đơn hàng; hướng dẫn hiện tại có match-3 | Chuỗi mục tiêu nối tiếp, tài nguyên phục vụ dự án mới | Sản xuất, kho, giao hàng và match-3 tạo thêm nhiều hệ thống | Học cách nối mục tiêu; chưa đưa toàn bộ chuỗi này vào bản đầu. Xem nguồn S3–S6 trong bản nghiên cứu cập nhật |
| [Cities: Skylines II](https://store.steampowered.com/app/949230/Cities_Skylines_II/) — bản Windows trên Steam được kiểm tra | Quy hoạch đô thị, hạ tầng, kinh tế và các hệ thống mô phỏng liên kết | Quyết định bố trí thành phố tạo ra hậu quả về ngân sách, giao thông, dịch vụ | Mô phỏng sâu, quy mô lớn và yêu cầu hiệu năng vượt xa bộ kit hiện tại | Dùng làm tham khảo dài hạn; bản đầu chỉ mô phỏng tổng hợp |

**Khuyến nghị:** lấy cách quản lý gọn của Pocket City làm nền, học khả năng đọc thành phố từ SimCity BuildIt, giữ model low-poly sẵn có. Có thể tạo bản sắc bằng tên công trình tiếng Việt và một bộ công trình địa phương ở giai đoạn nội dung. Đây là hướng đề xuất, chưa có dữ liệu chứng minh nhu cầu thị trường.

## 3. Hiện trạng khi khảo sát ban đầu

Đã đọc toàn bộ 6 script, scene chính, cấu hình và các tài nguyên công trình. Chưa chạy thử bằng Godot trong phiên khảo sát.

| Thành phần | Hiện có | Việc tiếp theo |
|---|---|---|
| Engine | `project.godot` khai báo Godot 4.6 / Forward Plus, GDScript | Chốt bản Godot cụ thể; đo và chọn renderer phù hợp iPhone |
| Xây dựng | GridMap, đặt/xoay/xóa, 15 tài nguyên công trình | Thêm kiểm tra vị trí, tiền, kết nối đường, trạng thái xem trước |
| Camera | Chuột và bàn phím | Sửa tốc độ phụ thuộc FPS; thêm pan/pinch/rotate cảm ứng |
| Kinh tế | Tiền ban đầu 10.000; trừ tiền khi xây | Thêm dân số, thu nhập, chi phí, dịch vụ |
| Lưu dữ liệu | Lưu/tải `user://map.res`, có bản đồ mẫu | Tải an toàn, autosave, bản sao dự phòng, phiên bản dữ liệu |
| UI | Số tiền, hình hướng dẫn phím | Menu, HUD, bảng xây dựng, thông tin công trình, nhiệm vụ |
| Build | Chưa thấy `export_presets.cfg` | Tạo preset iOS, export Xcode, kiểm tra trên iPhone |
| Quy trình | Chưa thấy thư mục `.git`, bộ test hoặc CI trong thư mục hiện tại | Thiết lập version control và quy trình kiểm tra/build |

Các lỗi đã nhận diện qua code cần xử lý ở mốc đầu:

- `scripts/builder.gd:118`: tạo lại model xem trước mỗi frame, kể cả không đổi lựa chọn.
- `scripts/builder.gd:78`: đặt công trình trước khi kiểm tra đủ tiền, có thể âm tiền.
- `scripts/builder.gd:155`: xóa GridMap trước khi xác nhận tải được save.
- `scripts/view.gd:42`: cộng vị trí camera mỗi frame nhưng không nhân thời gian.

## 4. Cách chơi đề xuất cho bản đầu

### Vòng chơi

```mermaid
flowchart LR
    A[Xây đường và nhà] --> B[Cư dân đến ở]
    B --> C[Thu thuế theo thời gian]
    C --> D[Xây dịch vụ và công viên]
    D --> E[Tăng mức hài lòng và dân số]
    E --> F[Hoàn thành nhiệm vụ, mở khóa đất]
    F --> A
```

Người chơi cần chọn giữa mở rộng để tăng thu và đầu tư dịch vụ để thành phố vận hành tốt. Thành phố thiếu dịch vụ sẽ tăng trưởng chậm; UI giải thích nguyên nhân và chỉ ra cách khắc phục.

### Phạm vi MVP

MVP là bản chơi thử có đủ một vòng phát triển và có thể build lên iPhone. Các con số sau là **giả thuyết thiết kế ban đầu**, cần cân bằng bằng chơi thử.

| Hệ thống | Quy tắc ban đầu |
|---|---|
| Bản đồ | Lưới 32 × 32; mở đầu một vùng 16 × 16; mép bản đồ có điểm nối đường vào thành phố |
| Tiền | Giữ 10.000 tiền khởi đầu để dễ so sánh với bộ kit; giá và tốc độ thu sẽ điều chỉnh |
| Xây dựng | Mỗi công trình chiếm 1 ô trong MVP; ô hợp lệ, đã mở khóa và đủ tiền mới được xác nhận |
| Đường | Dùng hệ thống ô đường; chỉ mạng đường nối được đến cổng thành phố mới được tính là hoạt động |
| Nhà ở | Nhà cạnh đường hoạt động và đủ điện/nước mới nhận cư dân; dân số tăng dần đến sức chứa |
| Kinh tế | Tick mô phỏng mỗi giây; trả thu nhập và chi phí theo chu kỳ 10 giây lúc đang chơi |
| Dịch vụ | Điện/nước tính theo tổng công suất toàn thành phố; chưa dựng mạng ống/dây. Khi thiếu, tỷ lệ đáp ứng giảm và tăng trưởng chậm |
| Công viên | Tạo bonus hài lòng trong bán kính; hiển thị vùng tác dụng khi chọn công trình |
| Mức hài lòng | Giá trị 0–100 từ mức đáp ứng dịch vụ và công viên; tác động tốc độ đến ở và hiệu quả thu thuế |
| Tiến trình | Mốc 50 / 100 / 200 dân để hướng dẫn và mở nội dung; mục tiêu chơi thử đầu là đạt 200 dân và duy trì lãi |
| Kẹt tiền | Chặn xây nếu thiếu tiền; bán công trình hoàn lại một phần và giảm chi phí vận hành; hướng dẫn phục hồi khi thâm hụt |
| Offline | Lưu tiến trình trên máy; bản đầu không cộng thu nhập trong thời gian tắt app |

Công thức kinh tế dự kiến: thu nhập từ dân cư đang ở × thuế cơ bản × hệ số hài lòng; chi phí là tổng vận hành của công trình đã xây. Tính tiền bằng đơn vị nguyên và quy định làm tròn nhất quán. Giá, thuế, sức chứa và chi phí nằm trong Resource để chỉnh cân bằng không cần sửa thuật toán.

Danh mục gameplay cần có: đường, nhà ở, cửa hàng, điện, nước, công viên. Bộ kit có model đường/nhà/cây nhưng chưa có toàn bộ model dịch vụ; dùng hình đại diện tạm có nhãn rõ ở prototype, thay bằng model phù hợp trước khi chốt nội dung.

Chưa đưa vào MVP: xe và người đi lại theo đường đi riêng, giao thông thực, trồng trọt, chuỗi sản xuất, multiplayer, cloud save, quảng cáo, IAP, mùa sự kiện, địa hình thay đổi. Các mục này chỉ lên kế hoạch sau khi vòng chơi chính được kiểm chứng.

### Phiên chơi đầu tiên

1. Mở game, chọn “Thành phố mới”, đọc hướng dẫn thao tác ngắn.
2. Kéo một đoạn đường từ cổng, đặt các căn nhà đầu tiên.
3. Xây điện và nước; người dân bắt đầu đến, nhận kỳ thuế đầu.
4. Nhận nhiệm vụ tăng dân số, đặt công viên để tăng hài lòng.
5. Thu nhập tăng, mở khóa công trình và phần đất tiếp theo.
6. Đạt mục tiêu đầu tiên; người chơi tiếp tục phát triển và tự bố trí thành phố.

Đường và điểm nhập cư cần hiện rõ từ đầu. Nhiệm vụ thưởng đủ để hoàn thành chuỗi hướng dẫn mà không thể tiêu hết tiền trước khi mở được nguồn thu.

## 5. Luồng màn hình và điều khiển iPhone

```mermaid
flowchart TD
    A[Mở app] --> B[Menu chính]
    B --> C[Thành phố mới]
    B --> D[Tiếp tục bản lưu hợp lệ]
    C --> E[Hướng dẫn lần đầu]
    E --> F[Màn hình thành phố]
    D --> F
    F --> G[Chọn công trình]
    G --> H[Xem trước vị trí và giá]
    H --> I{Hợp lệ và đủ tiền?}
    I -->|Có| J[Xác nhận xây]
    I -->|Không| K[Hiển thị lý do]
    K --> H
    H -->|Hủy| F
    J --> F
    F --> L[Chọn công trình đã xây]
    L --> M[Thông tin hoặc bán công trình]
    F --> N[Tạm dừng, cài đặt, lưu]
    N --> F
```

Màn hình thành phố:

- Trên cùng: tiền, dân số, hài lòng, thu nhập ròng và nút tạm dừng.
- Dưới cùng: tab đường / nhà ở / kinh tế / dịch vụ / trang trí.
- Một khu vực gọn cho nhiệm vụ hiện tại; chạm để xem chi tiết.
- Khi xây: giá, trạng thái ô, xoay, xác nhận và hủy. Không trừ tiền ở bước xem trước.
- Khi chọn công trình: tên, cấp, cư dân hoặc công suất, thu/chi, tình trạng đường và dịch vụ.
- Lỗi save: thông báo dễ hiểu, giữ thành phố hiện tại và cho phép thử lại.

Điều khiển dự kiến:

| Thao tác | Hành vi |
|---|---|
| Kéo một ngón ở chế độ xem | Di chuyển camera |
| Chụm hai ngón | Zoom trong giới hạn |
| Nút xoay camera | Xoay từng góc để dễ thao tác; đánh giá gesture xoay sau |
| Chạm công trình | Mở thông tin |
| Chạm vị trí khi đang xây | Di chuyển bản xem trước |
| Nút xác nhận | Đặt công trình sau khi kiểm tra lại điều kiện |
| Kéo đường trong công cụ đường | Xem trước tuyến và tổng giá; xác nhận một lần |

UI nhận input trước gameplay; kéo camera, pinch, đóng popup hoặc chạm thanh công cụ không được vô tình xây nhà. Trạng thái xem/chọn/xây/kéo đường/tạm dừng phải được quản lý riêng. Bố trí theo safe area, thử iPhone nhỏ và iPhone có Dynamic Island; mục tiêu vùng chạm khoảng 44 pt hoặc lớn hơn sau khi quy đổi kích thước hiển thị.

## 6. Cấu trúc kỹ thuật đề xuất

Giữ Godot và tài nguyên hiện có. Tách dần trách nhiệm khỏi `builder.gd`, không viết lại toàn bộ trước khi có prototype.

```text
scenes/
  app.tscn                 # Điều hướng menu và phiên chơi
  main.tscn                # Thành phố 3D hiện có
  ui/                      # HUD, bảng xây, thông tin, cài đặt
scripts/
  city/                    # Dữ liệu thành phố, economy, population, services
  building/                # Lệnh xây/bán, validation, kết nối đường
  input/                   # Camera cảm ứng và trạng thái thao tác
  save/                    # Save/load, schema và migration
  ui/                      # Trình bày trạng thái và nhận thao tác
structures/                # Resource khai báo từng loại công trình
tests/                     # Test quy tắc và tình huống lỗi dữ liệu
scripts/build/             # Quy trình kiểm tra/export tự động
build/                     # Artifact sinh ra, không đưa vào Git
```

- `CityState`: dữ liệu runtime của thành phố; không phụ thuộc UI hoặc renderer.
- `EconomySystem`, `PopulationSystem`, `ServiceSystem`: tính toán bằng tick; có thể kiểm tra headless.
- `RoadNetwork`: cập nhật kết nối khi đường thay đổi, không duyệt lại mỗi frame.
- `BuildController`: kiểm tra → thay đổi trạng thái → phát sự kiện; chi tiền và đặt nhà thành một thao tác nhất quán.
- `GridMap`: thể hiện bản đồ; dùng dữ liệu thành phố làm nguồn chính.
- `Structure` Resource: bổ sung ID ổn định, tên, loại, giá, sức chứa, công suất, chi phí, điều kiện mở khóa và hình đại diện.
- `SaveService`: lưu bằng ID ổn định, không lấy thứ tự trong mảng công trình làm định danh lâu dài.
- UI nghe signal thay đổi tiền/dân số/nhiệm vụ; preview chỉ đổi model khi lựa chọn thay đổi.

Save mới đề xuất dùng JSON có `schema_version`, bản đồ, hướng công trình, tiền, dân số, nhiệm vụ, đất đã mở, cài đặt liên quan. Đọc và kiểm tra bản lưu vào trạng thái tạm trước khi thay thế thành phố. Ghi file tạm rồi thay file chính; giữ một bản dự phòng. Có quyết định rõ về chuyển đổi save `.res` cũ khi bước vào triển khai, không ghi đè âm thầm.

Autosave theo khoảng thời gian và sau các mốc quan trọng; xử lý app chuyển nền. Không dựa hoàn toàn vào tín hiệu đóng app vì iOS có thể kết thúc tiến trình mà không cho chạy thêm code. Tạm dừng mô phỏng khi app ở nền trong bản đầu.

## 7. Setup môi trường và build iOS

### Mốc setup bắt buộc

1. Xác định bản Godot 4.6.x dùng cho dự án; cài editor và export templates đúng cùng phiên bản. Khai báo trong project không chứng minh editor tương ứng đã có trên máy.
2. Import `project.godot`, chạy scene gốc, ghi log lỗi và chụp ảnh baseline. Kiểm tra MIT/CC0 và giữ thông báo giấy phép cần thiết.
3. Thiết lập Git nếu chưa có; giữ `.uid` và metadata `.import` cần thiết, bỏ cache `.godot/` và thư mục `build/`.
4. Sửa quy tắc ignore `export_presets.cfg`: đưa preset không chứa bí mật vào version control. Giữ credentials, chứng chỉ và khóa ký ở ngoài repo.
5. Thiết lập màn hình ngang, stretch và safe area; chốt hỗ trợ iPhone/iPad và phiên bản iOS tối thiểu dựa trên thiết bị mục tiêu.
6. So sánh renderer Mobile/Compatibility trên máy thật với cảnh đại diện; project đang khai báo Forward Plus. Chọn theo hình ảnh, FPS, nhiệt và phạm vi thiết bị, không đổi chỉ theo tên renderer.
7. Chọn Xcode và iOS SDK tương thích yêu cầu export lẫn yêu cầu App Store tại thời điểm gửi. Máy đang có Xcode, nhưng chưa kiểm tra SDK, signing hoặc tài khoản.
8. Tạo preset iOS, bundle identifier riêng, Team ID và cấu hình ký. Dùng signing development để chạy máy; cần tài khoản Apple Developer phù hợp cho TestFlight/App Store.
9. Export một bản nhỏ và cài iPhone ngay ở mốc setup. Không đợi xong gameplay mới phát hiện vấn đề export.

### Chuỗi build

```mermaid
flowchart LR
    A[Source và cấu hình] --> B[Import bằng Godot]
    B --> C[Kiểm tra script và test logic]
    C --> D[Export iOS từ Godot]
    D --> E[Project Xcode]
    E --> F[Build development lên iPhone]
    F --> G[Chơi thử và đo hiệu năng]
    G --> H[Archive bản release có ký]
    H --> I[Upload App Store Connect]
    I --> J[TestFlight]
    J --> K[Hoàn thiện hồ sơ và gửi App Review]
```

Godot 4.6 yêu cầu macOS và Xcode để export iOS. Trang hướng dẫn phiên bản này ghi Simulator chưa được hỗ trợ, nhưng bộ templates chính thức đã tải và kiểm tra checksum thực tế có thư viện iOS Simulator. Vì vậy quy trình triển khai sẽ kiểm tra cả build Simulator và thiết bị thật, ghi riêng kết quả compile và kết quả chạy. Export từ Godot mới là bước tạo đầu vào Xcode; không đồng nghĩa đã có bản phát hành được ký và kiểm thử.

Quy trình lặp:

| Loại bản | Khi tạo | Đầu ra |
|---|---|---|
| Development | Khi sửa gameplay/input | Chạy máy thật, có log để debug |
| Milestone | Khi hoàn thành một mốc | Build có mã phiên bản, ghi chú thay đổi và kết quả nghiệm thu |
| Release candidate | Đủ nội dung dự kiến 1.0 | Archive release được ký, phân phối TestFlight |
| Store release | Qua kiểm thử và hoàn thiện hồ sơ | Bản được gửi App Review; phát hành sau khi được duyệt |

Tự động hóa ban đầu: kiểm tra Godot version → import → test logic → export bằng preset iOS → kiểm tra Xcode build. Chỉ đưa ký và upload vào CI khi quy trình local ổn định và đã cấu hình chứng chỉ. Mỗi build ghi version, build number, revision nguồn, phiên bản Godot/Xcode và lỗi đã biết. Giữ source và save schema tương ứng để có thể tái tạo build.

Ví dụ lệnh export sau khi đã cài editor/templates, cấu hình preset tên `iOS` và chạy từ thư mục project. Đây là mẫu cho giai đoạn triển khai, chưa được chạy kiểm chứng trong phiên lập kế hoạch:

```sh
# Thay bằng đường dẫn Godot đã được chốt cho dự án.
GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"
"$GODOT_BIN" --version
"$GODOT_BIN" --headless --path . --editor --import
mkdir -p build/ios
"$GODOT_BIN" --headless --path . --export-release "iOS" build/ios/CityBuilder.zip
```

Sau export, mở project Xcode được tạo, chọn development team và thiết bị thật để chạy. Khi tạo bản phân phối, chọn đích archive phù hợp trong Xcode, Archive → Validate/Distribute → App Store Connect. Tên scheme và lệnh `xcodebuild` sẽ được ghi lại theo project thực tế ở P0; không điền trước tên chưa tồn tại. Thay đổi source Godot cần export lại để bản Xcode đóng gói dữ liệu mới.

## 8. Các mốc triển khai và điều kiện hoàn thành

Thứ tự phụ thuộc: **P0 → P1 → P2 → P3 → P4 → P5**. Mỗi mốc phải có bản chạy được; chưa gắn ngày cam kết vì chưa đo tốc độ triển khai, thiết bị và khối lượng asset.

| Mốc | Công việc | Điều kiện hoàn thành |
|---|---|---|
| **P0 — Nền tảng iOS** | Chốt toolchain, baseline, sửa 4 lỗi hiện có, preset iOS, input cảm ứng cơ bản | iPhone thật mở game, xây/xóa/xoay được, kéo camera không xây nhầm, đủ tiền mới xây; lưu/tải lỗi không xóa thành phố |
| **P1 — Vòng chơi đầu tiên** | Đường hoạt động, nhà, dân số, thuế, chi phí, điện/nước tổng hợp | Tạo được thành phố có dân và thu nhập; thiếu đường/dịch vụ có lý do rõ; save/load giữ đúng trạng thái |
| **P2 — Bản demo có hướng dẫn** | Menu, HUD, danh mục xây, thông tin công trình, nhiệm vụ đầu, park/happiness | Người mới hoàn thành một vòng đến mốc 200 dân mà không cần hướng dẫn miệng; toàn bộ tính năng demo chạy trên iPhone |
| **P3 — Nội dung và tiến trình** | Mở đất, cấp công trình, thêm nhiệm vụ, mô hình dịch vụ, cân bằng kinh tế | Có mục tiêu tiếp theo sau tutorial; không bế tắc tiền không thể phục hồi; giá/công suất/thu nhập nhất quán |
| **P4 — Ổn định và beta** | Save version, backup, tối ưu, tiếng Việt, âm thanh/cài đặt, kiểm thử thiết bị, hồ sơ bản thử | Qua bộ nghiệm thu, release build chạy trên thiết bị mục tiêu; phân phối được qua TestFlight khi signing/tài khoản sẵn sàng |
| **P5 — Bản 1.0** | Sửa lỗi beta, chốt nội dung, icon/screenshot/mô tả, privacy và khai báo store, gửi review | Bản ký hợp lệ, hồ sơ đầy đủ, không còn lỗi chặn chơi hoặc mất dữ liệu; phát hành sau khi Apple duyệt |

Sau P2 đánh giá: người chơi có hiểu mục tiêu, có muốn mở rộng thêm, kinh tế có tạo quyết định thú vị, điều khiển có dễ dùng không. Nếu vòng chơi chưa tốt thì chỉnh trước khi tăng số lượng công trình.

## 9. Flow làm việc cho mỗi tính năng

```mermaid
flowchart TD
    A[Viết hành vi và điều kiện nghiệm thu] --> B[Chọn mốc và tách task nhỏ]
    B --> C[Chỉnh dữ liệu và logic]
    C --> D[Kết nối scene, UI và thao tác]
    D --> E[Test quy tắc có rủi ro]
    E --> F[Chạy trong editor]
    F --> G[Export và chơi trên iPhone]
    G --> H{Đạt nghiệm thu?}
    H -->|Chưa| C
    H -->|Đạt| I[Ghi kết quả, commit, cập nhật mốc]
```

Ví dụ task “xây nhà”: định nghĩa giá và sức chứa → kiểm tra ô/tiền/mở khóa → xác nhận một lần → trừ đúng tiền → cập nhật dân số tiềm năng → hiển thị trạng thái → lưu lại → khởi động lại kiểm tra. Không xem task xong chỉ vì model đã xuất hiện.

Task đầu tiên khi bắt đầu triển khai: P0, lấy bản xuất iOS hiện trạng chạy trên một iPhone làm baseline, sau đó sửa lỗi và bổ sung thao tác cảm ứng. Mỗi task ghi file thay đổi, kết quả kiểm tra, build thử và việc còn thiếu.

Checklist P0 để nhận việc cụ thể:

- [ ] Ghi Godot/Xcode version, thiết bị iPhone và iOS dùng làm baseline.
- [ ] Import/chạy scene gốc; lưu kết quả và lỗi nếu có.
- [ ] Thiết lập version control và chính sách preset/credentials.
- [ ] Export iOS đầu tiên; xác nhận chạy được trên iPhone.
- [ ] Sửa preview, kiểm tra tiền, tải save an toàn và tốc độ camera.
- [ ] Thêm trạng thái input cảm ứng, pan/pinch và xác nhận/hủy xây.
- [ ] Kiểm tra lại build trên thiết bị; ghi quyết định renderer và kết quả nghiệm thu P0.

## 10. Kiểm thử và nghiệm thu phát hành

**Test logic ưu tiên:** đủ/thiếu tiền; đặt trùng; bán hoàn tiền; kết nối và ngắt đường; công suất điện/nước; tick thu/chi; mốc mở khóa; đọc save thiếu/hỏng/sai phiên bản; khôi phục backup. Dùng test độc lập với renderer cho các quy tắc này; kiểm tra giao diện và thao tác bằng chơi trên thiết bị.

**Tình huống trên iPhone:** bắt đầu mới, tiếp tục, xác nhận/hủy xây, kéo đường nhiều ô, thao tác hai ngón, popup, app xuống nền rồi mở lại, tắt và khởi động lại, lưu khi bộ nhớ máy gặp lỗi ghi, thay đổi âm thanh, cài bản cập nhật lên bản có save cũ.

Ma trận thiết bị phải ghi rõ model và iOS thực tế. Ít nhất có một iPhone nhỏ/đời thấp nằm trong phạm vi hỗ trợ và một iPhone có safe area dạng tai thỏ/Dynamic Island. Nếu hỗ trợ iPad, thêm bố cục và kiểm thử iPad trước khi khai báo hỗ trợ trên store.

Mục tiêu hiệu năng đề xuất: giữ ổn định tối thiểu 30 FPS trên thiết bị thấp nhất được chốt, khi dựng cảnh 500 ô có công trình; chơi liên tục 20–30 phút để theo dõi nhiệt, bộ nhớ và tụt FPS. Đây là tiêu chí dự kiến, chưa phải kết quả đo hiện tại. Chốt ngân sách RAM/kích thước tải sau P0 bằng số đo thật.

Bản 1.0 đạt yêu cầu khi:

- Người chơi có thể bắt đầu, phát triển, lưu và tiếp tục thành phố.
- Các thao tác xây/bán không làm sai tiền, trạng thái hoặc dữ liệu lưu.
- Thành phố hoạt động đúng quy tắc đã công bố; có cách phục hồi khi thiếu tiền/dịch vụ.
- Không còn lỗi crash, mất save hoặc chặn vòng chơi trong các ca nghiệm thu.
- Bản export có đầy đủ model, âm thanh và dữ liệu; kiểm tra đường dẫn resource tải động.
- Bản release được kiểm tra bằng TestFlight; ghi rõ thiết bị, thời lượng và lỗi tồn đọng.
- Icon, ảnh chụp, mô tả, age rating, privacy policy/App Privacy, giấy phép và hỗ trợ người dùng phản ánh đúng hành vi game và SDK thực tế.
- Kiểm tra yêu cầu SDK, signing, privacy manifest và store đang áp dụng tại ngày nộp. Nếu về sau thêm quảng cáo/IAP, lập task tích hợp và khai báo riêng.

## 11. Phần cần chốt trước khi đóng phạm vi 1.0

Đã chốt iOS trước. Các quyết định còn mở: tên và bối cảnh thành phố; xác nhận landscape; model iPhone/iOS thấp nhất; có hỗ trợ iPad hay không; ngân sách tạo model mới; ngôn ngữ; hình thức thu phí và lịch ra mắt. Chưa có các quyết định này vẫn có thể triển khai phần setup và prototype chung; chưa cam kết ngày phát hành hoặc cấu hình store.

## 12. Nguồn đối chiếu

- EA: [SimCity BuildIt — tính năng và nền tảng](https://www.ea.com/games/simcity/simcity-buildit).
- Codebrew Games: [Pocket City 2 — gameplay, nhiệm vụ và mô phỏng](https://pocketcitygame.com/).
- blueflower: [TheoTown — hạ tầng, quy hoạch, địa hình và plugin](https://www.theotown.com/).
- Playrix: [Township — xây thị trấn, thu hoạch và giao thương](https://playrix.com/games/township); [trang iOS](https://apps.apple.com/us/app/township/id781424368).
- Steam/nhà phát hành: [Cities: Skylines II — mô phỏng và nền tảng Windows](https://store.steampowered.com/app/949230/Cities_Skylines_II/).
- Godot 4.6: [export templates, presets và command line](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_projects.html); [export iOS, Xcode và giới hạn simulator](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_ios.html).
- Dữ liệu project: `README.md`, `project.godot`, `scenes/main.tscn`, `scripts/*.gd`, `structures/*.tres`, `.gitignore`.

Các nguồn game xác nhận đặc điểm sản phẩm; chúng không xác nhận chi phí, thời gian hoặc khả năng hoàn thành của project này. Kế hoạch kỹ thuật và phạm vi MVP ở trên là đề xuất từ việc khảo sát source hiện tại.
