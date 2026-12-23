import Foundation
import Testing
@testable import ClockTOEIC

/// Bộ sinh số ngẫu nhiên tất định (SplitMix64) dùng riêng cho kiểm thử song song không phụ thuộc trạng thái toàn cục.
private struct SeededRNG: RandomNumberGenerator, Sendable {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

@Suite("BankEngine · Hợp đồng JSON v1 và bộ rút đề 7 Part")
struct BankTests {

    // MARK: - D01 · Giải mã & Kiểm tra hợp đồng 7 Part

    @Test("D01 · Giải mã thành công gói 5 câu Part 5 chuẩn sample.json")
    func decodeSamplePart5Pack() throws {
        let json = """
        {
          "schemaVersion": 1,
          "packID": "office-basics",
          "version": 1,
          "title": "Office basics · 5 câu Part 5",
          "groups": [
            {
              "id": "g01",
              "part": 5,
              "questions": [
                {
                  "id": "q01",
                  "prompt": "All visitors must _____ at the front desk.",
                  "choices": ["register", "registration", "registered", "registering"],
                  "answer": 0,
                  "explanationVi": "Sau must dùng động từ nguyên mẫu."
                }
              ]
            },
            {
              "id": "g02",
              "part": 5,
              "questions": [
                {
                  "id": "q02",
                  "prompt": "The workshop has been postponed _____ Friday.",
                  "choices": ["among", "until", "during", "between"],
                  "answer": 1
                }
              ]
            }
          ]
        }
        """

        let pack = try BankEngine.decode(Data(json.utf8))
        #expect(pack.schemaVersion == 1)
        #expect(pack.packID == "office-basics")
        #expect(pack.version == 1)
        #expect(pack.totalQuestionCount == 2)
        #expect(BankEngine.referencedMediaPaths(in: pack).isEmpty)

        let firstGroup = try #require(pack.groups.first)
        let firstQuestion = try #require(firstGroup.questions.first)
        #expect(firstQuestion.choices == ["register", "registration", "registered", "registering"])
        #expect(firstQuestion.answer == 0)
    }

