# Luồng giao diện iPhone

[Trang đầu](../README.md) · [Quy tắc P1–P6](product.md) · [Trạng thái](alarm.md)

## Điều hướng

Đề xuất hai tab **Báo thức** và **Kho câu hỏi**. Nút thêm mở trình chỉnh sửa. Thử thách buổi sáng chiếm toàn màn hình, không phải một tab luyện tập. Mở ứng dụng khi có phiên đến giờ thì ưu tiên phục hồi phiên đó. Không hiển thị bước đăng nhập hay bài học buổi tối.

| Màn hình | Thứ tự thông tin | Hành động và phản hồi |
|---|---|---|
| Báo thức | Lần reo kế tiếp, giờ, số câu, thời lượng, trạng thái hệ thống | Thêm, sửa, bật/tắt. Xác nhận khi xóa. Chỉ đánh dấu bật sau khi hệ thống nhận lịch |
| Đặt báo thức | Bộ chọn giờ, 5/10/15, thời gian gợi ý, chỉnh giây, tóm tắt nhắc lại | Đổi số câu cập nhật gợi ý. Nếu người dùng đã sửa X, giữ giá trị và cho chọn Dùng gợi ý. Chặn X không dương |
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
