import Foundation

/// Động cơ giải mã, kiểm tra hợp đồng v1 và rút ngẫu nhiên đủ `N` câu hỏi theo nhóm ngữ liệu (`docs/content.md`).
enum BankEngine {
    /// Phiên bản JSON Schema được hỗ trợ hiện tại.
    static let supportedSchemaVersion = 1

    /// Các lựa chọn số câu chuẩn của phiên báo thức theo đặc tả R02.
    static let supportedSessionCounts: [Int] = [5, 10, 15]

    /// Giải mã JSON của một bộ câu hỏi và kiểm tra toàn bộ quy tắc hợp đồng v1.
    static func decode(_ data: Data) throws -> ContentPack {
        try BankValidator.validateRawJSONObject(data)

        let pack: ContentPack
        do {
            pack = try JSONDecoder().decode(ContentPack.self, from: data)
        } catch let decodingError as DecodingError {
            throw BankValidator.mapDecodingError(decodingError, rawData: data)
        } catch {
            throw BankError.invalidJSON(error.localizedDescription)
        }

        try validate(pack)
        return pack
    }

    /// Kiểm tra tính hợp lệ của một `ContentPack` theo hợp đồng v1.
    static func validate(_ pack: ContentPack) throws {
        try BankValidator.validate(pack)
    }

    /// Rút ngẫu nhiên đúng `count` câu hỏi theo từng nhóm nguyên vẹn bằng nguồn ngẫu nhiên hệ thống.
    static func draw(from packs: [ContentPack], count: Int) throws -> [DrawnQuestion] {
        var generator = SystemRandomNumberGenerator()
        return try draw(from: packs, count: count, using: &generator)
    }

    /// Rút ngẫu nhiên đúng `count` câu hỏi theo từng nhóm nguyên vẹn với nguồn ngẫu nhiên truyền vào (phục vụ kiểm thử cố định seed).
    ///
    /// Thuật toán bám đúng `docs/content.md`:
    /// 1. Chọn phiên bản đang hoạt động (version cao nhất) cho mỗi `packID` và xác thực từng bộ.
    /// 2. Trộn ngẫu nhiên danh sách nhóm ngữ liệu.
    /// 3. Quy hoạch động 0/1 (Subset-Sum) từ `count` giảm về `k` để tìm tổ hợp nhóm có tổng số câu đúng bằng `count` mà không lặp nhóm, không cắt rời câu trong cùng ngữ liệu.
    /// 4. Bảo toàn thứ tự câu trong từng nhóm và không xáo thứ tự phương án A/B/C/D.
    static func draw<R: RandomNumberGenerator>(
        from packs: [ContentPack],
        count: Int,
        using generator: inout R
    ) throws -> [DrawnQuestion] {
        guard count > 0 else {
            throw BankError.invalidQuestionCount(count)
        }

        let resolvedPacks = try activePacks(from: packs)
        guard !resolvedPacks.isEmpty else {
            throw BankError.emptyBank
        }

        var candidates: [GroupCandidate] = []
        var totalQuestions = 0

        for pack in resolvedPacks {
            for group in pack.groups {
                totalQuestions += group.questions.count
                candidates.append(
                    GroupCandidate(
                        packID: pack.packID,
                        version: pack.version,
                        group: group
                    )
                )
            }
        }

        guard totalQuestions > 0 else {
            throw BankError.emptyBank
        }

        guard totalQuestions >= count else {
            throw BankError.insufficientQuestions(requested: count, available: totalQuestions)
        }

        candidates.shuffle(using: &generator)

        guard let selectedIndices = findExactSubsetIndices(in: candidates, targetCount: count) else {
            let sortedSizes = candidates.map { $0.group.questions.count }.sorted()
            throw BankError.cannotCombineExactCount(
                requested: count,
                availableQuestions: totalQuestions,
                groupSizes: sortedSizes
            )
        }

        var result: [DrawnQuestion] = []
        result.reserveCapacity(count)

        for index in selectedIndices {
            let chosen = candidates[index]
            for question in chosen.group.questions {
                result.append(
                    DrawnQuestion(
                        packID: chosen.packID,
                        version: chosen.version,
                        group: chosen.group,
                        question: question
                    )
                )
            }
        }

        return result
    }

