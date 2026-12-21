# Soạn và nhập ngân hàng câu hỏi

[Trang đầu](../README.md) · [Schema v1](data/bank.schema.json) · [Mẫu dùng thử](data/sample.json) · [Khung đủ 7 Part](data/parts.template.json)

## Tạo bộ đầu tiên

1. Sao chép mẫu 5 câu Part 5 thành questions.json trong một thư mục mới. Mở bằng trình soạn văn bản UTF-8. Bộ mẫu tự soạn, không cần hình hoặc âm thanh.
2. Đặt packID riêng, version bằng 1 và sửa title. Giữ schemaVersion bằng 1. Mỗi nhóm và mỗi câu có mã ổn định, không dấu cách.
3. Thay nội dung, phương án và chỉ số đáp án. Với choices gồm bốn phần tử, **answer = 0 là A, 1 là B, 2 là C, 3 là D**. Khi sửa thứ tự, sửa cả answer.
4. Muốn thêm Part khác, chép nhóm tương ứng từ khung 7 Part. Thay hết chữ trong ngoặc vuông và đáp án mẫu, đặt tệp media cùng thư mục theo cây dưới đây. Khung chỉ minh họa cấu trúc, chưa có media và không dùng trực tiếp để luyện.
5. Chạy kiểm tra cấu trúc bên dưới. Khi ứng dụng được triển khai, chọn thư mục qua Kho câu hỏi → Nhập từ Tệp, xem số câu theo Part và xác nhận. Giữ bản nguồn ở ngoài app.

```text
office/
  questions.json
  audio/
    p1.mp3
    p2.mp3
    p3.mp3
    p4.mp3
  images/
    p1.jpg
```

Chỉ cần các tệp được tham chiếu. Gói thuần văn bản có thể chỉ chứa questions.json. Để dùng offline, bảo đảm tệp nguồn đã tải về máy trước khi nhập.

## Hợp đồng v1

| Vị trí | Bắt buộc | Ý nghĩa |
|---|---|---|
| Gốc | schemaVersion, packID, version, title, groups | Phiên bản định dạng, mã bộ, số phiên bản nội dung tăng dần, tên, các nhóm |
| Nhóm | id, part, questions | Một ngữ liệu và những câu dùng chung. part là số 1–7 |
| Ngữ liệu | Theo bảng dưới | audio là đường dẫn MP3/M4A, images là danh sách JPG/JPEG/PNG, passages chứa 1–3 đoạn chữ, transcript tùy chọn |
| Câu | id, choices, answer | Các lựa chọn khác nhau và chỉ số đúng, bắt đầu từ 0 |
| Câu | prompt bắt buộc từ Part 3, explanationVi tùy chọn | Nội dung câu hỏi và lời giải tiếng Việt |

Mã dài 1–64 ký tự, bắt đầu bằng chữ Latin ASCII hoặc số, tiếp theo có thể có dấu gạch ngang hoặc gạch dưới. Tên tệp media dùng chữ, số, gạch ngang hoặc gạch dưới và phần mở rộng viết thường. Không cho URL, đường dẫn tuyệt đối hay thư mục cha. V1 từ chối trường ngoài schema để phát hiện lỗi gõ.

| Part | Ngữ liệu bắt buộc | Câu trong nhóm | Lựa chọn |
|---|---|---|---|
| 1 | images và audio mô tả | 1 | A–D theo audio |
| 2 | audio hỏi và đáp | 1 | A–C theo audio |
| 3 | audio hội thoại | Một hoặc nhiều, có thể kèm ảnh | 4 |
| 4 | audio bài nói | Một hoặc nhiều, có thể kèm ảnh | 4 |
| 5 | prompt chứa câu khuyết | 1 | 4 |
| 6 | passages có đánh số vị trí trống | Một hoặc nhiều | 4 |
| 7 | passages chứa văn bản | Một hoặc nhiều, có thể kèm ảnh | 4 |

