# Vòng đời báo thức và thử thách

[Kiến trúc](../ARCHITECTURE.md) · [R03–R05 và P1–P6](product.md) · [Kiểm thử](qa.md)

**Mục tiêu cần kiểm chứng trên iOS 26.2.1.** Theo [Apple FAQ, Q4 và Q7](https://developer.apple.com/forums/thread/797158), dừng báo có thể gọi stopIntent và phím vật lý có thể dừng chuông. Cần đo thời điểm callback, quyền đọc dữ liệu khi khóa, khả năng đặt lịch trong intent và khác biệt giữa từng cách dừng.

## Quy tắc thời gian

- AlarmKit giữ lịch chính và lịch kế tiếp. Đồng hồ hiển thị chỉ phản ánh thời gian. Không dựa vào Timer, vòng lặp nền hay phát âm thanh im lặng để gọi dậy.
- Sau khi dừng mà chưa mở bài, hạn tiếp theo bằng thời điểm dừng + 30 giây. Ghi thời điểm nhận intent làm mốc gần đúng nếu API không cung cấp giờ bấm. Đo sai lệch so với thao tác thật. Không thay bằng giờ reo + 30 giây.
- Với mỗi lần dừng hợp lệ, chỉ đặt **một** lượt tiếp theo. Chuông chính có số 0, các lần nhắc có số 1 đến 10. Lượt 10 bị dừng khi chưa vào bài thì chấm dứt vòng nhắc theo P3. Không tiêu hao lượt do lỗi đăng ký hoặc intent trùng.
- Lần vào bài đầu tiên chốt openedAt và deadlineAt = openedAt + X. Khi hiển thị, số giây còn lại bằng max(0, ceil(deadlineAt − now)). Khóa máy hoặc mở lại không làm tăng thời gian.
- Nút gia hạn chỉ xuất hiện khi hết giờ. P2 đặt hạn mới bằng lúc bấm + X. Không dùng bộ đếm 10 lần chưa mở bài cho chuông hết giờ.

## Bảng chuyển trạng thái

| Hiện tại | Sự kiện và điều kiện | Hành động | Kế tiếp |
|---|---|---|---|
| Chưa đặt | Quyền và cấu hình hợp lệ | Lưu ID, đặt lịch chính, xác nhận | Armed |
| Armed / Waiting | Hệ thống reo | Có thể cập nhật hiển thị nếu app đang chạy | Giữ nguyên đến khi có thao tác |
| Armed / Waiting | Dừng lượt k, k < 10, chưa vào bài | Đặt lượt k+1 lúc dừng + 30 giây | Waiting |
| Waiting | Dừng lượt 10, chưa vào bài | Dọn ID, ghi bỏ lỡ | Missed |
| Armed / Waiting | Mở đúng phiên đã tới giờ | Chặn nhắc mới, hủy nhắc chờ, dừng chuông đang reo, tạo đề một lần, đặt lịch hết giờ | Solving |
| Solving | Nộp đáp án trước hạn | Đúng thì loại khỏi hàng, sai thì chuyển cuối | Solving hoặc Completed nếu rỗng |
| Solving | Đến hạn mà còn câu | Giữ hàng, tạm dừng audio, báo hết giờ theo lịch đã đặt | Overtime |
| Overtime | Chỉ bấm Dừng | Dừng âm, giữ nút gia hạn và tiến độ | Overtime |
| Overtime | Bấm Thêm thời gian | Dừng âm, tạo lịch hết giờ mới | Solving |
| Bất kỳ phiên chưa đóng | Hủy có xác nhận | Thu hồi lịch thuộc phiên, không tính đạt | Cancelled |
| Trạng thái kết thúc | Callback cũ, bấm lặp hoặc mở lại | Chỉ xử lý dọn dẹp còn thiếu | Không đổi |

Armed trước giờ hẹn cho phép xem và sửa lịch. Mở ứng dụng sớm không bắt đầu thử thách. Khi app không chạy, không giả định biết chính xác lúc hệ thống reo. Lúc khôi phục, so hạn với thời gian hiện tại trước khi cho nộp câu. Hết giờ đúng lúc nộp thì dùng thời điểm tiếp nhận thao tác, chỉ chấp nhận nếu nhỏ hơn hạn. Đây là quy ước đề xuất để kiểm thử nhất quán.

## Bất biến và phục hồi

Ví dụ đối soát khi hai sự kiện xảy ra gần nhau. Lúc 06:30:40, Dừng tạo yêu cầu nhắc lúc 06:31:10 ở revision 8. Nếu mở bài lúc 06:31:05, phiên chuyển sang revision 9 và bắt đầu X giây. Dù hệ thống xác nhận yêu cầu cũ trước hay sau khi mở, ứng dụng phải thu hồi ID của revision 8. Không hủy lịch hết giờ của revision 9.

- Mỗi câu có đúng một vị trí trong hàng chờ hoặc tập đã đúng. Tổng hai tập luôn là N. Sai câu cuối thì câu đó vẫn là câu duy nhất cần làm. Đúng hết mới Completed.
- Khi hoàn thành, lưu trạng thái đích và danh sách ID cần dọn. Dừng báo đang reo bằng stop(id:), hủy báo đang chờ bằng cancel(id:). Chỉ tác động ID thuộc phiên. Nếu chưa dọn được, cảnh báo có thể còn chuông và thử lại khi mở app.
- Khi mở đúng lúc nhắc, ưu tiên vào bài. Lệnh Dừng đến muộn không được tạo lượt mới sau khi đã vào Solving. Mỗi báo gắn purpose riêng để Dừng ở Overtime không quay về Waiting.
- Nếu quyền bị rút, vượt hạn mức hoặc lưu lỗi, đánh dấu trạng thái đồng bộ lỗi riêng với phase. Giữ tiến độ, cảnh báo chính xác chuông nào chưa đặt, cho phép thử lại. Nếu không tạo được đề, hiển thị lý do và cho dừng an toàn. Không buộc làm câu không thể trả lời.
- Đổi giờ/múi giờ có thể làm lệch lịch cố định. Lưu cả giờ địa phương dự kiến lẫn thời điểm đã quy đổi, so lại khi app hoạt động. Báo cho người dùng nếu cần đặt lại. Không bảo đảm tự điều chỉnh khi app không chạy.
- Nếu không nhận được stopIntent, không thể suy ra chính xác giờ dừng. M0 ghi nhận giới hạn. Không mặc định tạo 10 lịch tĩnh hoặc thay bằng thông báo thường. Phương án giảm độ chính xác cần chủ dự án duyệt.
