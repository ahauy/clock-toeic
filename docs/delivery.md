# Lộ trình phát triển và vận hành cá nhân

[Trang đầu](../README.md) · [QA](qa.md) · [Biên bản](device-run.md)

## Kế hoạch theo mốc

| Mốc | Sản phẩm cần làm | Điều kiện chuyển tiếp |
|---|---|---|
| M0 · Kiểm chứng iOS | App thử chỉ có nút đặt, Dừng, Làm bài, lịch hết giờ và nhật ký ID. Chưa cần đề thật | Thử A01–A05, phần đặt lịch A06–A07, A09–A10 và O01. Ghi sai lệch và chốt cách xử lý nếu R03 không đạt |
| M1 · Nền tảng | Tạo cấu hình báo, mô hình phiên, kho lưu, đồng hồ giả, kiểm tra quyền | Lưu và khôi phục không nhân lịch. Xác nhận P1–P6 ảnh hưởng bản đầu |
| M2 · Ngân hàng | Nhập JSON theo phiên bản, kiểm tra tệp và chọn đúng N | D01–D04, Q01, Q04 đạt. Có bộ thử thật cho từng Part |
| M3 · Thử thách | Máy trạng thái, chấm, gia hạn, âm thanh và phục hồi | Q02–Q03, A06–A08 đạt, không mất câu đúng khi đóng app |
| M4 · Tích hợp | SwiftUI, điều hướng từ intent, thông báo lỗi, hỗ trợ tiếp cận | Chạy lại toàn bộ QA với bản dựng tích hợp, U01–U02 đạt |
| M5 · Dùng thử cá nhân | Ký lại, thử qua nhiều buổi sáng với chuông độc lập dự phòng | Lưu biên bản, không còn lỗi chặn sử dụng, biết cách phục hồi |

Thứ tự trên ưu tiên kiểm chứng rủi ro. Xem [trạng thái triển khai và bằng chứng](status.md). Hướng dẫn tạo mới bên dưới chỉ dành cho trường hợp dựng lại. Dự án hiện có thể mở trực tiếp từ ClockTOEIC.xcodeproj.

## Thiết lập khi bắt đầu M0

1. Máy Mac đã báo Xcode 26.6, iPhoneOS SDK 26.5 lúc soạn tài liệu. Xác nhận lại bằng hai lệnh bên dưới. SDK dùng để biên dịch và iOS đang chạy trên máy là hai phiên bản riêng.
2. Tạo dự án iOS App, SwiftUI, Swift. Đề xuất tên ClockTOEIC, deployment target 26.2 và bundle ID duy nhất, ổn định. Chọn Swift Testing cho logic và XCTest cho UI. Chưa cần bên thứ ba.
3. Trong Xcode → Settings → Accounts, thêm Apple Account. Ở Signing & Capabilities bật Automatically manage signing và chọn Personal Team. Ghép nối iPhone, bật Developer Mode theo [hướng dẫn Apple](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device), chọn đúng thiết bị và chạy.
4. Thêm NSAlarmKitUsageDescription vào cấu hình Info của app. Nội dung đề xuất “Ứng dụng dùng báo thức để đánh thức bạn và nhắc lại khi thử thách chưa hoàn thành.” Xin quyền khi người dùng lưu lần đầu. Xử lý chưa quyết định, từ chối và đã cấp.
5. Thử báo một lần với AlarmManager, Alert có nút phụ tùy chỉnh và intent. Đối chiếu [ví dụ Apple](https://developer.apple.com/documentation/alarmkit/scheduling-an-alarm-with-alarmkit). Không thiết kế dựa vào stopButton đã bị đánh dấu deprecated.
6. Chạy thử khi tháo cáp, không gắn debugger. Ghi iOS thực tế, cấu hình quyền, ID, thời điểm và kết quả. Kiểm tra lịch sau mỗi lượt và dọn lịch thử.

```bash
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
```

## Build và test sau khi có dự án

Với tên project và scheme đề xuất, chạy các lệnh sau tại thư mục gốc. Thay SIMULATOR_UDID bằng ID simulator có sẵn. Nếu đổi tên, cập nhật lệnh tại đây. Simulator chỉ phục vụ logic và UI, không thay thế bài thử chuông thật.

```bash
xcodebuild -list -project ClockTOEIC.xcodeproj
xcrun simctl list devices available
xcodebuild test -project ClockTOEIC.xcodeproj -scheme ClockTOEIC -destination 'platform=iOS Simulator,id=SIMULATOR_UDID'
```

Trên iPhone chọn đích thực trong Xcode, Product → Run để cài và Product → Test cho test target hỗ trợ máy thật. Kiểm tra lỗi bằng nhật ký cục bộ theo sessionID rút gọn, loại sự kiện, thời gian, trạng thái trước/sau, loại lịch và lỗi hệ thống. Không ghi nội dung bài, đường dẫn cá nhân hoặc thông tin đăng nhập.

## Ký lại và khôi phục

Sau khi đăng nhập Xcode → Settings → Apple Accounts, mở khóa iPhone và giữ cáp kết nối. Tại thư mục gốc, thay hai tham số bằng Team ID gồm 10 ký tự và Identifier của iPhone trong Xcode → Window → Devices and Simulators. Script nhận UDID gồm 8 ký tự hex, một dấu gạch ngang và 16 ký tự hex.

```bash
bash scripts/install-iphone.sh TEAM_ID IPHONE_UDID
```

Lệnh cho phép Xcode đăng ký thiết bị và cập nhật hồ sơ ký, dựng bản Release, kiểm tra chữ ký, cài đè rồi mở ứng dụng. Team ID chỉ áp dụng cho lần chạy này. Nếu bước mở thất bại sau khi đã cài, kiểm tra thông báo trên iPhone và thử mở Clock TOEIC trực tiếp.

[Apple xác nhận](https://developer.apple.com/help/account/basics/about-your-developer-account) provisioning profile của Personal Team hết hạn sau 7 ngày kể từ khi cấp. Offline là thuộc tính của ứng dụng sau cài đặt. Xcode có thể cần mạng khi cấp lại profile.

- Ghi ngày hết hạn sau mỗi lần cấp. Đề xuất kiểm tra từ ngày thứ 6. Không mặc định chạy lại sẽ luôn tạo profile có hạn mới.
- Giữ cùng bundle ID và Team. Sao lưu bộ nguồn trước khi cài. Cài đè từ Xcode, xác minh mở app khi tháo cáp, kho còn đủ câu, quyền hợp lệ, lịch tiếp theo đúng và một chuông thử hoạt động.
- Nếu app không mở, dùng Đồng hồ hệ thống cho lịch cần thiết. Kiểm tra signing, ngày hết hạn, Developer Mode và kết nối. Không xóa app để thử khi chưa sao lưu. Nếu phải cài mới, nhập lại bộ, tạo lại lịch và thử nhắc.
- Nếu lỗi lịch, kiểm tra quyền và thời gian hệ thống, so sánh ID đã lưu với AlarmManager. Hủy có chọn lọc các lịch mồ côi của chính ứng dụng. Kiểm tra lại trước khi bật lịch thật.
- Nếu bản mới lỗi, dùng bản nguồn ổn định với cùng định danh sau khi xác nhận tương thích dữ liệu. Không tự hạ phiên bản cơ sở dữ liệu. Ghi lại bản dựng, thiết bị, tình huống và cách tái hiện.
