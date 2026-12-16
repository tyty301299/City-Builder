# Agent City-Builder

Agent `city-builder` phụ trách triển khai và kiểm chứng game theo plan hiện hành. Cấu hình của repo ở [`.codex/agents/city-builder.toml`](../.codex/agents/city-builder.toml); hướng dẫn trỏ tới báo cáo hiện tại thay vì đóng cứng version hoặc số test.

## Dùng trong Codex

Mở repo City-Builder trong một phiên Codex mới rồi giao việc:

> Dùng agent city-builder tiếp tục game theo plan, ưu tiên test trên iOS Simulator. Đọc trạng thái mới nhất, chọn phần việc còn mở, triển khai và kiểm tra trên bản build mới nhất rồi báo cáo kết quả.

Hoặc giao phạm vi cụ thể:

> Dùng agent city-builder kiểm tra vòng đầu Chiến dịch, sửa lỗi tái hiện được và kiểm chứng lưu/mở lại bằng dữ liệu thử riêng.

> Dùng agent city-builder phân tích hiệu năng cảnh đông nhà. Đo baseline, tìm bottleneck và chỉ tối ưu khi có bằng chứng.

Agent tùy chỉnh được Codex gọi theo tên qua yêu cầu trong chat. Đây là cấu hình cho agent được giao việc, không phải dịch vụ tự chạy hoặc lịch nền. Nếu phiên hiện tại chưa thấy tên mới, mở phiên mới trong repo. Cấu hình không chọn model riêng; model, reasoning và quyền thực thi kế thừa phiên cha. [Cơ chế custom agents của Codex](https://learn.chatgpt.com/docs/agent-configuration/subagents?surface=cli).

## Cách agent làm việc

1. Đọc `git status`, báo cáo triển khai mới nhất, roadmap A–F và mục QA còn mở; phân biệt đề xuất với phạm vi đã giao.
2. Chọn việc cụ thể, nêu kết quả cần đạt, tái hiện lỗi nếu có rồi sửa đúng luồng thật. Giữ Godot 4.6 và dữ liệu người chơi.
3. Dùng skill phù hợp: GDScript/UI/3D/test và ba skill bổ sung `godot-mobile-performance`, `city-builder-balance-playtest`, `godot-ios-release`.
4. Chạy kiểm tra cần thiết, quan sát UI hoặc audit artifact khi liên quan; cập nhật trạng thái và bàn giao đường dẫn/bản build/commit thực tế.

Mục tiêu hiện tại được lấy từ [trạng thái triển khai](IMPLEMENTATION_STATUS.md) và [mốc F](QA_STAGE_F.md). Agent không mặc định rằng mọi hạng mục trong bảng nghiên cứu đã được chốt để làm.

## Ưu tiên hiện tại: iOS Simulator

Theo yêu cầu của anh, agent dùng iOS Simulator làm đích kiểm tra tương tác mặc định khi tiếp tục plan. Test headless hỗ trợ bắt lỗi logic; Mac/Android dùng bổ sung theo nhiệm vụ. Không cần chờ thông tin ký Apple để kiểm tra bản Simulator chưa ký.

Agent kiểm tra runtime/kiến trúc phù hợp, cập nhật bản app khớp source rồi thử menu, đúng ô lưu QA, xây/hủy, dịch vụ, camera, bố cục và save/resume theo phạm vi thay đổi. Giữ dữ liệu khi cài cập nhật; không erase/reset/uninstall để thay cho xử lý lỗi. Thao tác hoặc multitouch không thực hiện được phải ghi là chưa kiểm chứng.

Kiểm tra môi trường ngày 16/12/2026: có các iPhone Simulator trên iOS 26.5, đều đang Shutdown tại thời điểm kiểm tra; app Simulator hiện có là **0.4.10/build 14**, bundle `com.example.citybuilder`. Đây là kiểm tra sẵn sàng môi trường, chưa phải phiên test gameplay mới. Mỗi lượt chạy cần đọc lại trạng thái thay vì dùng cứng UUID hoặc phiên bản này.

FPS/RAM/nhiệt và touch trên điện thoại thật vẫn là bước nghiệm thu trước phát hành; kết quả Simulator được ghi riêng.

## Điều kiện còn phụ thuộc môi trường

Kết quả đo điện thoại cần phần cứng thật; chơi thử người mới cần người tham gia; ký/phát hành iOS cần danh tính Apple do chủ dự án chọn. Agent có thể hoàn thiện phần preflight độc lập và ghi rõ blocker, không tự đánh dấu các phần này đã qua. Yêu cầu làm code không tự bao gồm upload store hoặc gửi lời mời tester.

Ba skill cá nhân đã cài nằm dưới `~/.codex/skills/`. Khi mang repo sang máy khác, cài các skill cần dùng hoặc dùng quy trình sẵn có trong repo, đồng thời báo skill nào thiếu; không coi cấu hình agent là đã kèm toàn bộ toolchain/skill.

## Kiểm tra cấu hình

Đã parse TOML, kiểm tra các trường bắt buộc và đường dẫn tài liệu/ba skill cá nhân. Lệnh `codex debug prompt-input` trên Codex CLI 0.174.0 đã nhận tên và mô tả của agent trong context. Đây là kiểm tra nạp cấu hình, chưa chạy một nhiệm vụ phát triển bằng agent mới. Không có thay đổi gameplay hoặc version game trong lượt tạo agent.
