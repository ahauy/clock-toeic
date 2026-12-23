# Clock TOEIC · Báo thức cho iPhone

**Bản thử v0.1 · iOS 26.2+ · Chờ nghiệm thu trên iPhone thật.** [Ảnh giao diện](docs/ux.md) · [Kết quả kiểm thử](docs/status.md)

Mỗi lần thức dậy, người dùng làm đúng 5, 10 hoặc 15 câu lấy ngẫu nhiên từ kho cá nhân. Câu sai trở lại cuối hàng. Buổi tối có thể thêm dữ liệu, không cần chuẩn bị đề cho sáng hôm sau. Ứng dụng được thiết kế để chạy hoàn toàn offline trên iPhone 11 Pro, iOS 26.2.1.

## Bắt đầu theo công việc

| Tôi muốn | Tài liệu cần mở |
|---|---|
| Hiểu yêu cầu và xác định điều gì đã chốt | [Đặc tả sản phẩm](docs/product.md) |
| Thiết kế màn hình và thao tác | [Luồng giao diện](docs/ux.md) |
| Lập dự án Xcode và phân chia trách nhiệm | [Kiến trúc](ARCHITECTURE.md) · [Quyết định và rủi ro](docs/decisions.md) |
| Cài đặt chuông, khôi phục phiên, xử lý hết giờ | [Máy trạng thái](docs/alarm.md) |
| Tự soạn câu hỏi | [Hướng dẫn dữ liệu](docs/content.md) · [JSON Schema](docs/data/bank.schema.json) · [Bộ 5 câu dùng thử](docs/data/sample.json) · [Khung 7 Part](docs/data/parts.template.json) |
| Lập kế hoạch, ký và chạy trên iPhone | [Lộ trình và vận hành](docs/delivery.md) |
| Kiểm tra từng yêu cầu | [Kế hoạch kiểm thử](docs/qa.md) · [Biên bản thử máy](docs/device-run.md) |
| Xem căn cứ kỹ thuật | [Nguồn tham khảo](docs/sources.md) |

## Chạy thử

1. Mở [ClockTOEIC.xcodeproj](ClockTOEIC.xcodeproj) trong Xcode 26. Chọn scheme ClockTOEIC, chọn simulator iOS 26.2 trở lên và nhấn Run. Không cần đăng nhập để thử trên simulator.
2. Nhấn **Thử 5 câu**. Kho cài sẵn gồm 15 câu Part 5 tự soạn. Phiên thử không tạo báo thức. Để đặt chuông, chọn **Đặt báo thức**, cuộn chọn giờ hoặc chọn **Viết giờ**. Viết bốn chữ số theo giờ 24 giờ, kiểm tra kết quả, nhấn **Dùng giờ này** rồi **Lưu**.
3. Muốn dùng cả 7 Part, chuyển thư mục [SevenParts](Samples/SevenParts) sang Tệp trên iPhone, giữ nguyên các thư mục con. Vào Kho câu hỏi, chọn nhập **thư mục**. Bộ này có 10 câu, một hình đồng hồ và 4 đoạn nghe tổng hợp bằng giọng tiếng Anh trên macOS. Đây là nội dung minh họa tự soạn.
4. Trên iPhone thật, chọn Personal Team của bạn trong Signing & Capabilities, bật Developer Mode và chạy theo [hướng dẫn](docs/delivery.md). Xác nhận chuông và lượt nhắc bằng [biên bản](docs/device-run.md). Dùng báo thức độc lập trong khi kiểm chứng.

### Dành cho người phát triển

- Chạy `swift test` để kiểm tra Bank và Core trên Mac. Package.swift chỉ dùng cho các kiểm thử này. Mở tệp .xcodeproj để phát triển app.
- Dùng Product → Test trong Xcode để chạy thêm các ca iOS về thư viện, điều phối và giao diện. Xem [kết quả theo môi trường](docs/status.md).
- [project.yml](project.yml) là đầu vào của XcodeGen. Khi thêm file, chạy `xcodegen generate` và kiểm tra lại Signing. Không ghi Apple ID hay khóa ký vào Git.
- Không có backend hoặc khóa API. Mã app không phụ thuộc các skill dùng trong quá trình phát triển.

## Quy ước cập nhật

Ưu tiên xác nhận mới nhất của chủ dự án. Khi đổi hành vi, cập nhật mã R trong đặc tả, ca kiểm thử tương ứng và quyết định bị thay thế. Khi đổi định dạng dữ liệu, tăng phiên bản nếu mất tương thích và cập nhật đồng thời schema, mẫu và hướng dẫn. Chỉ đánh dấu đã kiểm chứng khi có biên bản cho đúng thiết bị, bản iOS và bản dựng.
