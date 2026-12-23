# Kế hoạch kiểm thử và nghiệm thu

[Trang đầu](../README.md) · [Yêu cầu](product.md) · [Biên bản máy thật](device-run.md)

Xem [bằng chứng kiểm thử hiện có](status.md). Kiểm tra schema tài liệu không thay thế kiểm thử trong ứng dụng. Các kỳ vọng dựa trên P1–P6 cần điều chỉnh nếu chủ dự án thay đổi mặc định.

## Chuẩn bị

- Logic dùng đồng hồ giả, lịch giả có thể trả lỗi và nguồn ngẫu nhiên có seed. Dùng Swift Testing cho quy tắc, XCTest cho UI và iPhone thật cho hành vi hệ thống.
- Tạo bản sao bộ mẫu thành ba bộ có packID và nội dung khác nhau cho 15 câu đơn. Chuẩn bị thêm nhóm 3, 4 câu và phiên bản kế tiếp của một bộ. Muốn nghiệm thu đủ 7 Part cần thay các chỗ trống trong khung và bổ sung media thật.
- Trước bài thử chuông, kiểm tra âm lượng, trạng thái Bluetooth, múi giờ, Focus, quyền, ngày hết hạn profile và lịch khác. Đặt chuông độc lập bảo đảm lịch cá nhân, tránh trùng khoảng đo.

## Báo thức trên thiết bị

Kiểm tra âm trên iPhone khóa màn hình. Nghe thử từng âm đi kèm, chọn và lưu rồi so với lúc báo thức reo. Kiểm tra lại sau khi tắt/bật lịch, khi báo lại và lúc hết giờ. Thử hủy thay đổi, đổi sang âm hệ thống và nâng cấp từ lịch cũ. Ghi rõ nếu chỉ nghe âm mặc định, âm bị ngắt hoặc không lặp. Kiểm tra nghe thử dừng khi rời màn, khóa máy hay tháo tai nghe.

| ID | Thao tác | Kỳ vọng |
|---|---|---|
| A01 | Lần đầu từ chối quyền, lưu lại, sau đó cấp trong Cài đặt và thử lại | Trước khi cấp không báo thành công. Sau cấp có đúng một ID chính, reo đúng lịch |
| A02 | Khóa máy. Để reo 40 giây rồi Dừng, không mở app. Lặp với phím vật lý có tác dụng | Không reo chồng ở giây 30 tính từ lúc bắt đầu. Mốc tiếp theo là giờ dừng thực tế + 30 giây |
| A03 | Dừng từng lượt, không mở app đến hết lượt nhắc thứ 10. Đợi thêm 90 giây | Tổng 11 lượt gồm một chính và mười nhắc. Không có lượt 11 sau mười lần nhắc. Kiểm tra trạng thái Missed theo P3 |
| A04 | Sau khi dừng, mở app ở giây 25, 29 rồi sát giây 30 trong ba lượt độc lập. Thử cả nút phụ và biểu tượng app | Một phiên, một đề, thời lượng X đầy đủ. Không để lịch nhắc cũ tiếp tục sau khi mở |
| A05 | Phát lại cùng sự kiện Dừng hai lần trong test logic. Thử không chạm khi chuông chính reo trên máy | Không nhân đôi lịch. Ghi cách iOS tự kết thúc chuông nếu có, không suy diễn người dùng đã dừng |
| A06 | X = 60, làm đúng hai câu rồi khóa máy đến khi hết giờ. Dừng chuông hết giờ, chưa bấm gia hạn | Chuông đến hạn, vẫn giữ hai câu đúng. Không tự cộng giờ, không dùng vòng nhắc trước khi mở bài |
| A07 | Bấm gia hạn hai lần thật nhanh, hoàn thành rồi đợi qua hạn cũ và mới | Chỉ cấp một lần cho cùng sự kiện. Không báo sau khi hoàn thành. Lịch khác không bị xóa |
| A08 | Nộp câu cuối trước, đúng và sau hạn theo đồng hồ giả. Đóng và mở lại giữa bài | Trước hạn được tính. Đúng/sau hạn cần gia hạn. Đề, hạn và tiến độ phục hồi chính xác |
| A09 | Thử khi Silent, Focus, buộc đóng, khởi động lại trước/sau mở khóa lần đầu, thay múi giờ | Ghi riêng chuông chính, callback, đọc kho, lượt nhắc và hạn làm bài cho từng tình huống. Đánh dấu lỗi nếu mất hành vi yêu cầu |
| A10 | Mô phỏng lỗi hạn mức, thu hồi quyền, hủy lịch lỗi và app chết giữa đặt và ghi ID | Cảnh báo đúng thao tác, không báo thành công giả. Khôi phục không đặt trùng, không xóa lịch khác |

