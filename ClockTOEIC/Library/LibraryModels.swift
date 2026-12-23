import Foundation

/// Gói câu hỏi đã vượt qua toàn bộ bước kiểm tra JSON, symlink và giải mã media trong thư mục tạm,
/// sẵn sàng để người dùng xem trước và xác nhận kích hoạt vào kho chính.
struct StagedPackImport: Identifiable, Sendable, Equatable {
    let id: UUID
    let pack: ContentPack
    let stagingDirectory: URL
    let decision: BankVersionDecision
    let verifiedAudioCount: Int
    let verifiedImageCount: Int
    let countsByPart: [Int: Int]

    init(
        id: UUID = UUID(),
        pack: ContentPack,
        stagingDirectory: URL,
        decision: BankVersionDecision,
        verifiedAudioCount: Int,
        verifiedImageCount: Int,
        countsByPart: [Int: Int]
    ) {
        self.id = id
        self.pack = pack
        self.stagingDirectory = stagingDirectory
        self.decision = decision
        self.verifiedAudioCount = verifiedAudioCount
        self.verifiedImageCount = verifiedImageCount
        self.countsByPart = countsByPart
    }

    var isUpgrade: Bool {
        if case .upgrade = decision {
            return true
        }
        return false
    }

    var previousVersion: Int? {
        if case .upgrade(let oldVersion) = decision {
            return oldVersion
        }
        return nil
    }
}

/// Chỉ mục bền lưu trên đĩa cho các bộ câu hỏi đã nhập và các phiên bản cũ đang tạm giữ cho phiên chưa đóng.
struct PersistedLibraryIndex: Codable, Sendable, Equatable {
    var activeVersionsByPackID: [String: Int]
    var archivedVersionsByPackID: [String: [Int]]
    var packOrder: [String]
    var hiddenBundledPackIDs: Set<String>

    init(
        activeVersionsByPackID: [String: Int] = [:],
        archivedVersionsByPackID: [String: [Int]] = [:],
        packOrder: [String] = [],
        hiddenBundledPackIDs: Set<String> = []
    ) {
        self.activeVersionsByPackID = activeVersionsByPackID
        self.archivedVersionsByPackID = archivedVersionsByPackID
        self.packOrder = packOrder
        self.hiddenBundledPackIDs = hiddenBundledPackIDs
    }
}

/// Các lỗi nhập kho ở tầng tệp tin, bảo mật symlink và giải mã media trên thiết bị.
enum LibraryImportError: Error, LocalizedError, Sendable, Equatable {
    case securityScopeUnavailable
    case missingQuestionsJSON(String)
    case standaloneJSONRequiresFolder(mediaPath: String)
    case pathEscapesPackage(groupID: String?, field: String, path: String)
    case missingMediaFile(groupID: String, field: String, path: String)
    case unreadableImage(groupID: String, path: String)
    case unreadableAudio(groupID: String, path: String, detail: String)
    case storageWriteFailed(String)

    var errorDescription: String? {
        switch self {
        case .securityScopeUnavailable:
            return "Không có quyền đọc tệp hoặc thư mục đã chọn từ ứng dụng Tệp. Hãy chắc chắn tệp đã tải về máy (dùng offline) rồi chọn lại."
        case .missingQuestionsJSON(let folderName):
            return "Không tìm thấy tệp 'questions.json' trong thư mục '\(folderName)'. Hãy đặt tệp JSON câu hỏi ngay trong thư mục gốc của gói."
        case .standaloneJSONRequiresFolder(let mediaPath):
            return "Bộ câu hỏi có tham chiếu tệp media ('\(mediaPath)'). Hãy chọn cả thư mục chứa 'questions.json' cùng thư mục audio/images thay vì chỉ chọn lẻ tệp JSON."
        case .pathEscapesPackage(let groupID, let field, let path):
            let location = groupID.map { "nhóm '\($0)', " } ?? ""
            return "Từ chối nhập tại \(location)trường '\(field)': tệp '\(path)' là liên kết tượng trưng hoặc thoát ra ngoài thư mục gói."
        case .missingMediaFile(let groupID, let field, let path):
            return "Thiếu tệp tại nhóm '\(groupID)', trường '\(field)': không tìm thấy '\(path)' trong thư mục đã chọn."
        case .unreadableImage(let groupID, let path):
            return "Không giải mã được hình ảnh tại nhóm '\(groupID)': tệp '\(path)' bị hỏng hoặc không đúng định dạng ảnh."
        case .unreadableAudio(let groupID, let path, let detail):
            return "Không giải mã được âm thanh tại nhóm '\(groupID)': tệp '\(path)' bị hỏng hoặc không phát được (\(detail))."
        case .storageWriteFailed(let detail):
            return "Không thể lưu bộ câu hỏi vào bộ nhớ máy (kho hiện tại được giữ nguyên): \(detail)"
        }
    }
}
