import Foundation

/// Lý do vi phạm hợp đồng dữ liệu v1 của một trường cụ thể.
enum BankValidationReason: Sendable, Equatable {
    case unsupportedSchemaVersion(Int)
    case invalidIdentifier(String)
    case invalidVersion(Int)
    case blankText
    case emptyGroups
    case duplicateGroupID(String)
    case duplicateQuestionID(String)
    case invalidPart(Int)
    case invalidAudioPath(String)
    case emptyImages
    case invalidImagePath(String)
    case invalidPassageCount(Int)
    case emptyQuestions
    case unexpectedQuestionCount(part: Int, actual: Int, expected: Int)
    case missingRequiredMedia(part: Int, field: String)
    case missingRequiredPrompt(part: Int)
    case invalidChoiceCount(part: Int, actual: Int, expected: Int)
    case duplicateChoices
    case answerOutOfRange(answer: Int, choiceCount: Int)
    case unknownField
    case nullValueNotAllowed
    case typeMismatch(String)
}

/// Mô tả chi tiết vị trí lỗi theo nhóm, câu, trường và lý do (`docs/content.md`).
struct BankValidationIssue: Sendable, Equatable {
    let groupID: String?
    let questionID: String?
    let field: String
    let reason: BankValidationReason

    var localizedMessage: String {
        var locationParts: [String] = []
        if let groupID {
            locationParts.append("nhóm '\(groupID)'")
        }
        if let questionID {
            locationParts.append("câu '\(questionID)'")
        }
        locationParts.append("trường '\(field)'")
        let prefix = locationParts.joined(separator: ", ")

        let detail: String
        switch reason {
        case .unsupportedSchemaVersion(let version):
            detail = "schemaVersion \(version) không được hỗ trợ (chỉ hỗ trợ bản 1)."
        case .invalidIdentifier(let value):
            detail = "mã '\(value)' không hợp lệ (cần 1–64 ký tự ASCII chữ/số, gạch ngang hoặc gạch dưới, bắt đầu bằng chữ/số)."
        case .invalidVersion(let version):
            detail = "version \(version) phải là số nguyên lớn hơn hoặc bằng 1."
        case .blankText:
            detail = "nội dung không được để trống hoặc chỉ chứa khoảng trắng."
        case .emptyGroups:
            detail = "gói câu hỏi phải có ít nhất một nhóm."
        case .duplicateGroupID(let id):
            detail = "trùng mã nhóm '\(id)' trong cùng bộ câu hỏi."
        case .duplicateQuestionID(let id):
            detail = "trùng mã câu hỏi '\(id)' trong cùng bộ câu hỏi."
        case .invalidPart(let part):
            detail = "part \(part) nằm ngoài phạm vi 1...7."
        case .invalidAudioPath(let path):
            detail = "đường dẫn âm thanh '\(path)' không hợp lệ (phải có dạng audio/<tên>.mp3 hoặc .m4a, viết thường, không thoát thư mục)."
        case .emptyImages:
            detail = "danh sách images khi khai báo phải có ít nhất 1 ảnh."
        case .invalidImagePath(let path):
            detail = "đường dẫn ảnh '\(path)' không hợp lệ (phải có dạng images/<tên>.png, .jpg hoặc .jpeg, viết thường, không thoát thư mục)."
        case .invalidPassageCount(let count):
            detail = "passages có \(count) đoạn (chỉ cho phép từ 1 đến 3 đoạn)."
        case .emptyQuestions:
            detail = "nhóm phải chứa ít nhất 1 câu hỏi."
        case .unexpectedQuestionCount(let part, let actual, let expected):
            detail = "Part \(part) yêu cầu đúng \(expected) câu trong nhóm nhưng thực tế có \(actual) câu."
        case .missingRequiredMedia(let part, let requiredField):
            detail = "Part \(part) bắt buộc phải có '\(requiredField)'."
        case .missingRequiredPrompt(let part):
            detail = "Part \(part) bắt buộc phải có nội dung câu hỏi 'prompt'."
        case .invalidChoiceCount(let part, let actual, let expected):
            detail = "Part \(part) yêu cầu đúng \(expected) phương án nhưng có \(actual) phương án."
        case .duplicateChoices:
            detail = "các phương án lựa chọn trong cùng một câu không được trùng nhau."
        case .answerOutOfRange(let answer, let choiceCount):
            detail = "chỉ số đáp án \(answer) nằm ngoài khoảng hợp lệ 0..<\(choiceCount)."
        case .unknownField:
            detail = "trường không nằm trong hợp đồng schema v1."
        case .nullValueNotAllowed:
            detail = "không cho phép giá trị null; hãy bỏ trường tùy chọn nếu không dùng."
        case .typeMismatch(let message):
            detail = "sai kiểu hoặc thiếu trường bắt buộc (\(message))."
        }

        return "Lỗi dữ liệu tại \(prefix): \(detail)"
    }
}

/// Các lỗi nghiệp vụ của tầng kho câu hỏi và bộ chọn đề.
enum BankError: Error, LocalizedError, Sendable, Equatable {
    case invalidJSON(String)
    case validation(BankValidationIssue)
    case conflictingSameVersion(packID: String, version: Int)
    case lowerPackVersion(packID: String, incomingVersion: Int, currentVersion: Int)
    case invalidQuestionCount(Int)
    case emptyBank
    case insufficientQuestions(requested: Int, available: Int)
    case cannotCombineExactCount(requested: Int, availableQuestions: Int, groupSizes: [Int])

    var errorDescription: String? {
        switch self {
        case .invalidJSON(let detail):
            return "Tệp JSON không hợp lệ: \(detail)"
        case .validation(let issue):
            return issue.localizedMessage
        case .conflictingSameVersion(let packID, let version):
            return "Bộ '\(packID)' phiên bản \(version) bị xung đột nội dung với bản đã có trong kho."
        case .lowerPackVersion(let packID, let incoming, let current):
            return "Không thể nhập bộ '\(packID)' phiên bản \(incoming) thấp hơn phiên bản hiện hành (\(current))."
        case .invalidQuestionCount(let count):
            return "Số câu yêu cầu (\(count)) phải là số nguyên dương."
        case .emptyBank:
            return "Chưa có câu hỏi. Nhập bộ đầu tiên từ Tệp."
        case .insufficientQuestions(let requested, let available):
            return "Kho hiện chỉ có \(available) câu, chưa đủ \(requested) câu. Hãy bổ sung thêm câu hỏi hoặc giảm số câu."
        case .cannotCombineExactCount(let requested, let available, let sizes):
            let sizeText = sizes.map(String.init).joined(separator: ", ")
            return "Kho có \(available) câu (cỡ nhóm: [\(sizeText)]) nhưng không ghép vừa đúng \(requested) câu mà không cắt ngữ liệu. Hãy thêm nhóm đơn (Part 1, 2, 5) hoặc đổi số câu."
        }
    }
}
