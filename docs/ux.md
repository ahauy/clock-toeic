# Luồng giao diện iPhone

[Trang đầu](../README.md) · [Quy tắc P1–P6](product.md) · [Trạng thái](alarm.md)

| Báo thức | Viết giờ | Làm thử |
|---|---|---|
| ![Đồng hồ và nút đặt báo thức](ui/Home.png) | ![Nhận diện bốn chữ số](ui/Handwriting.png) | ![Câu hỏi và đáp án](ui/Question.png) |

[Đặt báo thức](ui/Editor.png) · [Kho câu hỏi](ui/Library.png) · [Xem lời giải](ui/Feedback.png)

## Điều hướng

Hai tab **Báo thức** và **Kho câu hỏi** dùng nền tối. Mặt đồng hồ hiển thị giờ reo gần nhất hoặc giờ hiện tại nếu chưa đặt. Chạm mặt đồng hồ để chỉnh nhanh, dùng nút **Đặt báo thức** phía dưới để thêm lịch. Khi có phiên đến giờ, ứng dụng ưu tiên phục hồi phiên đó. Màn làm bài dùng nền trắng, chữ đen, ngữ liệu và đáp án cuộn chung một trang.

## Nhạc chuông

Chọn [Đặt báo thức → Nhạc chuông](ui/Tones.png). Chạm tên âm để chọn, chạm nút phát để nghe thử từng âm đi kèm. Quay lại và bấm **Lưu** để áp dụng cho lịch này, cả lượt nhắc và chuông hết giờ. Hủy chỉnh sửa giữ nguyên lịch cũ.

Lịch mới dùng **Bình minh**. Có thể đổi sang **Tiếng chuông**, **Nhịp đập** hoặc âm mặc định của iPhone. Các lịch từ bản cũ giữ âm hệ thống. Khi tắt rồi bật lại lịch, ứng dụng giữ lựa chọn trước đó.

## Viết giờ

Trong trình đặt báo thức, chọn **Viết giờ** và viết một chữ số vào mỗi ô theo định dạng 24 giờ, ví dụ `06:30`. Kết quả ở phía trên, dấu hỏi đánh dấu ô chưa đọc được. Có thể vẽ nhiều nét, xóa từng ô hoặc xóa hết. Bộ nhận dạng so khớp hình dạng với các mẫu có sẵn trên máy. Nét vẽ chỉ tồn tại trong lúc mở bảng viết.

Kiểm tra giờ nhận diện rồi nhấn **Dùng giờ này**. Nếu đọc sai, viết lại ô đó hoặc chỉnh bằng bộ chọn giờ. Chỉ nút **Lưu** ở trình đặt báo thức mới đăng ký lịch. Hủy bảng viết giữ nguyên giờ trước đó.

## Các màn hình

| Màn hình | Thứ tự thông tin | Hành động và phản hồi |
|---|---|---|
| Báo thức | Lần reo kế tiếp, giờ, số câu, thời lượng, trạng thái hệ thống | Thêm, sửa, bật/tắt. Xác nhận khi xóa. Chỉ đánh dấu bật sau khi hệ thống nhận lịch |
| Đặt báo thức | Bộ chọn giờ, 5/10/15 câu, thời gian làm bài, tóm tắt nhắc lại | Mặc định 30 giây mỗi câu. Khi tự nhập thời gian, ứng dụng giữ giá trị đó khi đổi số câu. Nút mũi tên quay lại cạnh số giây khôi phục gợi ý. Chỉ lưu khi thời gian lớn hơn 0 |
| Kho câu hỏi | Tổng số câu khả dụng, phân bố theo Part, bộ và phiên bản | Nhập từ Tệp, xem trước, xác nhận, báo lỗi. Xóa bộ đang dùng chỉ sau khi phiên kết thúc |
| Chuông hệ thống | Tiêu đề ngắn, Dừng của iOS, nút phụ Làm bài nếu khả dụng | Mở đúng phiên sau khi mở khóa. Chỉ Dừng thì chưa được tính là qua |
| Thử thách | Thời gian còn lại, số câu đúng, ngữ liệu, câu hỏi, đáp án | Chọn một lần cho mỗi lượt. Báo đúng/sai kèm chữ, đưa câu sai xuống cuối. Xem lại lời giải sau khi nộp |
| Hết giờ | Số câu còn lại, thời lượng được cấp thêm | Bấm Thêm thời gian để tiếp tục. Không reset câu đúng khi mở lại |
| Hoàn tất | Số câu đã đúng, thời gian, tình trạng dọn chuông | Xong để về danh sách. Nếu còn lịch chưa hủy, đưa nút Thử lại |

## Ví dụ hiển thị

```text
06:30                         02:18 còn lại
Đã đúng 3/5                          Part 5

All visitors must _____ at the front desk.

  A    register
  B    registration
  C    registered
  D    registering

Chọn sai? Câu này sẽ xuất hiện lại cuối bài.
```

Dùng số câu đúng làm tiến độ. Với Part 1 hiển thị ảnh trước nút nghe. Part 2 chỉ có ba đáp án. Với nhóm nghe, cho phát lại và giữ trình phát khi chuyển câu trong nhóm. Part 6–7 cho mở rộng đoạn đọc, ghi nhớ vị trí cuộn. Khi báo hết giờ hoặc cuộc gọi ngắt audio, dừng phát, giữ vị trí và cho tiếp tục thủ công.

## Trạng thái cần thiết kế

- **Kho trống** — “Chưa có câu hỏi. Nhập bộ đầu tiên từ Tệp.” Khi không đủ tổ hợp, nêu số câu cần ghép và hướng bổ sung.
- **Quyền bị từ chối** — “Chưa đặt được báo thức. Cho phép báo thức trong Cài đặt rồi thử lại.” Không bật công tắc giả.
- **Đặt nhắc thất bại** — “Chưa đặt được lần báo tiếp theo. Hãy kiểm tra lịch báo thức.” Giữ bài đang làm.
- **Tệp không đọc được** — Nêu mã nhóm, tệp, nguyên nhân. Nếu phiên hiện tại bị ảnh hưởng, cho hủy hoặc khôi phục bộ nguồn, không tự đánh dấu đúng.
- **Hủy phiên** — Yêu cầu xác nhận riêng, giải thích sẽ dừng nhắc và ghi hủy. Không dùng nhãn Hoàn thành cho thao tác này.

## Khả năng tiếp cận

Dùng kiểu chữ hệ thống và Dynamic Type. Vùng chạm đề xuất tối thiểu 44 × 44 pt. Ở cỡ chữ lớn, nội dung cuộn được mà không che nút cuối. Kiểm tra sáng/tối, tăng tương phản, giảm chuyển động và VoiceOver. Không truyền đạt kết quả chỉ bằng màu hoặc rung. Không để VoiceOver đọc đồng hồ từng giây hay tiết lộ đáp án. Trên iPhone 11 Pro, mọi thao tác thiết yếu phải dùng được từ màn hình khóa và trong app, không phụ thuộc Dynamic Island.