Đo A02–A04 bằng mốc thực tế, tính sai lệch = giờ reo kế tiếp − giờ dừng − 30 giây. Ghi riêng độ trễ intent. Đề xuất chạy A02 ba lần mỗi cách dừng. Chưa có dung sai được duyệt, không đánh dấu đạt nếu chỉ kiểm tra được thời gian yêu cầu trong API. Mọi sai lệch phải được ghi nhận để quyết định.

## Thử thách và dữ liệu

| ID | Thao tác | Kỳ vọng |
|---|---|---|
| Q01 | Tạo đề 5, 10, 15 với nhiều seed, kiểm tra kho chỉ gồm hai nhóm 3 câu khi N = 5 | Đủ đúng N mã khác nhau hoặc báo không ghép được, không lặp vô hạn |
| Q02 | Hàng A B C D E. Sai A, đúng B, sai C | Còn D E A C, tiến độ 1/5. Đúng tiếp D E A C mới đạt 5/5 |
| Q03 | Sai một câu nhóm nghe rồi sai lần nữa khi chỉ còn câu đó | Chỉ lặp câu sai, giữ đúng ngữ liệu. Không được kết thúc sớm |
| Q04 | Bổ sung kho trước khi vào bài, thay phiên bản khi đang làm, mở lại và tạo phiên mới | Lượt mới lấy từ kho hiện hành. Cùng phiên không đổi câu. Không ép mọi đề phải khác nhau |
| D01 | Nhập mẫu hợp lệ rồi thử bộ trùng ID câu, answer ngoài khoảng, Part 2 có bốn phương án | Mẫu có 5 câu. Các bộ lỗi không thay đổi kho, chỉ rõ vị trí lỗi |
| D02 | Thiếu ảnh, tệp hỏng, đường dẫn ra ngoài thư mục, hết dung lượng | Từ chối nhập, giữ phiên bản cũ. Không tạo tham chiếu hỏng |
| D03 | Nhập phiên bản trùng, thấp hơn, rồi cao hơn. Thử xóa bộ đang sử dụng | Không nhân câu, chỉ kích hoạt bản hợp lệ, giữ bản đang dùng cho đến hết phiên |
| D04 | Bật chế độ máy bay, Wi-Fi tắt, tệp có sẵn trên máy. Nhập, đặt, làm bài và mở lại | Không cần mạng hoặc đăng nhập. Tiến độ còn sau khi mở lại |
| U01 | Chạy Light/Dark, cỡ chữ lớn nhất, VoiceOver, nội dung dài, chỉnh thời gian thủ công | Không cắt nút, thứ tự đọc hợp lý, không tiết lộ đáp án, X không bị ghi đè âm thầm |
| U02 | Chạy từng Part, gạt im lặng, đổi tai nghe, ngắt bởi cuộc gọi và chuông | Nghe lại được, đúng ảnh và đoạn đọc, Part 2 chỉ có 3 lựa chọn, không phát chồng |
| O01 | Ký lại cùng định danh và cài đè, tháo cáp, chạy lại một phiên | Profile hợp lệ, dữ liệu và quyền được kiểm tra, lịch và intent hoạt động khi không có debugger |

## Quyết định phát hành cá nhân

Chỉ đánh dấu đạt sau khi ghi kết quả, bản dựng và cách tái hiện. Mất chuông chính, thiếu nhắc, nhắc thừa, sai hạn, không thể hoàn thành câu, mất dữ liệu, ký hết hạn hoặc báo thành công sai đều chặn sử dụng làm báo thức chính. Nếu hành vi nền tảng không đáp ứng thì điều chỉnh đặc tả có xác nhận trước khi đổi kỳ vọng QA.
