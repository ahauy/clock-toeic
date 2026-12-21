# Đặc tả sản phẩm

[Trang đầu](../README.md) · [Nguồn yêu cầu](../answer.txt) · [Ca nghiệm thu](qa.md)

## Người dùng và phạm vi

Người dùng đầu tiên là chủ dự án, thường cần dậy để học hoặc đi làm. Thành công của một phiên là trả lời đúng từng câu được giao. Đây là tín hiệu đã hoàn thành nhiệm vụ, không chứng minh người dùng còn thức sau đó và không dự đoán điểm TOEIC.

Phạm vi gồm báo thức, thử thách và quản lý dữ liệu tối thiểu. Không có thi thử, chấm điểm TOEIC, bài học buổi tối bắt buộc, phân hạng người dùng, tài khoản, dịch vụ mạng, quảng cáo hay đồng bộ đám mây. Nội dung do người dùng bổ sung, dành cho mọi trình độ.

**Câu 14 thay thế câu 4.** Mỗi phiên lấy đề ngẫu nhiên. Không ràng buộc với bộ đề đã xem tối trước, không chọn lại đề khi quay về cùng phiên.

## Yêu cầu đã xác nhận

| Mã | Hành vi quan sát được | Câu gốc | Kiểm tra |
|---|---|---|---|
| R01 | Đặt giờ, phát báo thức chính để bắt đầu nhiệm vụ thức dậy | 1, 2, 6 | A01, A02, A09, A10 |
| R02 | Người dùng chọn đúng một trong 5, 10, 15 câu | 2 | Q01 |
| R03 | Nếu đã dừng chuông mà chưa mở ứng dụng, báo lại sau 30 giây. Lặp tối đa 10 lần sau lượt đầu | 13 | A02–A05, A09, A10 |
| R04 | Đề xuất thời lượng X giây, cho chỉnh trước khi đặt. Hết giờ còn câu thì reo lại, bấm để có thêm thời gian | 2, 11, 12 | A06–A08 |
| R05 | Đúng 100% mới qua. Câu sai xuống cuối hàng chờ làm lại | 10 | Q02, Q03 |
| R06 | Tự phối hợp ngẫu nhiên từ kho hỗ trợ 7 Part, mọi trình độ. Mỗi lượt lấy từ nguồn hiện có | 3, 5, 14, 15 | Q01, Q04 |
| R07 | Người dùng tự bổ sung bộ câu hỏi JSON. Không yêu cầu học trước | 14, 16 | D01–D03 |
| R08 | Hoạt động offline, không cần tài khoản, dùng cá nhân | 8, 9 | D04 |
| R09 | Giao diện gọn, thuần iOS. Chỉ tập trung báo thức và nhiệm vụ | 6, 7 | U01, U02 |
| R10 | Mục tiêu iPhone 11 Pro, iOS 26.2.1, Xcode 26 và Apple ID miễn phí | 9, 17 | A01, O01 |

Một đề 5 câu không thể phủ đủ 7 Part. R06 yêu cầu bộ chọn có khả năng sử dụng cả 7 Part khi kho đủ nội dung. Không buộc mỗi lượt phải có tất cả các phần.

## Kịch bản chuẩn

06:30:00 báo thức chính reo. 06:30:40 người dùng bấm Dừng. Nếu vẫn chưa mở ứng dụng, 06:31:10 đến hạn báo lại lần 1. Người dùng mở thử thách lúc 06:31:15 với X = 150 giây. Đến 06:33:45 còn hai câu, chuông hết giờ reo. Người dùng bấm gia hạn lúc 06:33:55 rồi hoàn thành hai câu. Không còn chuông thuộc phiên này. Trường hợp bấm sai, số câu chưa hoàn thành không đổi.

## Các lựa chọn còn mở

Các quy tắc P dưới đây là **đề xuất để có thể thiết kế và viết kiểm thử**, chưa phải xác nhận của người dùng. Nếu kết quả M0 mâu thuẫn, cập nhật trước khi triển khai.

| Mã | Mặc định đề xuất | Điểm cần xác nhận |
|---|---|---|
| P1 | X tính từ lần đầu vào màn hình làm bài. Gợi ý 30 giây × số câu, người dùng sửa được | Có cần tự cộng thời lượng audio không? |
| P2 | Mỗi lần bấm gia hạn cấp lại X giây, giữ tiến độ. Không tự gia hạn khi chỉ dừng chuông hết giờ | Cần giới hạn số lần gia hạn hoặc báo lại khi bỏ dở không? |
| P3 | Sau khi dừng lần báo lại thứ 10 mà chưa vào bài, ghi bỏ lỡ. Nếu chuông chưa bị dừng thì chờ hành vi hệ thống | Có cần cho phép làm bù sau đó không? |
| P4 | Bản đầu dùng báo một lần. Một thời điểm chỉ có một phiên đang làm, ưu tiên phiên đã mở nếu hai lịch đụng nhau | Có cần lặp theo thứ ngay bản đầu và xử lý hai báo thức sát nhau thế nào? |
| P5 | Thiếu đề hợp lệ thì không bật thử thách. Luôn cho phép chủ động chọn chỉ báo thức thông thường khi thiếu dữ liệu | Có muốn cấm hoàn toàn chế độ chỉ báo thức không? |
| P6 | Mở app trong lúc chờ dẫn thẳng vào phiên. Khi chủ động hủy có xác nhận, ghi hủy riêng | Cách xử lý khi thiết bị đang mở sẵn app hoặc khi người dùng cần dừng khẩn cấp? |

## Điều kiện sử dụng hằng ngày

Chỉ cân nhắc dùng làm chuông chính sau khi các kiểm thử quan trọng trong [kế hoạch QA](qa.md) đạt trên iPhone thật. Việc hệ thống cho phép dừng âm thanh độc lập với việc hoàn thành thử thách là giới hạn nền tảng. Không hứa khóa tuyệt đối nút Dừng.