    @Test("D01 · Hỗ trợ trọn vẹn cấu trúc cả 7 Part TOEIC và trích xuất đúng danh sách media")
    func decodeAllSevenPartsAndRoundTrip() throws {
        let pack = Self.makeSevenPartPack(packID: "full-7-parts", version: 1)
        try BankEngine.validate(pack)

        let encoded = try JSONEncoder().encode(pack)
        let decoded = try BankEngine.decode(encoded)
        #expect(decoded == pack)
        #expect(decoded.totalQuestionCount == 15)

        let countsByPart = try BankEngine.questionCountsByPart(in: [decoded])
        #expect(countsByPart == [1: 1, 2: 1, 3: 3, 4: 3, 5: 1, 6: 4, 7: 2])

        let mediaPaths = BankEngine.referencedMediaPaths(in: decoded)
        #expect(mediaPaths == [
            "audio/p1_intro.mp3",
            "images/p1_photo.jpg",
            "audio/p2_qa.m4a",
            "audio/p3_conv.mp3",
            "images/p3_schedule.png",
            "audio/p4_talk.mp3",
            "images/p7_chart.jpeg"
        ])
    }

    @Test("D01 · Từ chối trùng mã câu hỏi giữa hai nhóm khác nhau trong cùng một bộ")
    func rejectDuplicateQuestionIDAcrossGroups() {
        let q1 = BankQuestion(id: "dup_q", prompt: "Sentence 1 _____.", choices: ["A", "B", "C", "D"], answer: 0)
        let q2 = BankQuestion(id: "dup_q", prompt: "Sentence 2 _____.", choices: ["E", "F", "G", "H"], answer: 1)
        let pack = ContentPack(
            packID: "dup-pack",
            version: 1,
            title: "Duplicate Question Test",
            groups: [
                QuestionGroup(id: "g1", part: 5, questions: [q1]),
                QuestionGroup(id: "g2", part: 5, questions: [q2])
            ]
        )

        #expect(
            throws: BankError.validation(
                BankValidationIssue(
                    groupID: "g2",
                    questionID: "dup_q",
                    field: "id",
                    reason: .duplicateQuestionID("dup_q")
                )
            )
        ) {
            try BankEngine.validate(pack)
        }
    }

    @Test("D01 · Part 2 bắt buộc đúng 3 phương án A–C, từ chối 4 phương án")
    func rejectFourChoicesInPart2() {
        let pack = ContentPack(
            packID: "part2-invalid",
            version: 1,
            title: "Part 2 Four Choices",
            groups: [
                QuestionGroup(
                    id: "p2",
                    part: 2,
                    audio: "audio/p2.mp3",
                    questions: [
                        BankQuestion(id: "p2q1", choices: ["A", "B", "C", "D"], answer: 0)
                    ]
                )
            ]
        )

        #expect(
            throws: BankError.validation(
                BankValidationIssue(
                    groupID: "p2",
                    questionID: "p2q1",
                    field: "choices",
                    reason: .invalidChoiceCount(part: 2, actual: 4, expected: 3)
                )
            )
        ) {
            try BankEngine.validate(pack)
        }
    }

    @Test(
        "D01 · Từ chối chỉ số đáp án nằm ngoài phạm vi phương án",
        arguments: [-1, 4, 99]
    )
    func rejectOutOfRangeAnswerIndex(_ invalidAnswer: Int) {
        let pack = ContentPack(
            packID: "bad-answer",
            version: 1,
            title: "Out of range answer",
            groups: [
                QuestionGroup(
                    id: "g1",
                    part: 5,
                    questions: [
                        BankQuestion(
                            id: "q1",
                            prompt: "We need _____ time.",
                            choices: ["more", "many", "few", "several"],
                            answer: invalidAnswer
                        )
                    ]
                )
            ]
        )

        #expect(
            throws: BankError.validation(
                BankValidationIssue(
                    groupID: "g1",
                    questionID: "q1",
                    field: "answer",
                    reason: .answerOutOfRange(answer: invalidAnswer, choiceCount: 4)
                )
            )
        ) {
            try BankEngine.validate(pack)
        }
    }

    @Test("D01 · Từ chối các phương án trùng nội dung trong cùng một câu")
    func rejectDuplicateChoices() {
        let pack = ContentPack(
            packID: "dup-choices",
            version: 1,
            title: "Duplicate choices",
            groups: [
                QuestionGroup(
                    id: "g1",
                    part: 5,
                    questions: [
                        BankQuestion(
                            id: "q1",
                            prompt: "Choose the correct word _____.",
                            choices: ["same", "same", "other", "another"],
                            answer: 0
                        )
                    ]
                )
            ]
        )

        #expect(
            throws: BankError.validation(
                BankValidationIssue(
                    groupID: "g1",
                    questionID: "q1",
                    field: "choices",
                    reason: .duplicateChoices
                )
            )
        ) {
            try BankEngine.validate(pack)
        }
    }

    @Test(
        "D01 · Từ Part 3 đến Part 7 bắt buộc phải có trường prompt",
        arguments: [3, 4, 5, 6, 7]
    )
    func requirePromptForPartsThreeThroughSeven(_ part: Int) {
        let group = QuestionGroup(
            id: "g_part_\(part)",
            part: part,
            audio: (part <= 4) ? "audio/sample.mp3" : nil,
            passages: (part >= 6) ? ["Sample reading passage."] : nil,
            questions: [
                BankQuestion(id: "q1", prompt: nil, choices: ["A", "B", "C", "D"], answer: 0)
            ]
        )
        let pack = ContentPack(packID: "missing-prompt", version: 1, title: "Prompt check", groups: [group])

        #expect(
            throws: BankError.validation(
                BankValidationIssue(
                    groupID: "g_part_\(part)",
                    questionID: "q1",
                    field: "prompt",
                    reason: .missingRequiredPrompt(part: part)
                )
            )
        ) {
            try BankEngine.validate(pack)
        }
    }

    @Test("D01 · Từ chối trường lạ ngoài schema v1 (additionalProperties: false) và giá trị null")
    func rejectUnknownJSONKeysAndExplicitNull() {
        let unknownKeyJSON = """
        {
          "schemaVersion": 1,
          "packID": "typo-pack",
          "version": 1,
          "title": "Typo key test",
          "groups": [
            {
              "id": "g01",
              "part": 5,
              "questions": [
                {
                  "id": "q01",
                  "prompt": "Fill in the blank _____.",
                  "choices": ["A", "B", "C", "D"],
                  "answer": 0,
                  "explanationVN": "Gõ nhầm explanationVi thành explanationVN"
                }
              ]
            }
          ]
        }
        """

        #expect(
            throws: BankError.validation(
                BankValidationIssue(
                    groupID: "g01",
                    questionID: "q01",
                    field: "explanationVN",
                    reason: .unknownField
                )
            )
        ) {
            _ = try BankEngine.decode(Data(unknownKeyJSON.utf8))
        }

        let explicitNullJSON = """
        {
          "schemaVersion": 1,
          "packID": "null-pack",
          "version": 1,
          "title": "Null field test",
          "groups": [
            {
              "id": "g01",
              "part": 5,
              "audio": null,
              "questions": [
                {
                  "id": "q01",
                  "prompt": "Fill in the blank _____.",
                  "choices": ["A", "B", "C", "D"],
                  "answer": 0
                }
              ]
            }
          ]
        }
        """

        #expect(
            throws: BankError.validation(
                BankValidationIssue(
                    groupID: "g01",
                    questionID: nil,
                    field: "audio",
                    reason: .nullValueNotAllowed
                )
            )
        ) {
            _ = try BankEngine.decode(Data(explicitNullJSON.utf8))
        }
    }

    // MARK: - D02 · Chặn thoát thư mục & Sai định dạng đường dẫn / Mã định danh

    @Test(
        "D02 · Chặn đường dẫn audio thoát thư mục, URL ngoài, sai thư mục hoặc phần mở rộng viết hoa",
        arguments: [
            "../secret.mp3",
            "audio/../secret.mp3",
            "/Users/test/audio/p1.mp3",
            "https://example.com/audio/p1.mp3",
            "audio/subfolder/p1.mp3",
            "audio/p1.MP3",
            "audio/p1.wav",
            "images/p1.mp3",
            "audio/file name.mp3"
        ]
    )
    func rejectInvalidAudioPaths(_ badPath: String) {
        let pack = ContentPack(
            packID: "path-check",
            version: 1,
            title: "Audio path security",
            groups: [
                QuestionGroup(
                    id: "p2",
                    part: 2,
                    audio: badPath,
                    questions: [BankQuestion(id: "q1", choices: ["A", "B", "C"], answer: 0)]
                )
            ]
        )

        #expect(
            throws: BankError.validation(
                BankValidationIssue(
                    groupID: "p2",
                    questionID: nil,
                    field: "audio",
                    reason: .invalidAudioPath(badPath)
                )
            )
        ) {
            try BankEngine.validate(pack)
        }
    }

    @Test(
        "D02 · Chặn đường dẫn ảnh không hợp lệ",
        arguments: [
            "../images/p1.jpg",
            "images/sub/p1.png",
            "images/p1.JPG",
            "images/p1.webp",
            "https://example.com/p1.png"
        ]
    )
    func rejectInvalidImagePaths(_ badImagePath: String) {
        let pack = ContentPack(
            packID: "img-check",
            version: 1,
            title: "Image path security",
            groups: [
                QuestionGroup(
                    id: "p1",
                    part: 1,
                    audio: "audio/p1.mp3",
                    images: [badImagePath],
                    questions: [BankQuestion(id: "q1", choices: ["A", "B", "C", "D"], answer: 0)]
                )
            ]
        )

        #expect(
            throws: BankError.validation(
                BankValidationIssue(
                    groupID: "p1",
                    questionID: nil,
                    field: "images",
                    reason: .invalidImagePath(badImagePath)
                )
            )
        ) {
            try BankEngine.validate(pack)
        }
    }

    @Test(
        "D02 · Chặn mã định danh không phải ASCII hoặc sai quy tắc độ dài",
        arguments: [
            "",
            "-starts-with-dash",
            "_starts_with_underscore",
            "has space",
            "mã_tiếng_việt",
            String(repeating: "a", count: 65)
        ]
    )
    func rejectInvalidIdentifiers(_ badID: String) {
        let pack = ContentPack(
            packID: badID,
            version: 1,
            title: "ID test",
            groups: [
                QuestionGroup(
                    id: "g1",
                    part: 5,
                    questions: [
                        BankQuestion(id: "q1", prompt: "Valid _____.", choices: ["A", "B", "C", "D"], answer: 0)
                    ]
                )
            ]
        )

        #expect(
            throws: BankError.validation(
                BankValidationIssue(
                    groupID: nil,
                    questionID: nil,
                    field: "packID",
                    reason: .invalidIdentifier(badID)
                )
            )
        ) {
            try BankEngine.validate(pack)
        }
    }

    // MARK: - D03 & Q04 · Quản lý phiên bản bộ đề & Bất biến câu hỏi đã rút

    @Test("D03 · Đối chiếu phiên bản khi nhập bản mới, trùng, xung đột và hạ cấp")
    func evaluatePackVersionTransitions() throws {
        let v1 = Self.makeSinglePart5Pack(packID: "core-vocab", version: 1, count: 5, prefix: "v1")
        let v1Duplicate = Self.makeSinglePart5Pack(packID: "core-vocab", version: 1, count: 5, prefix: "v1")
        let v1Conflict = Self.makeSinglePart5Pack(packID: "core-vocab", version: 1, count: 5, prefix: "modified")
        let v2 = Self.makeSinglePart5Pack(packID: "core-vocab", version: 2, count: 5, prefix: "v2")

        #expect(try BankEngine.checkImportVersion(incoming: v1, against: []) == .insertNew)
        #expect(try BankEngine.checkImportVersion(incoming: v1Duplicate, against: [v1]) == .ignoreIdenticalDuplicate)
        #expect(try BankEngine.checkImportVersion(incoming: v2, against: [v1]) == .upgrade(previousVersion: 1))

        #expect(throws: BankError.conflictingSameVersion(packID: "core-vocab", version: 1)) {
            _ = try BankEngine.checkImportVersion(incoming: v1Conflict, against: [v1])
        }

        #expect(throws: BankError.lowerPackVersion(packID: "core-vocab", incomingVersion: 1, currentVersion: 2)) {
            _ = try BankEngine.checkImportVersion(incoming: v1, against: [v2])
        }
    }

    @Test("Q04 · Khi có phiên bản mới, lượt rút mới lấy từ bản cao nhất trong khi đề cũ giữ nguyên phiên bản cũ")
    func drawUsesLatestActiveVersionWithoutMutatingExistingDraw() throws {
        let v1 = Self.makeSinglePart5Pack(packID: "daily-pack", version: 1, count: 5, prefix: "old")
        var rng1 = SeededRNG(seed: 42)
        let existingSessionQuestions = try BankEngine.draw(from: [v1], count: 5, using: &rng1)

        let v2 = Self.makeSinglePart5Pack(packID: "daily-pack", version: 2, count: 5, prefix: "new")
        var rng2 = SeededRNG(seed: 42)
        let newSessionQuestions = try BankEngine.draw(from: [v1, v2], count: 5, using: &rng2)

        #expect(existingSessionQuestions.allSatisfy { $0.version == 1 && $0.question.id.hasPrefix("old_") })
        #expect(newSessionQuestions.allSatisfy { $0.version == 2 && $0.question.id.hasPrefix("new_") })
    }

    // MARK: - Q01 · Thuật toán Subset-Sum rút đúng N câu không cắt ngữ liệu

    @Test(
        "Q01 · Rút đủ chính xác 5, 10, 15 câu từ kho hỗn hợp 7 Part với nhiều seed, bảo toàn thứ tự câu trong nhóm và thứ tự đáp án",
        arguments: [5, 10, 15],
        [UInt64(1), UInt64(7), UInt64(19), UInt64(101), UInt64(2026)]
    )
    func drawExactCountsPreservingGroupIntegrity(targetCount: Int, seed: UInt64) throws {
        let packA = Self.makeSevenPartPack(packID: "pack-a", version: 1) // 15 câu: các nhóm cỡ 1, 1, 3, 3, 1, 4, 2
        let packB = Self.makeSinglePart5Pack(packID: "pack-b", version: 1, count: 5, prefix: "extra") // 5 câu đơn
        let bank = [packA, packB]

        #expect(BankEngine.canDraw(from: bank, count: targetCount))

        var rng = SeededRNG(seed: seed)
        let drawn = try BankEngine.draw(from: bank, count: targetCount, using: &rng)

        #expect(drawn.count == targetCount)

        // Mọi khóa câu hỏi trong đề rút ra phải hoàn toàn phân biệt.
        let uniqueKeys = Set(drawn.map(\.questionKey))
        #expect(uniqueKeys.count == targetCount)

        // Kiểm tra từng nhóm xuất hiện trong đề phải nguyên vẹn, liên tiếp và đúng thứ tự câu gốc.
        var index = 0
        var seenGroupCompositeIDs = Set<String>()
        while index < drawn.count {
            let firstItem = drawn[index]
            let groupCompositeID = "\(firstItem.packID)@\(firstItem.version):\(firstItem.group.id)"
            #expect(seenGroupCompositeIDs.insert(groupCompositeID).inserted)

            let expectedQuestions = firstItem.group.questions
            let sliceEnd = index + expectedQuestions.count
            #expect(sliceEnd <= drawn.count)

            let actualQuestions = Array(drawn[index..<sliceEnd].map(\.question))
            #expect(actualQuestions == expectedQuestions)

            index = sliceEnd
        }
    }

    @Test("Q01 · Kho có 2 nhóm 3 câu (tổng 6 câu) khi yêu cầu N = 5 phải báo không ghép được, không cắt nhóm, không treo")
    func failCleanlyWhenGroupSizesCannotSumToTarget() {
        let pack = ContentPack(
            packID: "triples-only",
            version: 1,
            title: "Two Part 3 Conversations",
            groups: [
                Self.makePart3Group(id: "conv1", audio: "audio/c1.mp3", questionPrefix: "c1"),
                Self.makePart3Group(id: "conv2", audio: "audio/c2.mp3", questionPrefix: "c2")
            ]
        )

        #expect(!BankEngine.canDraw(from: [pack], count: 5))
        #expect(BankEngine.canDraw(from: [pack], count: 6))

        #expect(
            throws: BankError.cannotCombineExactCount(
                requested: 5,
                availableQuestions: 6,
                groupSizes: [3, 3]
            )
        ) {
            _ = try BankEngine.draw(from: [pack], count: 5)
        }
    }

    @Test("Q01 · Kiểm tra kho trống, không đủ tổng câu và số câu không hợp lệ")
    func handleEmptyAndInsufficientBanks() {
        #expect(throws: BankError.emptyBank) {
            _ = try BankEngine.draw(from: [], count: 5)
        }

        let smallPack = Self.makeSinglePart5Pack(packID: "small", version: 1, count: 4, prefix: "s")

        #expect(throws: BankError.invalidQuestionCount(0)) {
            _ = try BankEngine.draw(from: [smallPack], count: 0)
        }

        #expect(throws: BankError.insufficientQuestions(requested: 5, available: 4)) {
            _ = try BankEngine.draw(from: [smallPack], count: 5)
        }
    }

    @Test("R06 · Các seed khác nhau tạo ra sự đa dạng đề từ cùng một kho câu hỏi")
    func differentSeedsProduceVariedDraws() throws {
        let packA = Self.makeSinglePart5Pack(packID: "vocab-1", version: 1, count: 5, prefix: "a")
        let packB = Self.makeSinglePart5Pack(packID: "vocab-2", version: 1, count: 5, prefix: "b")
        let packC = Self.makeSinglePart5Pack(packID: "vocab-3", version: 1, count: 5, prefix: "c")
        let bank = [packA, packB, packC]

        var distinctQuestionSets = Set<[DrawnQuestionKey]>()
        for seed in UInt64(1)...UInt64(12) {
            var rng = SeededRNG(seed: seed)
            let drawn = try BankEngine.draw(from: bank, count: 5, using: &rng)
            distinctQuestionSets.insert(drawn.map(\.questionKey))
        }

        #expect(distinctQuestionSets.count > 1)
    }

    // MARK: - Fixtures

    private static func makeSinglePart5Pack(
        packID: String,
        version: Int,
        count: Int,
        prefix: String
    ) -> ContentPack {
        let groups = (1...count).map { index in
            QuestionGroup(
                id: "\(prefix)_g\(index)",
                part: 5,
                questions: [
                    BankQuestion(
                        id: "\(prefix)_q\(index)",
                        prompt: "Sample item \(index) needs a _____ word.",
                        choices: ["correct", "correctly", "correctness", "correcting"],
                        answer: index % 4,
                        explanationVi: "Giải thích mẫu câu \(index)."
                    )
                ]
            )
        }
        return ContentPack(packID: packID, version: version, title: "Pack \(packID) v\(version)", groups: groups)
    }

    private static func makePart3Group(id: String, audio: String, questionPrefix: String) -> QuestionGroup {
        QuestionGroup(
            id: id,
            part: 3,
            audio: audio,
            questions: (1...3).map { idx in
                BankQuestion(
                    id: "\(questionPrefix)_q\(idx)",
                    prompt: "What do the speakers mention in question \(idx)?",
                    choices: ["Option A", "Option B", "Option C", "Option D"],
                    answer: idx % 4
                )
            }
        )
    }

    private static func makeSevenPartPack(packID: String, version: Int) -> ContentPack {
        let part1 = QuestionGroup(
            id: "p1_grp",
            part: 1,
            audio: "audio/p1_intro.mp3",
            images: ["images/p1_photo.jpg"],
            transcript: "(A) Walking. (B) Sitting. (C) Typing. (D) Reading.",
            questions: [
                BankQuestion(id: "p1_q1", choices: ["A", "B", "C", "D"], answer: 2, explanationVi: "Người phụ nữ đang gõ phím.")
            ]
        )

        let part2 = QuestionGroup(
            id: "p2_grp",
            part: 2,
            audio: "audio/p2_qa.m4a",
            questions: [
                BankQuestion(id: "p2_q1", choices: ["A", "B", "C"], answer: 1)
            ]
        )

        let part3 = QuestionGroup(
            id: "p3_grp",
            part: 3,
            audio: "audio/p3_conv.mp3",
            images: ["images/p3_schedule.png"],
            questions: (1...3).map { idx in
                BankQuestion(
                    id: "p3_q\(idx)",
                    prompt: "Part 3 question \(idx)?",
                    choices: ["Choice 1", "Choice 2", "Choice 3", "Choice 4"],
                    answer: idx % 4
                )
            }
        )

        let part4 = QuestionGroup(
            id: "p4_grp",
            part: 4,
            audio: "audio/p4_talk.mp3",
            questions: (1...3).map { idx in
                BankQuestion(
                    id: "p4_q\(idx)",
                    prompt: "Part 4 question \(idx)?",
                    choices: ["Talk A", "Talk B", "Talk C", "Talk D"],
                    answer: (idx + 1) % 4
                )
            }
        )

        let part5 = QuestionGroup(
            id: "p5_grp",
            part: 5,
            questions: [
                BankQuestion(
                    id: "p5_q1",
                    prompt: "Please submit the report _____ noon.",
                    choices: ["by", "on", "at", "into"],
                    answer: 0
                )
            ]
        )

        let part6 = QuestionGroup(
            id: "p6_grp",
            part: 6,
            passages: ["Memo: Please note the upcoming changes [1] ... [2] ... [3] ... [4]."],
            questions: (1...4).map { idx in
                BankQuestion(
                    id: "p6_q\(idx)",
                    prompt: "Select the best word or sentence for blank [\(idx)].",
                    choices: ["Blank A", "Blank B", "Blank C", "Blank D"],
                    answer: idx % 4
                )
            }
        )

        let part7 = QuestionGroup(
            id: "p7_grp",
            part: 7,
            images: ["images/p7_chart.jpeg"],
            passages: [
                "Email 1: Confirming the shipment schedule for Tuesday.",
                "Table 2: Updated warehouse delivery slots."
            ],
            questions: [
                BankQuestion(
                    id: "p7_q1",
                    prompt: "When will the shipment arrive?",
                    choices: ["Monday", "Tuesday", "Wednesday", "Thursday"],
                    answer: 1
                ),
                BankQuestion(
                    id: "p7_q2",
                    prompt: "Look at the graphic. Which dock is assigned?",
                    choices: ["Dock 1", "Dock 2", "Dock 3", "Dock 4"],
                    answer: 2
                )
            ]
        )

        return ContentPack(
            packID: packID,
            version: version,
            title: "Bộ mẫu đủ 7 Part (15 câu)",
            groups: [part1, part2, part3, part4, part5, part6, part7]
        )
    }
}
