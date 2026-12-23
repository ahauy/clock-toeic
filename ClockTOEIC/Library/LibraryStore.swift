import Foundation
import Observation

/// Kho quản lý các bộ câu hỏi TOEIC offline: nạp sẵn `starter.json` trong Bundle cùng các bộ người dùng đã nhập,
/// hỗ trợ nâng cấp phiên bản an toàn và giữ nguyên media của phiên bản cũ đang dùng bởi phiên chưa kết thúc.
@MainActor
@Observable
final class LibraryStore {
    /// Danh sách các bộ câu hỏi đang hoạt động (mỗi `packID` chỉ giữ phiên bản kích hoạt cao nhất).
    private(set) var packs: [ContentPack] = []

    /// Thông báo lỗi tiếng Việt gần nhất để người dùng xem nguyên nhân và xử lý ngay trên màn hình Kho câu hỏi.
    var errorMessage: String?

    /// Thông báo phản hồi tích cực hoặc nhắc nhẹ (ví dụ bỏ qua bản trùng, đã nhập/nâng cấp thành công).
    private(set) var statusMessage: String?

    /// Bản nhập đã vượt qua kiểm tra ở vùng tạm, đang chờ người dùng xem trước và xác nhận kích hoạt.
    private(set) var pendingImport: StagedPackImport?

    private let storageRootURL: URL
    private let starterPack: ContentPack?
    private let starterBundleBaseURL: URL?
    private var index: PersistedLibraryIndex

    private var packsDirectoryURL: URL {
        storageRootURL.appendingPathComponent("packs", isDirectory: true)
    }

