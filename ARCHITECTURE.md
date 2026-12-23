# Kiến trúc iOS

[Trang đầu](README.md) · [Vòng đời phiên](docs/alarm.md) · [Quyết định](docs/decisions.md)

## Bối cảnh và ranh giới

Một ứng dụng SwiftUI chạy trên iPhone. Người dùng chọn dữ liệu trong Tệp và tương tác với chuông trên màn hình khóa. iOS quản lý báo thức. Chỉ ứng dụng chấm câu trả lời. Bản đồ dưới đây dùng tên vai trò theo thiết kế. Xem bảng đối chiếu với mã thực tế ngay bên dưới.

```mermaid
flowchart LR
    User[Người dùng] --> UI[SwiftUI]
    User --> Lock[Màn hình khóa]
    Lock --> Intent[App Intents]
    UI --> Coordinator[WakeCoordinator]
    Intent --> Coordinator
    Coordinator --> Engine[ChallengeEngine]
    Coordinator --> Gateway[AlarmGateway]
    Gateway --> Kit[AlarmKit]
    Kit --> Lock
    Coordinator --> Store[(SwiftData)]
    Files[Tệp] --> Import[ContentImporter]
    Import --> Bank[(Application Support)]
    Import --> Store
    Bank --> Engine
    Bank --> Audio[AVFoundation]
    UI --> Audio
```

## Mã nguồn hiện tại

| Thư mục | Điểm vào và trách nhiệm |
|---|---|
| [App](ClockTOEIC/App) | ClockTOEICApp và ChallengeScreen hiển thị giao diện. WakeStore điều phối trên MainActor. AlarmBridge triển khai WakeScheduler và hai LiveActivityIntent |
| [Core](ClockTOEIC/Core) | WakeSession giữ trạng thái, thứ tự chờ, thời hạn và ID báo. SessionStorage lưu một bản ghi SwiftData có payload Codable cho mỗi phiên |
| [Bank](ClockTOEIC/Bank) | BankValidator kiểm tra đầu vào, BankEngine chọn tổ hợp nhóm đúng N |
| [Library](ClockTOEIC/Library) | LibraryImporter kiểm tra media. LibraryStore giữ chỉ mục JSON và thư mục phiên bản trong Application Support |
| [Resources](ClockTOEIC/Resources) | Bộ câu hỏi cài sẵn và biểu tượng ứng dụng |

Bản thử dùng ID đăng ký mới cho từng lượt để loại bỏ kết quả trả muộn và dùng turn để chống nộp trùng. Các mục AlarmRule, AlarmRegistration và ChallengeSnapshot trong thiết kế dưới đây được gộp trong WakeSession. Không có bảng ProcessedEvent riêng. Khi khởi động lại, ứng dụng so ID hệ thống với bản ghi đã lưu. Việc nhắc lại còn phụ thuộc vào khả năng chạy intent trên thiết bị khóa. Không có đồng hồ nền riêng.

## Phân chia vai trò trong thiết kế

| Vùng | Trách nhiệm | Phụ thuộc được phép |
|---|---|---|
| App | Điểm vào ClockTOEICApp, điều hướng, ghép phụ thuộc, đồng bộ khi mở lại | Các thành phần bên dưới |
| Features/Alarms, Editor, Challenge, Library | SwiftUI, trạng thái hiển thị, Dynamic Type. Gửi lệnh từ UI | Coordinator, dữ liệu hiển thị, Audio |
| Domain | WakeSession, ChallengeEngine, bộ chọn đề, quy tắc chuyển trạng thái thuần Swift | Đồng hồ và bộ sinh số ngẫu nhiên truyền vào |
| Application | WakeCoordinator tuần tự hóa lệnh từ màn hình, intent và khôi phục | Domain và các giao diện lưu trữ, lập lịch |
| Infrastructure/Alarms | AlarmManager, StopIntent, OpenChallengeIntent, xin quyền, xử lý lỗi và đối soát | AlarmKit, AppIntents |
| Infrastructure/Storage | SessionRepository, ContentImporter, tra ngữ liệu theo phiên bản | SwiftData, FileManager, Codable |
| Infrastructure/Audio | Phát tệp máy, xử lý ngắt audio và thay đổi đầu ra | AVFoundation |
| Tests, UITests | Đồng hồ giả, lịch giả, kho mẫu, kiểm thử tương tác | Swift Testing, XCTest |

