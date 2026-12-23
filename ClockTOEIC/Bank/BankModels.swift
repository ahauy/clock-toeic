import Foundation

/// Một gói ngân hàng câu hỏi TOEIC offline theo hợp đồng JSON Schema v1 (`docs/content.md`).
struct ContentPack: Codable, Sendable, Equatable, Hashable {
    let schemaVersion: Int
    let packID: String
    let version: Int
    let title: String
    let groups: [QuestionGroup]

    init(
        schemaVersion: Int = 1,
        packID: String,
        version: Int,
        title: String,
        groups: [QuestionGroup]
    ) {
        self.schemaVersion = schemaVersion
        self.packID = packID
        self.version = version
        self.title = title
        self.groups = groups
    }

    /// Tổng số câu hỏi con nằm trong toàn bộ các nhóm của gói.
    var totalQuestionCount: Int {
        groups.reduce(0) { $0 + $1.questions.count }
    }
}

/// Một nhóm câu hỏi dùng chung ngữ liệu (âm thanh, hình ảnh, đoạn văn) thuộc một trong 7 Part TOEIC.
struct QuestionGroup: Codable, Sendable, Equatable, Hashable, Identifiable {
    let id: String
    let part: Int
    let audio: String?
    let images: [String]?
    let passages: [String]?
    let transcript: String?
    let questions: [BankQuestion]

    init(
        id: String,
        part: Int,
        audio: String? = nil,
        images: [String]? = nil,
        passages: [String]? = nil,
        transcript: String? = nil,
        questions: [BankQuestion]
    ) {
        self.id = id
        self.part = part
        self.audio = audio
        self.images = images
        self.passages = passages
        self.transcript = transcript
        self.questions = questions
    }
}

/// Một câu hỏi trắc nghiệm cụ thể trong nhóm ngữ liệu.
/// Chỉ số `answer` bắt đầu từ `0` (`0 = A, 1 = B, 2 = C, 3 = D`).
struct BankQuestion: Codable, Sendable, Equatable, Hashable, Identifiable {
    let id: String
    let prompt: String?
    let choices: [String]
    let answer: Int
    let explanationVi: String?

    init(
        id: String,
        prompt: String? = nil,
        choices: [String],
        answer: Int,
        explanationVi: String? = nil
    ) {
        self.id = id
        self.prompt = prompt
        self.choices = choices
        self.answer = answer
        self.explanationVi = explanationVi
    }
}

/// Câu hỏi đã được rút cho một phiên thử thách, giữ nguyên tham chiếu gói, phiên bản và ngữ liệu nhóm.
struct DrawnQuestion: Codable, Sendable, Equatable, Hashable {
    let packID: String
    let version: Int
    let group: QuestionGroup
    let question: BankQuestion

    init(
        packID: String,
        version: Int,
        group: QuestionGroup,
        question: BankQuestion
    ) {
        self.packID = packID
        self.version = version
        self.group = group
        self.question = question
    }

    /// Khóa định danh bền vững của câu hỏi trong phiên (`packID + version + question.id` theo `docs/content.md`).
    var questionKey: DrawnQuestionKey {
        DrawnQuestionKey(
            packID: packID,
            version: version,
            groupID: group.id,
            questionID: question.id
        )
    }
}

/// Khóa tham chiếu câu hỏi theo đúng phiên bản bộ đề để lưu vào `ChallengeSnapshot`.
struct DrawnQuestionKey: Codable, Sendable, Equatable, Hashable {
    let packID: String
    let version: Int
    let groupID: String
    let questionID: String
}

/// Kết quả đối chiếu phiên bản khi nhập một gói mới so với các gói hiện có (`docs/content.md` · D03).
enum BankVersionDecision: Sendable, Equatable {
    /// Mã `packID` mới chưa từng có trong kho.
    case insertNew
    /// Cùng `packID` và `version` với nội dung giống hệt bản đang có — bỏ qua an toàn.
    case ignoreIdenticalDuplicate
    /// Cùng `packID` nhưng `version` cao hơn bản hiện có — cho phép nâng cấp sau khi xác nhận.
    case upgrade(previousVersion: Int)
}