Đây là định dạng cho bài tập ngắn, không ép số câu của một đề thi đầy đủ. Part 1 và 2 nên dùng nhãn A/B/C/D theo đúng thứ tự trong audio. Không xáo đáp án. Ẩn transcript và lời giải trước khi nộp. Chỉ dùng nội dung tự soạn hoặc có quyền sử dụng.

## Kiểm tra cấu trúc trên Mac

Chạy từ thư mục dự án với Python 3 và thư viện jsonschema hỗ trợ Draft 2020-12. Thay đối số sample.json bằng đường dẫn tới bộ của bạn. Đây là công cụ kiểm tra tài liệu, ứng dụng iOS không cần Python.

```bash
python3 - docs/data/sample.json <<'PY'
import json, sys
from pathlib import Path
from jsonschema import Draft202012Validator

def read(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))

schema = read("docs/data/bank.schema.json")
Draft202012Validator.check_schema(schema)
bank = read(sys.argv[1])
Draft202012Validator(schema).validate(bank)
groups = bank["groups"]
ids = [q["id"] for group in groups for q in group["questions"]]
if len(set(ids)) != len(ids) or len({g["id"] for g in groups}) != len(groups):
    raise ValueError("Trùng mã nhóm hoặc câu trong bộ")
print("Đúng cấu trúc,", len(ids), "câu. Cần kiểm tra nội dung và media riêng.")
PY
```

## Kiểm tra khi nhập trên iPhone

- Đọc vào vùng tạm. Kiểm tra schema, trùng mã nhóm, trùng mã câu trong cả bộ, thiếu tệp và khả năng giải mã. Từ chối đường dẫn thoát khỏi gói kể cả qua liên kết tượng trưng. Hiển thị lỗi theo nhóm, câu, trường và lý do.
- Cùng packID và version thì bỏ qua bản trùng, báo xung đột nếu nội dung khác nhau. Bản thấp hơn bị từ chối. Bản cao hơn thay thế bản hiện hành sau xác nhận. Nếu muốn bổ sung độc lập, dùng packID mới.
- Chỉ kích hoạt khi mọi tệp đã sao chép và bản ghi đã lưu. Khi lỗi hoặc thiếu dung lượng, giữ kho cũ. Không xóa bản đang dùng bởi một phiên chưa đóng. Khóa câu trong phiên gồm packID, version, id của câu.
- JSON Schema không xác định được tính đúng sai của đáp án, độ rõ của âm thanh, quyền sử dụng hoặc việc nội dung còn là mẫu. Cần nghe và đọc thử từng nhóm.

## Thuật toán chọn đề đề xuất

1. Lấy các nhóm hợp lệ từ phiên bản đang hoạt động của mỗi bộ. Tại lúc đặt giờ kiểm tra có thể ghép đủ N. Khi mở bài lần đầu kiểm tra lại và rút đề từ kho hiện tại.
2. Trộn danh sách nhóm ngẫu nhiên. Dùng bảng các tổng đạt được từ 0 đến N, bắt đầu với tổng 0. Với mỗi nhóm có k câu, duyệt tổng giảm dần từ N đến k. Nếu tổng s chưa có và s−k đã có, lưu đường dẫn tạo s bằng cách nối nhóm vào tổ hợp s−k. Không sử dụng cùng nhóm hai lần.
3. Lấy đường dẫn đạt N, giữ thứ tự câu trong nhóm. Cách này ngẫu nhiên theo thứ tự duyệt, không bảo đảm mọi tổ hợp có xác suất bằng nhau. Khi kiểm thử, truyền nguồn ngẫu nhiên cố định.
4. Nếu không ghép được, thông báo cụ thể. Ví dụ kho có hai nhóm 3 câu vẫn không tạo được 5 câu. Gợi ý thêm nhóm đơn hoặc đổi N. Không cắt mất ngữ liệu, không nhân bản câu.
5. Lưu danh sách câu và phiên bản trước khi hiển thị. Nếu sai một câu thuộc bài đọc, chỉ đưa câu đó xuống cuối và giữ liên kết tới cả bài đọc. Đề mới có thể trùng câu của hôm trước.