Khởi đầu bằng một app target và hai test target. Không cần widget, App Group hay Live Activity tùy biến cho thiết kế đặt lịch một lần. Nếu thêm tiến trình lưu dữ liệu riêng, phải đánh giá lại đồng bộ và quyền chia sẻ.

## Dữ liệu bền

| Bản ghi | Trường tối thiểu | Ràng buộc |
|---|---|---|
| AlarmRule | ruleID, giờ địa phương, múi giờ, N, X, enabled | N thuộc 5/10/15, X nguyên dương |
| WakeSession | sessionID, ruleID, scheduledAt, N, X, phase, revision, retries, stoppedAt, openedAt, deadlineAt | Một phiên cho mỗi cặp ruleID và lần reo, snapshot cấu hình để sửa lịch không đổi bài |
| AlarmRegistration | alarmID, sessionID, purpose, ordinal, targetAt, status | ID riêng cho main, retry hoặc deadline. Ghi cả ý định hủy chưa hoàn tất |
| ChallengeSnapshot | sessionID, orderedKeys, pendingKeys, correctKeys, packVersions | Lưu kết quả rút thực tế, không rút lại sau khi ứng dụng bị đóng |
| ContentPack | packID, version, relativeRoot, importedAt, active | Giữ bản cũ trong khi phiên còn tham chiếu |
| ProcessedEvent | eventKey, sessionID, revision | Khử trùng sự kiện. Khóa theo ID báo + loại hành động, hoặc mã lần hiển thị câu |

Dùng SwiftData cục bộ, cấu hình CloudKit tắt. Nội dung JSON và media đặt trong Application Support/ContentPacks theo bộ và phiên bản. Chỉ lưu đường dẫn tương đối. Không lưu bản sao câu hỏi trong log. Không cần định danh người dùng hay quyền microphone. Phân biệt tắt đồng bộ của app với chính sách sao lưu của thiết bị. Người dùng giữ bộ nguồn riêng trước khi cài lại.

## Điểm vào và tính nhất quán

1. Khi lưu báo thức, kiểm tra quyền, khả năng tạo đủ N câu và thời điểm hợp lệ. Ghi kế hoạch trước, gọi AlarmKit rồi xác nhận ID. Hiển thị đã đặt chỉ sau khi thành công.
2. Khi người dùng bấm Dừng, intent chuyển ID và thời điểm sự kiện tới coordinator. Khi bấm Làm bài hoặc mở app, định tuyến đến đúng phiên và áp dụng [quy tắc thời gian](docs/alarm.md).
3. Sau mỗi câu, ghi hàng đợi và tiến độ trong cùng lần lưu. UI đọc trạng thái mới. Không lấy số câu hỏi đã hiển thị làm số câu đúng.
4. Khi vào foreground, đọc lịch qua AlarmManager.alarms và theo dõi alarmUpdates khi chạy. So khớp theo ID với kế hoạch bền. Thiếu báo trên hệ thống không đủ để suy ra đã hoàn thành hoặc đã bấm Dừng.

Thực thi chuyển trạng thái theo một luồng tuần tự. Actor có thể nhận sự kiện khác trong lúc await. Sau mỗi lời gọi hệ thống, so revision với bản hiện hành, hủy ID vừa tạo nếu lệnh đã lỗi thời. Nếu intent và UI chạy ở hai tiến trình, actor riêng lẻ không bảo đảm loại trừ. M0 phải xác nhận môi trường thực thi và tính khả dụng kho khi khóa máy. Không hạ mức bảo vệ dữ liệu để né lỗi.

## Thay đổi phiên bản

Version hóa model SwiftData độc lập với phiên bản gói câu hỏi. Trước khi đổi schema lưu trữ, thử nâng cấp từ dữ liệu có phiên đang chờ, đối soát ID và kiểm tra lại âm thanh. Khi di trú lỗi, bảo toàn kho cũ, hiển thị hướng phục hồi và kiểm tra lịch hệ thống trước khi đặt mới.
