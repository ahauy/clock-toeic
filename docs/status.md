# Bàn giao bản thử 0.1 · 23/12/2026

[Xcode project](../ClockTOEIC.xcodeproj) · [Quy trình ký](delivery.md) · [QA](qa.md) · [Biên bản máy thật](device-run.md)

## Tình trạng theo mốc

| Mốc | Đã triển khai | Cần nghiệm thu |
|---|---|---|
| M0 | AlarmKit, hai App Intent, lịch chính, lịch nhắc và lịch hết giờ, log cục bộ | Đo trên iPhone đã khóa, dùng phím vật lý, bật Silent và Focus |
| M1 | SwiftUI, SwiftData, lịch một lần, bật/tắt, sửa, xóa, đối chiếu ID | Đóng cưỡng bức, đổi múi giờ, thu hồi quyền và kiểm tra lại |
| M2 | Kho JSON, hình, audio, nhập từ Tệp, kiểm tra và nâng cấp theo phiên bản, ghép nhóm đúng N | Nhập [bộ mẫu 7 Part](../Samples/SevenParts) bằng Tệp trên iPhone |
| M3 | Hàng chờ câu sai, hết giờ, gia hạn, khôi phục tiến độ và phát audio | Đo thời điểm chuông hết giờ, ngắt audio bởi cuộc gọi và tai nghe |
| M4 | Hai tab, làm thử, giao diện toàn màn hình, thông báo lỗi, kiểm thử tự động | Kiểm tra VoiceOver, cỡ chữ lớn, luồng khẩn cấp trên máy thật |
| M5 | Đã ký và cài bản Release trên iPhone 11 Pro | Thử khi tháo cáp, ký lại và chạy qua nhiều buổi sáng |

## Kiểm tra ngày 23/12/2026

Sau khi đổi [giao diện](ux.md) và thêm viết giờ, 27 kiểm thử macOS, 35 kiểm thử Swift Testing trên iOS và 3 ca XCUITest trên máy ảo đều đạt. Kiểm thử giao diện vẽ bốn nét dọc, xác nhận kết quả 11:11 và quay lại trình đặt giờ. Cần thử thêm nhiều kiểu chữ viết tay trên iPhone.