    private var stagingRootURL: URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("ClockTOEICLibraryStaging", isDirectory: true)
    }

    private var indexFileURL: URL {
        storageRootURL.appendingPathComponent("library-index.json", isDirectory: false)
    }

    /// Khởi tạo mặc định cho ứng dụng: nạp `starter.json` từ `Bundle.main` và khôi phục các bộ đã nhập trong `Application Support`.
    convenience init() {
        self.init(
            storageRootURL: Self.defaultStorageRootURL(),
            starterResourceURL: Self.locateStarterResourceURL(in: .main)
        )
    }

    /// Khởi tạo tùy biến đường dẫn lưu trữ và tệp starter (phục vụ kiểm thử cô lập và SwiftUI Preview).
    init(storageRootURL: URL, starterResourceURL: URL?) {
        self.storageRootURL = storageRootURL
        self.starterBundleBaseURL = starterResourceURL?.deletingLastPathComponent()

        if let starterResourceURL,
           let data = try? Data(contentsOf: starterResourceURL),
           let decodedStarter = try? BankEngine.decode(data) {
            self.starterPack = decodedStarter
        } else {
            self.starterPack = nil
        }

        self.index = Self.loadIndex(from: storageRootURL.appendingPathComponent("library-index.json", isDirectory: false))
        rebuildActivePacks()
    }

    // MARK: - Media Resolution

    /// Trả về đường dẫn tệp media cục bộ (`audio/...` hoặc `images/...`) theo đúng `packID` và `version` của câu hỏi đã rút.
    /// Ngay cả khi bộ đề đã được nâng cấp lên phiên bản mới, phiên đang mở vẫn đọc đúng media của phiên bản cũ đã lưu.
    func mediaURL(for question: DrawnQuestion, path: String) -> URL {
        let safeRelativePath = Self.sanitizeRelativeMediaPath(path)
        let versionedURL = packVersionDirectoryURL(packID: question.packID, version: question.version)
            .appendingPathComponent(safeRelativePath, isDirectory: false)

        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: versionedURL.path) {
            return versionedURL
        }

        if let starterBundleBaseURL {
            let bundleSiblingURL = starterBundleBaseURL.appendingPathComponent(safeRelativePath, isDirectory: false)
            if fileManager.fileExists(atPath: bundleSiblingURL.path) {
                return bundleSiblingURL
            }
        }

        if let bundleRootURL = Bundle.main.resourceURL {
            let bundleMediaURL = bundleRootURL.appendingPathComponent(safeRelativePath, isDirectory: false)
            if fileManager.fileExists(atPath: bundleMediaURL.path) {
                return bundleMediaURL
            }
        }

        return versionedURL
    }

    // MARK: - Computed Helpers

    /// Tổng số câu hỏi khả dụng trên toàn bộ kho hiện hành.
    var totalAvailableQuestions: Int {
        packs.reduce(0) { $0 + $1.totalQuestionCount }
    }

    /// Phân bố số lượng câu hỏi theo từng Part (`1...7`).
    var questionCountsByPart: [Int: Int] {
        (try? BankEngine.questionCountsByPart(in: packs)) ?? [:]
    }

    /// Cho biết bộ mẫu `starter.json` trong Bundle đang bị ẩn/xóa và có thể khôi phục lại không.
    var canRestoreStarterPack: Bool {
        guard let starterPack else { return false }
        let hasActiveSameID = packs.contains { $0.packID == starterPack.packID }
        return !hasActiveSameID && index.hiddenBundledPackIDs.contains(starterPack.packID)
    }

    /// Kiểm tra bộ câu hỏi có phải bản starter mặc định đi kèm ứng dụng (chưa bị ghi đè bởi bản nhập mới hơn) hay không.
    func isBundledStarter(_ pack: ContentPack) -> Bool {
        guard let starterPack else { return false }
        let isImportedOnDisk = index.activeVersionsByPackID[pack.packID] == pack.version
        return !isImportedOnDisk && pack.packID == starterPack.packID && pack.version == starterPack.version
    }

    /// Kiểm tra một bộ câu hỏi có đang được bảo vệ bởi phiên báo thức chưa kết thúc hay không.
    /// Chấp nhận cả định danh theo `packID` (ví dụ `"office-basics"`) lẫn định danh kèm phiên bản (`"office-basics@1"`, `"office-basics:1"`).
    func isPackProtected(_ pack: ContentPack, protectedIDs: Set<String>) -> Bool {
        if isVersionProtected(packID: pack.packID, version: pack.version, protectedIDs: protectedIDs) {
            return true
        }
        let archived = index.archivedVersionsByPackID[pack.packID] ?? []
        return archived.contains { oldVer in
            isVersionProtected(packID: pack.packID, version: oldVer, protectedIDs: protectedIDs)
        }
    }

    func isVersionProtected(packID: String, version: Int, protectedIDs: Set<String>) -> Bool {
        guard !protectedIDs.isEmpty else { return false }
        if protectedIDs.contains(packID) { return true }
        let candidates = [
            "\(packID)@\(version)",
            "\(packID):\(version)",
            "\(packID)#\(version)",
            "\(packID)/v\(version)",
            "\(packID)/\(version)"
        ]
        return candidates.contains(where: protectedIDs.contains)
    }

    /// Số lượng thư mục phiên bản cũ đang được giữ tạm trên đĩa để phục vụ phiên báo thức chưa đóng.
    var retainedArchivedVersionCount: Int {
        index.archivedVersionsByPackID.values.reduce(0) { $0 + $1.count }
    }

    // MARK: - Import, Preview & Upgrade Lifecycle

    /// Xử lý kết quả trả về từ `.fileImporter` của SwiftUI.
    func handleFileImporterResult(_ result: Result<URL, any Error>) {
        switch result {
        case .success(let selectedURL):
            prepareImport(from: selectedURL)
        case .failure(let error):
            errorMessage = "Không mở được tệp đã chọn: \(error.localizedDescription)"
        }
    }

    /// Đọc gói câu hỏi vào vùng tạm, xác thực schema v1 và giải mã thử toàn bộ ảnh/audio trước khi mở bảng xem trước.
    func prepareImport(from selectedURL: URL) {
        cancelPendingImport()
        errorMessage = nil
        statusMessage = nil

        do {
            let outcome = try LibraryImporter.stagePackage(
                from: selectedURL,
                existingPacks: packs,
                stagingParentDirectory: stagingRootURL
            )

            if let duplicate = outcome.duplicatePack {
                statusMessage = "Bộ '\(duplicate.title)' (v\(duplicate.version)) đã có trong kho với nội dung giống hệt — không nhân bản câu hỏi."
                return
            }

            pendingImport = outcome.staged
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// Hủy bản đang xem trước và dọn sạch vùng tạm, giữ nguyên kho hiện tại.
    func cancelPendingImport() {
        if let staged = pendingImport {
            try? FileManager.default.removeItem(at: staged.stagingDirectory)
        }
        pendingImport = nil
    }

    /// Kích hoạt nguyên tử bộ câu hỏi đang xem trước vào `Application Support`.
    /// Nếu đây là bản nâng cấp (`v2 > v1`) và `v1` đang nằm trong `protectedIDs`, thư mục media của `v1` được giữ lại cho đến khi phiên đóng.
    func confirmPendingImport(protectedIDs: Set<String> = []) {
        guard let staged = pendingImport else { return }

        let fileManager = FileManager.default
        let incoming = staged.pack
        let destinationDir = packVersionDirectoryURL(packID: incoming.packID, version: incoming.version)
        let packParentDir = destinationDir.deletingLastPathComponent()

        var updatedIndex = index
        let previousDiskVersion = updatedIndex.activeVersionsByPackID[incoming.packID]
        let keepPreviousDiskFiles: Bool = {
            guard let previousDiskVersion, previousDiskVersion != incoming.version else { return false }
            return isVersionProtected(packID: incoming.packID, version: previousDiskVersion, protectedIDs: protectedIDs)
        }()

        if let previousDiskVersion, previousDiskVersion != incoming.version, keepPreviousDiskFiles {
            var archived = updatedIndex.archivedVersionsByPackID[incoming.packID] ?? []
            if !archived.contains(previousDiskVersion) {
                archived.append(previousDiskVersion)
                archived.sort()
            }
            updatedIndex.archivedVersionsByPackID[incoming.packID] = archived
        }

        updatedIndex.activeVersionsByPackID[incoming.packID] = incoming.version
        updatedIndex.hiddenBundledPackIDs.remove(incoming.packID)
        if !updatedIndex.packOrder.contains(incoming.packID) {
            updatedIndex.packOrder.append(incoming.packID)
        }

        do {
            try fileManager.createDirectory(at: packParentDir, withIntermediateDirectories: true)
            if fileManager.fileExists(atPath: destinationDir.path) {
                try fileManager.removeItem(at: destinationDir)
            }
            try fileManager.moveItem(at: staged.stagingDirectory, to: destinationDir)

            do {
                try saveIndex(updatedIndex)
            } catch {
                // Rollback thư mục vừa chuyển nếu ghi chỉ mục thất bại để bảo toàn kho cũ.
                try? fileManager.removeItem(at: destinationDir)
                throw error
            }

            if let previousDiskVersion, previousDiskVersion != incoming.version, !keepPreviousDiskFiles {
                let oldDir = packVersionDirectoryURL(packID: incoming.packID, version: previousDiskVersion)
                try? fileManager.removeItem(at: oldDir)
            }

            self.index = updatedIndex
            self.pendingImport = nil
            self.errorMessage = nil
            rebuildActivePacks()
            pruneArchivedVersions(protectedIDs: protectedIDs)

            if let prev = staged.previousVersion {
                let note = keepPreviousDiskFiles ? " (vẫn giữ media v\(prev) cho phiên đang mở)" : ""
                statusMessage = "Đã nâng cấp '\(incoming.title)' từ v\(prev) lên v\(incoming.version)\(note)."
            } else {
                statusMessage = "Đã nhập '\(incoming.title)' (v\(incoming.version) · \(incoming.totalQuestionCount) câu)."
            }
        } catch {
            errorMessage = LibraryImportError.storageWriteFailed(error.localizedDescription).errorDescription
        }
    }

    // MARK: - Deletion, Starter Recovery & Archived Cleanup

    /// Xóa một bộ câu hỏi khỏi kho hiện hành, từ chối nếu bộ đó thuộc `protectedIDs` (đang phục vụ một phiên chưa kết thúc).
    func deletePack(_ pack: ContentPack, protectedIDs: Set<String> = []) {
        errorMessage = nil
        statusMessage = nil

        guard !isPackProtected(pack, protectedIDs: protectedIDs) else {
            errorMessage = "Bộ '\(pack.title)' đang được dùng trong phiên báo thức chưa kết thúc. Chỉ có thể xóa sau khi hoàn thành hoặc hủy phiên."
            return
        }

        var updatedIndex = index
        let hadImportedVersion = updatedIndex.activeVersionsByPackID.removeValue(forKey: pack.packID)
        updatedIndex.packOrder.removeAll { $0 == pack.packID }

        if starterPack?.packID == pack.packID {
            updatedIndex.hiddenBundledPackIDs.insert(pack.packID)
        }

        // Chỉ xóa các thư mục phiên bản lưu trữ không còn nằm trong protectedIDs.
        let archivedVersions = updatedIndex.archivedVersionsByPackID[pack.packID] ?? []
        let stillProtectedArchived = archivedVersions.filter {
            isVersionProtected(packID: pack.packID, version: $0, protectedIDs: protectedIDs)
        }
        if stillProtectedArchived.isEmpty {
            updatedIndex.archivedVersionsByPackID.removeValue(forKey: pack.packID)
        } else {
            updatedIndex.archivedVersionsByPackID[pack.packID] = stillProtectedArchived
        }

        do {
            try saveIndex(updatedIndex)
            self.index = updatedIndex

            if let removedVersion = hadImportedVersion,
               !isVersionProtected(packID: pack.packID, version: removedVersion, protectedIDs: protectedIDs) {
                let dir = packVersionDirectoryURL(packID: pack.packID, version: removedVersion)
                try? FileManager.default.removeItem(at: dir)
            }

            for oldVer in archivedVersions where !stillProtectedArchived.contains(oldVer) {
                let oldDir = packVersionDirectoryURL(packID: pack.packID, version: oldVer)
                try? FileManager.default.removeItem(at: oldDir)
            }

            if updatedIndex.activeVersionsByPackID[pack.packID] == nil && stillProtectedArchived.isEmpty {
                let parentDir = packsDirectoryURL.appendingPathComponent(pack.packID, isDirectory: true)
                try? FileManager.default.removeItem(at: parentDir)
            }

            rebuildActivePacks()
            statusMessage = "Đã xóa bộ '\(pack.title)'."
        } catch {
            errorMessage = LibraryImportError.storageWriteFailed(error.localizedDescription).errorDescription
        }
    }

    /// Khôi phục lại bộ mẫu `starter.json` đi kèm ứng dụng nếu trước đó người dùng đã xóa.
    func restoreStarterPack() {
        guard let starterPack else { return }
        var updatedIndex = index
        updatedIndex.hiddenBundledPackIDs.remove(starterPack.packID)
        do {
            try saveIndex(updatedIndex)
            self.index = updatedIndex
            self.errorMessage = nil
            rebuildActivePacks()
            statusMessage = "Đã khôi phục bộ câu mẫu '\(starterPack.title)'."
        } catch {
            errorMessage = LibraryImportError.storageWriteFailed(error.localizedDescription).errorDescription
        }
    }

    /// Dọn dẹp các thư mục phiên bản cũ trên đĩa sau khi phiên báo thức tham chiếu chúng đã đóng (`protectedIDs` không còn giữ).
    func pruneArchivedVersions(protectedIDs: Set<String>) {
        guard !index.archivedVersionsByPackID.isEmpty else { return }

        var updatedIndex = index
        var removedDirs: [URL] = []
        var didMutate = false

        for (packID, versions) in index.archivedVersionsByPackID {
            var remaining: [Int] = []
            for ver in versions {
                if isVersionProtected(packID: packID, version: ver, protectedIDs: protectedIDs) {
                    remaining.append(ver)
                } else {
                    removedDirs.append(packVersionDirectoryURL(packID: packID, version: ver))
                    didMutate = true
                }
            }

            if remaining.isEmpty {
                updatedIndex.archivedVersionsByPackID.removeValue(forKey: packID)
            } else {
                updatedIndex.archivedVersionsByPackID[packID] = remaining
            }
        }

        guard didMutate else { return }
        if (try? saveIndex(updatedIndex)) != nil {
            self.index = updatedIndex
            for dir in removedDirs {
                try? FileManager.default.removeItem(at: dir)
            }
        }
    }

    func clearError() {
        errorMessage = nil
    }

    func clearStatusMessage() {
        statusMessage = nil
    }

    // MARK: - Persistence Internals

    private func rebuildActivePacks() {
        var loadedByID: [String: ContentPack] = [:]
        var displayOrder: [String] = []

        if let starterPack, !index.hiddenBundledPackIDs.contains(starterPack.packID) {
            loadedByID[starterPack.packID] = starterPack
            displayOrder.append(starterPack.packID)
        }

        let orderedIDs = index.packOrder + index.activeVersionsByPackID.keys.sorted().filter {
            !index.packOrder.contains($0)
        }

        for packID in orderedIDs {
            guard let activeVersion = index.activeVersionsByPackID[packID] else { continue }
            let jsonURL = packVersionDirectoryURL(packID: packID, version: activeVersion)
                .appendingPathComponent("questions.json", isDirectory: false)

            guard let data = try? Data(contentsOf: jsonURL),
                  let decoded = try? BankEngine.decode(data) else {
                continue
            }

            if let current = loadedByID[packID] {
                if decoded.version >= current.version {
                    loadedByID[packID] = decoded
                }
            } else {
                loadedByID[packID] = decoded
                displayOrder.append(packID)
            }
        }

        self.packs = displayOrder.compactMap { loadedByID[$0] }
    }

    private func packVersionDirectoryURL(packID: String, version: Int) -> URL {
        let safePackID = BankValidator.isValidIdentifier(packID) ? packID : "invalid_pack"
        let safeVersion = max(1, version)
        return packsDirectoryURL
            .appendingPathComponent(safePackID, isDirectory: true)
            .appendingPathComponent("v\(safeVersion)", isDirectory: true)
    }

    private func saveIndex(_ newIndex: PersistedLibraryIndex) throws {
        try FileManager.default.createDirectory(at: storageRootURL, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(newIndex)
        try data.write(to: indexFileURL, options: .atomic)
    }

    private static func loadIndex(from url: URL) -> PersistedLibraryIndex {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(PersistedLibraryIndex.self, from: data) else {
            return PersistedLibraryIndex()
        }
        return decoded
    }

    private static func defaultStorageRootURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport
            .appendingPathComponent("ClockTOEIC", isDirectory: true)
            .appendingPathComponent("ContentPacks", isDirectory: true)
    }

    private static func locateStarterResourceURL(in bundle: Bundle) -> URL? {
        if let direct = bundle.url(forResource: "starter", withExtension: "json") {
            return direct
        }
        for subdir in ["Data", "Resources", "Bank"] {
            if let nested = bundle.url(forResource: "starter", withExtension: "json", subdirectory: subdir) {
                return nested
            }
        }
        return nil
    }

    private static func sanitizeRelativeMediaPath(_ rawPath: String) -> String {
        let normalized = rawPath.replacingOccurrences(of: "\\", with: "/")
        let safeComponents = normalized
            .split(separator: "/")
            .filter { !$0.isEmpty && $0 != "." && $0 != ".." }
        return safeComponents.joined(separator: "/")
    }
}