    /// Kiểm tra nhanh tại thời điểm đặt báo thức xem kho hiện tại có thể ghép vừa đúng `count` câu hợp lệ hay không.
    static func canDraw(from packs: [ContentPack], count: Int) -> Bool {
        guard count > 0, let resolvedPacks = try? activePacks(from: packs), !resolvedPacks.isEmpty else {
            return false
        }

        let candidates = resolvedPacks.flatMap { pack in
            pack.groups.map { GroupCandidate(packID: pack.packID, version: pack.version, group: $0) }
        }

        let totalQuestions = candidates.reduce(0) { $0 + $1.group.questions.count }
        guard totalQuestions >= count else {
            return false
        }

        return findExactSubsetIndices(in: candidates, targetCount: count) != nil
    }

    /// Lọc ra phiên bản đang hoạt động (cao nhất) cho từng `packID` và xác thực toàn bộ gói được chọn (`docs/content.md` · D03).
    /// Nếu có hai gói cùng `packID` và cùng `version`: giống hệt thì gộp làm một, khác nội dung thì báo lỗi xung đột.
    static func activePacks(from packs: [ContentPack]) throws -> [ContentPack] {
        guard !packs.isEmpty else { return [] }

        var orderedPackIDs: [String] = []
        var latestByPackID: [String: ContentPack] = [:]

        for pack in packs {
            try validate(pack)

            if let current = latestByPackID[pack.packID] {
                if pack.version > current.version {
                    latestByPackID[pack.packID] = pack
                } else if pack.version == current.version && pack != current {
                    throw BankError.conflictingSameVersion(packID: pack.packID, version: pack.version)
                }
            } else {
                orderedPackIDs.append(pack.packID)
                latestByPackID[pack.packID] = pack
            }
        }

        return orderedPackIDs.compactMap { latestByPackID[$0] }
    }

    /// Đánh giá quy tắc phiên bản khi nhập một bộ câu hỏi mới so với danh sách bộ đang có trong kho (`docs/content.md` · D03).
    static func checkImportVersion(
        incoming: ContentPack,
        against existing: [ContentPack]
    ) throws -> BankVersionDecision {
        try validate(incoming)

        let matching = existing.filter { $0.packID == incoming.packID }
        guard let highestExisting = matching.max(by: { $0.version < $1.version }) else {
            return .insertNew
        }

        if incoming.version < highestExisting.version {
            throw BankError.lowerPackVersion(
                packID: incoming.packID,
                incomingVersion: incoming.version,
                currentVersion: highestExisting.version
            )
        }

        if incoming.version == highestExisting.version {
            if incoming == highestExisting {
                return .ignoreIdenticalDuplicate
            }
            throw BankError.conflictingSameVersion(packID: incoming.packID, version: incoming.version)
        }

        return .upgrade(previousVersion: highestExisting.version)
    }

    /// Trả về danh sách đường dẫn media tương đối duy nhất được tham chiếu trong bộ câu hỏi (giữ thứ tự xuất hiện).
    static func referencedMediaPaths(in pack: ContentPack) -> [String] {
        var seen = Set<String>()
        var ordered: [String] = []

        for group in pack.groups {
            if let audio = group.audio, seen.insert(audio).inserted {
                ordered.append(audio)
            }
            if let images = group.images {
                for image in images where seen.insert(image).inserted {
                    ordered.append(image)
                }
            }
        }

        return ordered
    }

    /// Thống kê số lượng câu hỏi khả dụng theo từng Part (1...7) trên các phiên bản bộ đề đang hoạt động.
    static func questionCountsByPart(in packs: [ContentPack]) throws -> [Int: Int] {
        let resolved = try activePacks(from: packs)
        var counts: [Int: Int] = [:]
        for pack in resolved {
            for group in pack.groups {
                counts[group.part, default: 0] += group.questions.count
            }
        }
        return counts
    }

    // MARK: - Private Subset-Sum Solver

    private struct GroupCandidate {
        let packID: String
        let version: Int
        let group: QuestionGroup
    }

    private static func findExactSubsetIndices(
        in candidates: [GroupCandidate],
        targetCount: Int
    ) -> [Int]? {
        var reachable = Array<[Int]?>(repeating: nil, count: targetCount + 1)
        reachable[0] = []

        for (index, candidate) in candidates.enumerated() {
            let groupSize = candidate.group.questions.count
            guard groupSize > 0, groupSize <= targetCount else { continue }

            for sum in stride(from: targetCount, through: groupSize, by: -1) {
                if reachable[sum] == nil, let prefix = reachable[sum - groupSize] {
                    reachable[sum] = prefix + [index]
                }
            }

            if let exact = reachable[targetCount] {
                return exact
            }
        }

        return reachable[targetCount]
    }
}