- Xcode 26.6 ký bằng Personal Team. `devicectl` xác nhận Clock TOEIC 0.1.0 (1) trên iPhone 11 Pro, iOS 26.2.1. Hồ sơ ký khớp máy và ứng dụng, hết hạn lúc 10:33 ngày 30/12/2026 (giờ Việt Nam). Xem [lệnh cài lại](delivery.md#ký-lại-và-khôi-phục).
- Đã cài đè bản giao diện mới và xác nhận ứng dụng chạy trên iPhone 11 Pro. Chưa kiểm chứng báo thức thật.
- Trước khi đổi giao diện, macOS đạt 25 kiểm thử. Trên trình mô phỏng iOS 26.5, 33 kiểm thử Swift Testing và 2 ca XCUITest đạt. Ca mới kiểm tra khôi phục lịch nhắc, tiến độ sau khi hết giờ, gia hạn và bỏ qua sự kiện Dừng cũ.

## Kiểm tra ngày 21/12/2026

| Hạng mục | Bằng chứng |
|---|---|
| Logic trên macOS | `swift test` đạt 24 kiểm thử trong hai suite BankTests và WakeTests. Bao gồm kiểm tra cả hai bộ dữ liệu thật và khôi phục SwiftData trong bộ nhớ |
| iPhone | `xcodebuild` Release, generic iOS, CODE_SIGNING_ALLOWED=NO thành công. Info.plist có NSAlarmKitUsageDescription, iOS tối thiểu 26.2 và UIDeviceFamily chỉ gồm iPhone. Chưa ký nên bản build này chưa thể cài lên iPhone |
| Trình mô phỏng | iPhone 16e, iOS 26.5. Sau lỗi Data Migration Failed khi khởi động lần đầu, đã khởi động nguội, mở app và chạy thành công `build-for-testing` + `test-without-building`. 32 kiểm thử Swift Testing trong 4 suite và 2 ca XCUITest đạt. [Ảnh màn hình thực tế](home-simulator.png) |
| Thiết bị kiểm thử | Đã ghép đôi iPhone 11 Pro iOS 26.2.1. Lần kiểm tra cuối đã bật Developer Mode và dịch vụ phát triển khả dụng. Máy Mac chưa có chứng chỉ Apple Development hợp lệ. Chưa chạy phiên thực tế trên iPhone |

Các kiểm thử trên Mac và iOS có phần trùng nhau. Hai ca giao diện kiểm tra đổi số câu và thời lượng gợi ý, chuyển sang Kho câu hỏi, mở bài thử, trả lời và thoát có xác nhận. Kiểm thử bộ điều phối dùng lịch giả để mô phỏng lỗi cấp quyền, đặt lại và sự kiện trả muộn. Chưa đo độ trễ AlarmKit bằng chuông thật. Kết quả tự động độc lập với 21 kịch bản nghiệm thu trong [qa.md](qa.md).

## Các mặc định đang thử

- Mỗi lịch reo một lần. Chỉnh giờ theo giờ địa phương lúc lưu. Khi đi qua múi giờ khác, kiểm tra và đặt lại lịch.
- Mỗi câu được gợi ý 30 giây. Người dùng chỉnh tổng thời gian. Lần đầu mở bài bắt đầu đếm. Chỉ bấm gia hạn mới cấp thêm một khoảng bằng thời lượng ban đầu.
- Nếu dừng lượt nhắc thứ 10 trước khi vào bài, phiên được đánh dấu bỏ lỡ. Hủy trong khi làm không tính là hoàn thành. Hệ điều hành vẫn cho phép dừng âm thanh độc lập.
- Bản thử chặn đặt nếu không đủ câu, không chuyển sang chuông thông thường. Nếu kho thay đổi khiến không tạo được đề khi mở bài, hủy phiên và thông báo. Khi hai lịch gần nhau, chỉ một bài được trình bày. Tránh đặt chồng lịch khi sử dụng thử.
- Ứng dụng chỉ biết thời điểm nhận intent. Chưa đo độ trễ giữa nhấn Dừng và lúc hệ thống chạy intent. Không có cam kết 30 giây tuyệt đối. Khi iOS không chuyển sự kiện hoặc việc đăng ký thất bại, có thể mất lượt nhắc.
- Thư viện có sẵn 15 câu Part 5. Bộ 7 Part do dự án tự soạn dành riêng cho thử nghiệm. Các tệp nghe tổng hợp trên máy Mac, không phải đề thi chính thức.

## Chạy M5

1. Dùng báo thức độc lập dự phòng. Vào Xcode → Settings → Accounts, thêm Apple Account, chọn Personal Team ở target ClockTOEIC. Giữ bundle ID nhất quán sau lần cài đầu. Chỉ đổi nếu Xcode báo trùng định danh.
2. Ghép đôi, bật Developer Mode và xác nhận trên iPhone. Chọn iPhone trong Xcode, Run. Thử mở ứng dụng sau khi tháo cáp.
3. Xác nhận có 15 câu. Chạy Thử 5 câu, cố ý sai một câu. Sau khi vượt qua, lưu báo thức thật cách hiện tại vài phút. Khi hệ thống yêu cầu, cấp quyền báo thức.
4. Khóa máy. Ghi giờ reo và thời điểm dừng, đo nhắc theo A02–A04. Bấm Làm bài, kiểm tra không bị chuông cũ cắt ngang. Để quá thời gian, gia hạn và hoàn thành. Kiểm tra không còn lượt reo thừa.
5. Ghi vào bản sao biên bản. Thử sau khi khởi động lại, khi mất mạng và sau khi ký lại. Kiểm tra thời hạn profile trước ngày thứ 7. Chỉ nghiệm thu M5 sau khi chạy đủ các tình huống bắt buộc.

Xem log trong Console theo subsystem vn.clocktoeic.personal.wake và category wake. Đối chiếu giờ thực tế trên đồng hồ riêng với giờ app yêu cầu. Không gửi log chứa thông tin cá nhân.
