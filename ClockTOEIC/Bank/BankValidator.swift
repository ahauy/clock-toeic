import Foundation

/// Bộ kiểm tra nghiêm ngặt hợp đồng JSON Schema v1 (`docs/data/bank.schema.json` & `docs/content.md`).
enum BankValidator {
    private static let allowedRootKeys: Set<String> = [
        "schemaVersion", "packID", "version", "title", "groups"
    ]

    private static let allowedGroupKeys: Set<String> = [
        "id", "part", "audio", "images", "passages", "transcript", "questions"
    ]

    private static let allowedQuestionKeys: Set<String> = [
        "id", "prompt", "choices", "answer", "explanationVi"
    ]

    /// Kiểm tra cấu trúc JSON thô trước khi decode sang `ContentPack` nhằm chặn trường lạ (`additionalProperties: false`)
    /// và chặn giá trị `null` tường minh trên các trường tùy chọn theo đúng JSON Schema Draft 2020-12.
    static func validateRawJSONObject(_ data: Data) throws {
        guard !data.isEmpty else {
            throw BankError.invalidJSON("Dữ liệu rỗng.")
        }

        let rawObject: Any
        do {
            rawObject = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        } catch {
            throw BankError.invalidJSON(error.localizedDescription)
        }

        guard let root = rawObject as? [String: Any] else {
            throw BankError.validation(
                BankValidationIssue(
                    groupID: nil,
                    questionID: nil,
                    field: "root",
                    reason: .typeMismatch("gốc JSON phải là một object")
                )
            )
        }

        for key in root.keys.sorted() {
            if !allowedRootKeys.contains(key) {
                throw BankError.validation(
                    BankValidationIssue(groupID: nil, questionID: nil, field: key, reason: .unknownField)
                )
            }
            if root[key] is NSNull {
                throw BankError.validation(
                    BankValidationIssue(groupID: nil, questionID: nil, field: key, reason: .nullValueNotAllowed)
                )
            }
        }

        for requiredRootKey in ["schemaVersion", "packID", "version", "title", "groups"] where root[requiredRootKey] == nil {
            throw BankError.validation(
                BankValidationIssue(
                    groupID: nil,
                    questionID: nil,
                    field: requiredRootKey,
                    reason: .typeMismatch("thiếu trường bắt buộc '\(requiredRootKey)'")
                )
            )
        }

        guard let rawGroups = root["groups"] as? [Any] else {
            throw BankError.validation(
                BankValidationIssue(
                    groupID: nil,
                    questionID: nil,
                    field: "groups",
                    reason: .typeMismatch("'groups' phải là một mảng")
                )
            )
        }

        for (groupIndex, rawGroupElement) in rawGroups.enumerated() {
            guard let rawGroup = rawGroupElement as? [String: Any] else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: "#\(groupIndex)",
                        questionID: nil,
                        field: "groups[\(groupIndex)]",
                        reason: .typeMismatch("mỗi phần tử trong 'groups' phải là object")
                    )
                )
            }

            let groupID = (rawGroup["id"] as? String) ?? "#\(groupIndex)"

            for key in rawGroup.keys.sorted() {
                if !allowedGroupKeys.contains(key) {
                    throw BankError.validation(
                        BankValidationIssue(groupID: groupID, questionID: nil, field: key, reason: .unknownField)
                    )
                }
                if rawGroup[key] is NSNull {
                    throw BankError.validation(
                        BankValidationIssue(groupID: groupID, questionID: nil, field: key, reason: .nullValueNotAllowed)
                    )
                }
            }

            for requiredGroupKey in ["id", "part", "questions"] where rawGroup[requiredGroupKey] == nil {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: groupID,
                        questionID: nil,
                        field: requiredGroupKey,
                        reason: .typeMismatch("thiếu trường bắt buộc '\(requiredGroupKey)'")
                    )
                )
            }

            if let rawImages = rawGroup["images"] as? [Any], rawImages.contains(where: { $0 is NSNull }) {
                throw BankError.validation(
                    BankValidationIssue(groupID: groupID, questionID: nil, field: "images", reason: .nullValueNotAllowed)
                )
            }

            if let rawPassages = rawGroup["passages"] as? [Any], rawPassages.contains(where: { $0 is NSNull }) {
                throw BankError.validation(
                    BankValidationIssue(groupID: groupID, questionID: nil, field: "passages", reason: .nullValueNotAllowed)
                )
            }

            guard let rawQuestions = rawGroup["questions"] as? [Any] else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: groupID,
                        questionID: nil,
                        field: "questions",
                        reason: .typeMismatch("'questions' phải là một mảng")
                    )
                )
            }

            for (questionIndex, rawQuestionElement) in rawQuestions.enumerated() {
                guard let rawQuestion = rawQuestionElement as? [String: Any] else {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: groupID,
                            questionID: "#\(questionIndex)",
                            field: "questions[\(questionIndex)]",
                            reason: .typeMismatch("mỗi phần tử trong 'questions' phải là object")
                        )
                    )
                }

                let questionID = (rawQuestion["id"] as? String) ?? "#\(questionIndex)"

                for key in rawQuestion.keys.sorted() {
                    if !allowedQuestionKeys.contains(key) {
                        throw BankError.validation(
                            BankValidationIssue(
                                groupID: groupID,
                                questionID: questionID,
                                field: key,
                                reason: .unknownField
                            )
                        )
                    }
                    if rawQuestion[key] is NSNull {
                        throw BankError.validation(
                            BankValidationIssue(
                                groupID: groupID,
                                questionID: questionID,
                                field: key,
                                reason: .nullValueNotAllowed
                            )
                        )
                    }
                }

                for requiredQuestionKey in ["id", "choices", "answer"] where rawQuestion[requiredQuestionKey] == nil {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: groupID,
                            questionID: questionID,
                            field: requiredQuestionKey,
                            reason: .typeMismatch("thiếu trường bắt buộc '\(requiredQuestionKey)'")
                        )
                    )
                }

                if let rawChoices = rawQuestion["choices"] as? [Any], rawChoices.contains(where: { $0 is NSNull }) {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: groupID,
                            questionID: questionID,
                            field: "choices",
                            reason: .nullValueNotAllowed
                        )
                    )
                }
            }
        }
    }

    /// Kiểm tra toàn diện một `ContentPack` đã khởi tạo trong bộ nhớ theo hợp đồng v1.
    static func validate(_ pack: ContentPack) throws {
        guard pack.schemaVersion == 1 else {
            throw BankError.validation(
                BankValidationIssue(
                    groupID: nil,
                    questionID: nil,
                    field: "schemaVersion",
                    reason: .unsupportedSchemaVersion(pack.schemaVersion)
                )
            )
        }

        guard isValidIdentifier(pack.packID) else {
            throw BankError.validation(
                BankValidationIssue(
                    groupID: nil,
                    questionID: nil,
                    field: "packID",
                    reason: .invalidIdentifier(pack.packID)
                )
            )
        }

        guard pack.version >= 1 else {
            throw BankError.validation(
                BankValidationIssue(
                    groupID: nil,
                    questionID: nil,
                    field: "version",
                    reason: .invalidVersion(pack.version)
                )
            )
        }

        guard hasNonWhitespace(pack.title) else {
            throw BankError.validation(
                BankValidationIssue(
                    groupID: nil,
                    questionID: nil,
                    field: "title",
                    reason: .blankText
                )
            )
        }

        guard !pack.groups.isEmpty else {
            throw BankError.validation(
                BankValidationIssue(
                    groupID: nil,
                    questionID: nil,
                    field: "groups",
                    reason: .emptyGroups
                )
            )
        }

        var seenGroupIDs = Set<String>()
        var seenQuestionIDs = Set<String>()

        for group in pack.groups {
            guard isValidIdentifier(group.id) else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "id",
                        reason: .invalidIdentifier(group.id)
                    )
                )
            }

            guard seenGroupIDs.insert(group.id).inserted else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "id",
                        reason: .duplicateGroupID(group.id)
                    )
                )
            }

            guard (1...7).contains(group.part) else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "part",
                        reason: .invalidPart(group.part)
                    )
                )
            }

            if let audio = group.audio, !isValidAudioPath(audio) {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "audio",
                        reason: .invalidAudioPath(audio)
                    )
                )
            }

            if let images = group.images {
                guard !images.isEmpty else {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: group.id,
                            questionID: nil,
                            field: "images",
                            reason: .emptyImages
                        )
                    )
                }
                for imagePath in images where !isValidImagePath(imagePath) {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: group.id,
                            questionID: nil,
                            field: "images",
                            reason: .invalidImagePath(imagePath)
                        )
                    )
                }
            }

            if let passages = group.passages {
                guard (1...3).contains(passages.count) else {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: group.id,
                            questionID: nil,
                            field: "passages",
                            reason: .invalidPassageCount(passages.count)
                        )
                    )
                }
                for passage in passages where !hasNonWhitespace(passage) {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: group.id,
                            questionID: nil,
                            field: "passages",
                            reason: .blankText
                        )
                    )
                }
            }

            if let transcript = group.transcript, !hasNonWhitespace(transcript) {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "transcript",
                        reason: .blankText
                    )
                )
            }

            guard !group.questions.isEmpty else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "questions",
                        reason: .emptyQuestions
                    )
                )
            }

            try validatePartGroupRequirements(group)

            let expectedChoiceCount = (group.part == 2) ? 3 : 4
            let requiresPrompt = (group.part >= 3)

            for question in group.questions {
                guard isValidIdentifier(question.id) else {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: group.id,
                            questionID: question.id,
                            field: "id",
                            reason: .invalidIdentifier(question.id)
                        )
                    )
                }

                guard seenQuestionIDs.insert(question.id).inserted else {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: group.id,
                            questionID: question.id,
                            field: "id",
                            reason: .duplicateQuestionID(question.id)
                        )
                    )
                }

                if let prompt = question.prompt {
                    guard hasNonWhitespace(prompt) else {
                        throw BankError.validation(
                            BankValidationIssue(
                                groupID: group.id,
                                questionID: question.id,
                                field: "prompt",
                                reason: .blankText
                            )
                        )
                    }
                } else if requiresPrompt {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: group.id,
                            questionID: question.id,
                            field: "prompt",
                            reason: .missingRequiredPrompt(part: group.part)
                        )
                    )
                }

                guard question.choices.count == expectedChoiceCount else {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: group.id,
                            questionID: question.id,
                            field: "choices",
                            reason: .invalidChoiceCount(
                                part: group.part,
                                actual: question.choices.count,
                                expected: expectedChoiceCount
                            )
                        )
                    )
                }

                for choice in question.choices where !hasNonWhitespace(choice) {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: group.id,
                            questionID: question.id,
                            field: "choices",
                            reason: .blankText
                        )
                    )
                }

                guard Set(question.choices).count == question.choices.count else {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: group.id,
                            questionID: question.id,
                            field: "choices",
                            reason: .duplicateChoices
                        )
                    )
                }

                guard (0..<question.choices.count).contains(question.answer) else {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: group.id,
                            questionID: question.id,
                            field: "answer",
                            reason: .answerOutOfRange(
                                answer: question.answer,
                                choiceCount: question.choices.count
                            )
                        )
                    )
                }

                if let explanationVi = question.explanationVi, !hasNonWhitespace(explanationVi) {
                    throw BankError.validation(
                        BankValidationIssue(
                            groupID: group.id,
                            questionID: question.id,
                            field: "explanationVi",
                            reason: .blankText
                        )
                    )
                }
            }
        }
    }

    // MARK: - Part-Specific Rules

    private static func validatePartGroupRequirements(_ group: QuestionGroup) throws {
        switch group.part {
        case 1:
            guard group.audio != nil else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "audio",
                        reason: .missingRequiredMedia(part: 1, field: "audio")
                    )
                )
            }
            guard group.images != nil else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "images",
                        reason: .missingRequiredMedia(part: 1, field: "images")
                    )
                )
            }
            guard group.questions.count == 1 else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "questions",
                        reason: .unexpectedQuestionCount(part: 1, actual: group.questions.count, expected: 1)
                    )
                )
            }

        case 2:
            guard group.audio != nil else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "audio",
                        reason: .missingRequiredMedia(part: 2, field: "audio")
                    )
                )
            }
            guard group.questions.count == 1 else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "questions",
                        reason: .unexpectedQuestionCount(part: 2, actual: group.questions.count, expected: 1)
                    )
                )
            }

        case 3, 4:
            guard group.audio != nil else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "audio",
                        reason: .missingRequiredMedia(part: group.part, field: "audio")
                    )
                )
            }

        case 5:
            guard group.questions.count == 1 else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "questions",
                        reason: .unexpectedQuestionCount(part: 5, actual: group.questions.count, expected: 1)
                    )
                )
            }

        case 6, 7:
            guard group.passages != nil else {
                throw BankError.validation(
                    BankValidationIssue(
                        groupID: group.id,
                        questionID: nil,
                        field: "passages",
                        reason: .missingRequiredMedia(part: group.part, field: "passages")
                    )
                )
            }

        default:
            break
        }
    }

    // MARK: - Lexical & Path Guards

    /// Khớp chính xác `^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$` (chỉ ký tự ASCII).
    static func isValidIdentifier(_ value: String) -> Bool {
        let utf8 = Array(value.utf8)
        guard (1...64).contains(utf8.count) else { return false }
        guard isASCIIAlphanumeric(utf8[0]) else { return false }
        for byte in utf8.dropFirst() {
            if !isASCIIAlphanumeric(byte) && byte != UInt8(ascii: "_") && byte != UInt8(ascii: "-") {
                return false
            }
        }
        return true
    }

    /// Khớp chính xác `^audio/[a-zA-Z0-9_-]+\.(mp3|m4a)$`.
    static func isValidAudioPath(_ path: String) -> Bool {
        validateMediaRelativePath(path, folder: "audio", allowedExtensions: ["mp3", "m4a"])
    }

    /// Khớp chính xác `^images/[a-zA-Z0-9_-]+\.(png|jpg|jpeg)$`.
    static func isValidImagePath(_ path: String) -> Bool {
        validateMediaRelativePath(path, folder: "images", allowedExtensions: ["png", "jpg", "jpeg"])
    }

    private static func validateMediaRelativePath(
        _ path: String,
        folder: String,
        allowedExtensions: Set<String>
    ) -> Bool {
        let prefix = "\(folder)/"
        guard path.hasPrefix(prefix) else { return false }
        let remainder = String(path.dropFirst(prefix.count))
        guard !remainder.contains("/") && !remainder.contains("\\") else { return false }

        let parts = remainder.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return false }

        let stem = parts[0]
        let ext = String(parts[1])
        guard !stem.isEmpty, allowedExtensions.contains(ext) else { return false }

        for byte in stem.utf8 {
            if !isASCIIAlphanumeric(byte) && byte != UInt8(ascii: "_") && byte != UInt8(ascii: "-") {
                return false
            }
        }
        return true
    }

    private static func isASCIIAlphanumeric(_ byte: UInt8) -> Bool {
        (byte >= UInt8(ascii: "A") && byte <= UInt8(ascii: "Z"))
            || (byte >= UInt8(ascii: "a") && byte <= UInt8(ascii: "z"))
            || (byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9"))
    }

    private static func hasNonWhitespace(_ text: String) -> Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Ánh xạ `DecodingError` của `JSONDecoder` sang `BankError.validation` có địa chỉ nhóm/câu/trường rõ ràng.
    static func mapDecodingError(_ error: DecodingError, rawData: Data) -> BankError {
        let rawRoot = (try? JSONSerialization.jsonObject(with: rawData)) as? [String: Any]
        let rawGroups = rawRoot?["groups"] as? [[String: Any]]

        let path: [CodingKey]
        let detail: String
        switch error {
        case .typeMismatch(_, let context),
             .valueNotFound(_, let context),
             .keyNotFound(_, let context),
             .dataCorrupted(let context):
            path = context.codingPath
            detail = context.debugDescription
        @unknown default:
            return .invalidJSON(error.localizedDescription)
        }

        var groupID: String?
        var questionID: String?
        var groupDict: [String: Any]?

        if path.count >= 2, path[0].stringValue == "groups", let gIdx = path[1].intValue {
            if let rawGroups, rawGroups.indices.contains(gIdx) {
                groupDict = rawGroups[gIdx]
                groupID = (rawGroups[gIdx]["id"] as? String) ?? "#\(gIdx)"
            } else {
                groupID = "#\(gIdx)"
            }
        }

        if path.count >= 4, path[2].stringValue == "questions", let qIdx = path[3].intValue {
            if let rawQuestions = groupDict?["questions"] as? [[String: Any]], rawQuestions.indices.contains(qIdx) {
                questionID = (rawQuestions[qIdx]["id"] as? String) ?? "#\(qIdx)"
            } else {
                questionID = "#\(qIdx)"
            }
        }

        let fieldName = path.last?.stringValue ?? "root"
        return .validation(
            BankValidationIssue(
                groupID: groupID,
                questionID: questionID,
                field: fieldName,
                reason: .typeMismatch(detail)
            )
        )
    }
}
