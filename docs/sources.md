# Căn cứ thiết kế

[Trang đầu](../README.md) · Tra cứu ngày 21/12/2026. Các đường dẫn dưới đây dùng khi cần kiểm tra lại sau khi nâng iOS hoặc Xcode.

## Cách tổ chức tài liệu

| Nguồn | Cách áp dụng |
|---|---|
| [Diátaxis](https://diataxis.fr/start-here/) | Tách hướng dẫn thao tác, tra cứu dữ liệu và giải thích thiết kế |
| [arc42](https://arc42.org/overview/) | Mục tiêu, ràng buộc, thành phần, luồng chạy, rủi ro và chất lượng |
| [C4 Model](https://c4model.com/diagrams.html) | Chọn mức mô tả bối cảnh và thành phần phù hợp ứng dụng một thiết bị |
| [MADR](https://adr.github.io/madr/) | Ghi bối cảnh, lựa chọn, lý do, hệ quả và trạng thái quyết định |

## Nguồn kỹ thuật

- [Apple · Wake up to the AlarmKit API](https://developer.apple.com/videos/play/wwdc2025/230/) và [Scheduling an alarm](https://developer.apple.com/documentation/alarmkit/scheduling-an-alarm-with-alarmkit) giải thích loại lịch, nút phụ, quyền và việc mở app từ chuông.
- [AlarmKit FAQ](https://developer.apple.com/forums/thread/797158) cung cấp hướng dẫn từ Apple về giới hạn số lịch, hành vi sau khi đóng ứng dụng, stopIntent và nút vật lý. Đây không phải cam kết về độ trễ trên từng máy.
- [AlarmManager](https://developer.apple.com/documentation/alarmkit/alarmmanager), [stopButton](https://developer.apple.com/documentation/alarmkit/alarmpresentation/alert-swift.struct/stopbutton) và [NSAlarmKitUsageDescription](https://developer.apple.com/documentation/BundleResources/Information-Property-List/NSAlarmKitUsageDescription) là căn cứ triển khai lịch, quyền và giao diện hệ thống. Đã đối chiếu chữ ký API trong SDK iPhoneOS 26.5 trên Mac. Thử nghiệm vẫn cần iOS 26.2.1 thật.
- [AVAudioPlayer](https://developer.apple.com/documentation/avfaudio/avaudioplayer) và [xử lý gián đoạn audio](https://developer.apple.com/documentation/AVFAudio/handling-audio-interruptions) áp dụng cho phát bài nghe cục bộ.
- [Apple HIG · Typography](https://developer.apple.com/design/human-interface-guidelines/typography) và [Testing in Xcode](https://developer.apple.com/documentation/xcode/testing) định hướng hỗ trợ cỡ chữ và phân tầng kiểm thử.
- [Apple Account](https://developer.apple.com/help/account/basics/about-your-developer-account) và [Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) hướng dẫn cài trên máy cá nhân và giới hạn profile miễn phí.
- [ETS · Listening and Reading](https://www.ets.org/toeic/about/listening-reading.html) và [đề minh họa ETS](https://www.jp.ets.org/pdfs/toeic/toeic-listening-reading-sample-test.pdf) dùng để đối chiếu 7 Part. Dữ liệu mẫu của dự án được tự soạn.
- [JSON Schema Draft 2020-12](https://json-schema.org/draft/2020-12) quy định cú pháp schema. Tên trường, cách đánh chỉ số và đóng gói media là lựa chọn của dự án.

Nguồn xác nhận tính năng là [bản tổng hợp 17 câu trả lời](product.md). Các tài liệu ngoài chỉ giúp chọn cách triển khai. Không suy ra người dùng đã duyệt giá trị X, chính sách gia hạn hay lịch lặp từ ví dụ của Apple hoặc sản phẩm khác.
