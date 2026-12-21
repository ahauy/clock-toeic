# Clock TOEIC · Báo thức cho iPhone

**Hồ sơ thiết kế v0.1 · 21/12/2026 · Chưa triển khai ứng dụng.**

Mỗi lần thức dậy, người dùng làm đúng 5, 10 hoặc 15 câu lấy ngẫu nhiên từ kho cá nhân. Câu sai trở lại cuối hàng. Buổi tối có thể thêm dữ liệu, không cần chuẩn bị đề cho sáng hôm sau. Ứng dụng dự kiến chạy hoàn toàn offline trên iPhone 11 Pro, iOS 26.2.1.

## Bắt đầu theo công việc

| Tôi muốn | Tài liệu cần mở |
|---|---|
| Hiểu yêu cầu và xác định điều gì đã chốt | [Đặc tả sản phẩm](docs/product.md) · [17 câu trả lời gốc](answer.txt) |
| Thiết kế màn hình và thao tác | [Luồng giao diện](docs/ux.md) |
| Lập dự án Xcode và phân chia trách nhiệm | [Kiến trúc](ARCHITECTURE.md) · [Quyết định và rủi ro](docs/decisions.md) |
| Cài đặt chuông, khôi phục phiên, xử lý hết giờ | [Máy trạng thái](docs/alarm.md) |
| Tự soạn câu hỏi | [Hướng dẫn dữ liệu](docs/content.md) · [JSON Schema](docs/data/bank.schema.json) · [Bộ 5 câu dùng thử](docs/data/sample.json) · [Khung 7 Part](docs/data/parts.template.json) |
| Lập kế hoạch, ký và chạy trên iPhone | [Lộ trình và vận hành](docs/delivery.md) |
| Kiểm tra từng yêu cầu | [Kế hoạch kiểm thử](docs/qa.md) · [Biên bản thử máy](docs/device-run.md) |
| Xem căn cứ kỹ thuật | [Nguồn tham khảo](docs/sources.md) |

## Việc đầu tiên khi bắt đầu phát triển

1. Đọc các yêu cầu R01–R10 và những giả định còn mở ở cuối đặc tả.
2. Thực hiện thử nghiệm M0 trên máy thật trước khi đầu tư vào giao diện. Trọng tâm là dừng chuông trên màn hình khóa, chờ 30 giây, mở bài và hủy đúng lịch.
3. Ghi số liệu vào bản sao của biên bản. Nếu không đáp ứng được mốc 30 giây sau khi dừng, ghi sai lệch và xin quyết định về hành vi thay thế.

Hiện chưa có Xcode project, lệnh build hay kết quả kiểm thử iPhone. Có thể bắt đầu ngay bằng cách mở bộ mẫu và sửa bản sao theo hướng dẫn dữ liệu. Không cần tài khoản dịch vụ hoặc biến môi trường để đọc tài liệu.

## Quy ước cập nhật

Ưu tiên xác nhận mới nhất của chủ dự án. Khi đổi hành vi, cập nhật mã R trong đặc tả, ca kiểm thử tương ứng và quyết định bị thay thế. Khi đổi định dạng dữ liệu, tăng phiên bản nếu mất tương thích và cập nhật đồng thời schema, mẫu và hướng dẫn. Chỉ đánh dấu đã kiểm chứng khi có biên bản cho đúng thiết bị, bản iOS và bản dựng.
