# Quyết định thiết kế và rủi ro

[Trang đầu](../README.md) · [Đặc tả](product.md) · [Nguồn](sources.md)

Ngày lập 21/12/2026. **Đã chốt** là yêu cầu đã tổng hợp ở [đặc tả](product.md). **Đề xuất** là lựa chọn kỹ thuật cần kiểm chứng. Khi thay đổi, thêm mục mới ghi ngày, lý do và mã bị thay thế.

## ADR-01 · Đề ngẫu nhiên từ kho cá nhân — Đã chốt

Câu 14–16 cập nhật cách sử dụng vào buổi tối. Người dùng nhập JSON bất cứ lúc nào. Mỗi phiên mới lấy ngẫu nhiên từ kho. Không có ràng buộc đã ôn trước hay bộ câu hỏi đóng băng từ tối. Hệ quả là cần kiểm tra kho tại thời điểm vào bài và giữ nguyên đề khi tiếp tục phiên.

## ADR-02 · SwiftUI và AlarmKit — Đề xuất, thử ở M0

Thiết bị mục tiêu hỗ trợ AlarmKit. Dùng Swift và SwiftUI để tích hợp với nút hệ thống và App Intents. Đặt deployment target dự kiến iOS 26.2 để sát máy đích. Không dựa vào bộ đếm chạy nền. Đổi lại cần thử quyền, giới hạn lịch, màn hình khóa và ký lại trên đúng máy.

## ADR-03 · Một lịch nhắc kế tiếp sau mỗi lần dừng — Đề xuất, có rủi ro cao

Câu 13 lấy thời điểm dừng làm mốc. Đặt trước mười lịch cách giờ reo chính 30 giây có thể chồng chuông nếu người dùng dừng muộn. Đặt lần kế tiếp khi nhận stopIntent giúp bám sát mốc dừng và giảm số lịch. Nếu intent không chạy hoặc chạy muộn, có nguy cơ mất lượt. M0 phải đo. Phương án đặt trước các mốc cố định chỉ cân nhắc khi người dùng chấp nhận thay đổi.

## ADR-04 · Kho theo phiên bản và phiên làm bài cục bộ — Đề xuất

JSON và media thuận tiện cho việc tự soạn. SwiftData giữ chỉ mục, cấu hình và tiến độ thay vì ghi lại toàn bộ kho sau mỗi câu. Danh sách câu hỏi của một phiên giữ tham chiếu đúng phiên bản. Tốn thêm dung lượng lúc thay bộ. Chỉ dọn bản cũ sau khi không còn phiên sử dụng.

## ADR-05 · Rút theo nhóm, chấm từng câu — Đề xuất

Các câu có thể dùng cùng audio hoặc bài đọc. Rút theo nhóm bảo toàn ngữ cảnh, dùng tổng số câu con làm N. Sai một câu chỉ lặp câu đó. Hệ quả là có trường hợp đủ số câu trong kho nhưng không ghép được N. Phải phát hiện ngay tại trình đặt giờ.

## Sổ rủi ro

| Mức | Tình huống | Biện pháp và bằng chứng cần có |
|---|---|---|
| Chặn sử dụng | Không nhận được intent khi khóa, app bị đóng hoặc sau khởi động lại | A02–A05, A09. Ghi thao tác và sai lệch, dùng chuông độc lập khi thử |
| Chặn sử dụng | Apple ID miễn phí hết hạn profile | O01. Ký lại trước hạn và kiểm tra lại lịch |
| Chặn sử dụng | Còn báo sau khi đã hoàn thành, mất hoặc nhân đôi chuông | A04, A07, A10. Đối soát ID và revision |
| Cao | Người dùng thu hồi quyền hoặc hệ thống từ chối đặt thêm | A01, A10. Hiển thị lỗi thực và thử lại có kiểm soát |
| Cao | Không có câu hợp lệ, media hỏng, kho đổi giữa phiên | D01–D03, Q04. Kiểm tra nhập và giữ phiên bản |
| Cao | Âm thanh bài nghe tranh chấp với chuông, cuộc gọi hay tai nghe | U02. Kiểm thử định tuyến trên máy thật |
| Vừa | Người dùng nhớ vị trí, bỏ qua giải thích hoặc ngủ lại sau bài | Ghi nhận trải nghiệm thực tế, không tuyên bố hiệu quả học tập |

## Mẫu ghi thay đổi

Mã ADR, ngày, trạng thái, yêu cầu liên quan, bối cảnh, phương án đã xét, lựa chọn và lý do, ảnh hưởng dữ liệu, cách kiểm chứng, mục bị thay thế.
