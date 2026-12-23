#if os(iOS)
import AVFoundation
import Foundation
import Testing
import UIKit
@testable import ClockTOEIC

@MainActor
@Suite("LibraryStore · Nhập gói media thật, bảo vệ phiên đang mở, nâng cấp & khôi phục")
struct LibraryTests {

    @Test("Nhập thư mục gói có ảnh PNG + audio M4A thật, đọc đúng mediaURL và khôi phục bền sau khi mở lại")
    func importFolderWithValidMediaAndRestoreFromDisk() throws {
        let sandbox = try TestSandbox()
        defer { sandbox.cleanup() }

        let starterURL = try sandbox.writeStarterJSON(packID: "starter-pack", questionCount: 5)
        let store = LibraryStore(storageRootURL: sandbox.storageRoot, starterResourceURL: starterURL)
        #expect(store.packs.count == 1)
        #expect(store.totalAvailableQuestions == 5)

        let packageDir = try sandbox.makeMultimediaPackageFolder(
            folderName: "office-media-v1",
            packID: "office-media",
            version: 1,
            audioName: "p1_intro.m4a",
            imageName: "p1_scene.png"
        )

        store.prepareImport(from: packageDir)
        #expect(store.errorMessage == nil)

        let staged = try #require(store.pendingImport)
        #expect(staged.pack.packID == "office-media")
        #expect(staged.verifiedAudioCount == 1)
        #expect(staged.verifiedImageCount == 1)
        #expect(!staged.isUpgrade)

        store.confirmPendingImport()
        #expect(store.pendingImport == nil)
        #expect(store.errorMessage == nil)
        #expect(store.packs.count == 2)

        let importedPack = try #require(store.packs.first { $0.packID == "office-media" })
        let group = try #require(importedPack.groups.first)
        let question = try #require(group.questions.first)
        let drawn = DrawnQuestion(
            packID: importedPack.packID,
            version: importedPack.version,
            group: group,
            question: question
        )

        let resolvedAudio = store.mediaURL(for: drawn, path: "audio/p1_intro.m4a")
        let resolvedImage = store.mediaURL(for: drawn, path: "images/p1_scene.png")
        #expect(FileManager.default.fileExists(atPath: resolvedAudio.path))
        #expect(FileManager.default.fileExists(atPath: resolvedImage.path))

        // Khởi tạo lại LibraryStore mới trên cùng thư mục lưu trữ để xác minh tính bền vững.
        let reloaded = LibraryStore(storageRootURL: sandbox.storageRoot, starterResourceURL: starterURL)
        #expect(reloaded.packs.map(\.packID) == ["starter-pack", "office-media"])
        #expect(FileManager.default.fileExists(atPath: reloaded.mediaURL(for: drawn, path: "audio/p1_intro.m4a").path))
    }

    @Test("Từ chối gói thiếu tệp media, media hỏng, symlink thoát thư mục và tệp JSON lẻ có tham chiếu media")
    func rejectMissingCorruptSymlinkAndStandaloneMediaJSON() throws {
        let sandbox = try TestSandbox()
        defer { sandbox.cleanup() }

        let starterURL = try sandbox.writeStarterJSON(packID: "starter-pack", questionCount: 5)
        let store = LibraryStore(storageRootURL: sandbox.storageRoot, starterResourceURL: starterURL)

        // 1. Thiếu tệp ảnh đã khai báo trong JSON.
        let missingImageFolder = try sandbox.makeMultimediaPackageFolder(
            folderName: "missing-img",
            packID: "bad-pack-1",
            version: 1,
            audioName: "a1.m4a",
            imageName: "i1.png"
        )
        try FileManager.default.removeItem(
            at: missingImageFolder.appendingPathComponent("images/i1.png", isDirectory: false)
        )
        store.prepareImport(from: missingImageFolder)
        #expect(store.pendingImport == nil)
        #expect(store.errorMessage != nil)
        #expect(store.packs.count == 1)

        // 2. Tệp âm thanh hỏng không giải mã được.
        let corruptAudioFolder = try sandbox.makeMultimediaPackageFolder(
            folderName: "corrupt-audio",
            packID: "bad-pack-2",
            version: 1,
            audioName: "broken.m4a",
            imageName: "ok.png"
        )
        try Data("not-valid-audio-bytes".utf8).write(
            to: corruptAudioFolder.appendingPathComponent("audio/broken.m4a", isDirectory: false),
            options: .atomic
        )
        store.prepareImport(from: corruptAudioFolder)
        #expect(store.pendingImport == nil)
        #expect(store.errorMessage != nil)
        #expect(store.packs.count == 1)

        // 3. Liên kết tượng trưng (symlink) trỏ ra ngoài thư mục gói.
        let outsideAudio = sandbox.root.appendingPathComponent("outside.m4a", isDirectory: false)
        try sandbox.writeValidM4AAudio(to: outsideAudio)
        let symlinkFolder = try sandbox.makeMultimediaPackageFolder(
            folderName: "symlink-escape",
            packID: "bad-pack-3",
            version: 1,
            audioName: "link.m4a",
            imageName: "ok.png"
        )
        let targetAudioInPack = symlinkFolder.appendingPathComponent("audio/link.m4a", isDirectory: false)
        try FileManager.default.removeItem(at: targetAudioInPack)
        try FileManager.default.createSymbolicLink(at: targetAudioInPack, withDestinationURL: outsideAudio)

        store.prepareImport(from: symlinkFolder)
        #expect(store.pendingImport == nil)
        #expect(store.errorMessage != nil)
        #expect(store.packs.count == 1)

        // 4. Chọn lẻ tệp questions.json trong khi gói có tham chiếu media -> từ chối; tệp JSON thuần chữ -> thành công.
        let validMediaFolder = try sandbox.makeMultimediaPackageFolder(
            folderName: "media-folder",
            packID: "media-pack",
            version: 1,
            audioName: "clip.m4a",
            imageName: "pic.png"
        )
        store.prepareImport(from: validMediaFolder.appendingPathComponent("questions.json", isDirectory: false))
        #expect(store.pendingImport == nil)
        #expect(store.errorMessage != nil)

        let textOnlyJSON = try sandbox.writeStandalonePart5JSON(
            fileName: "text-only.json",
            packID: "part5-extra",
            version: 1,
            promptPrefix: "Standalone"
        )
        store.prepareImport(from: textOnlyJSON)
        #expect(store.errorMessage == nil)
        #expect(store.pendingImport != nil)
        store.confirmPendingImport()
        #expect(store.packs.map(\.packID) == ["starter-pack", "part5-extra"])
    }

    @Test("Xử lý nhập bản trùng hệt, xung đột cùng phiên bản và chặn hạ phiên bản")
    func handleDuplicateConflictAndDowngrade() throws {
        let sandbox = try TestSandbox()
        defer { sandbox.cleanup() }

        let store = LibraryStore(storageRootURL: sandbox.storageRoot, starterResourceURL: nil)

        let v2File = try sandbox.writeStandalonePart5JSON(
            fileName: "pack-v2.json",
            packID: "grammar-core",
            version: 2,
            promptPrefix: "Version 2"
        )
        store.prepareImport(from: v2File)
        store.confirmPendingImport()
        #expect(store.packs.count == 1)
        #expect(store.packs.first?.version == 2)

        // Nhập lại đúng bản v2 giống hệt -> bỏ qua an toàn, không báo lỗi, không nhân bản.
        store.prepareImport(from: v2File)
        #expect(store.pendingImport == nil)
        #expect(store.errorMessage == nil)
        #expect(store.statusMessage != nil)
        #expect(store.packs.count == 1)

        // Nhập bản v2 nhưng nội dung khác -> báo lỗi xung đột.
        let v2ConflictFile = try sandbox.writeStandalonePart5JSON(
            fileName: "pack-v2-conflict.json",
            packID: "grammar-core",
            version: 2,
            promptPrefix: "Modified V2"
        )
        store.prepareImport(from: v2ConflictFile)
        #expect(store.pendingImport == nil)
        #expect(store.errorMessage != nil)

        // Nhập bản v1 thấp hơn bản v2 hiện hành -> từ chối hạ cấp.
        let v1LowerFile = try sandbox.writeStandalonePart5JSON(
            fileName: "pack-v1.json",
            packID: "grammar-core",
            version: 1,
            promptPrefix: "Old V1"
        )
        store.prepareImport(from: v1LowerFile)
        #expect(store.pendingImport == nil)
        #expect(store.errorMessage != nil)
        #expect(store.packs.first?.version == 2)
    }

    @Test("Nâng cấp v1 -> v2 khi phiên đang mở: chặn xóa, giữ nguyên media v1 cho đến khi hết bảo vệ rồi mới dọn")
    func upgradePreservesProtectedOldMediaAndPrunesAfterSessionEnds() throws {
        let sandbox = try TestSandbox()
        defer { sandbox.cleanup() }

        let store = LibraryStore(storageRootURL: sandbox.storageRoot, starterResourceURL: nil)

        let v1Folder = try sandbox.makeMultimediaPackageFolder(
            folderName: "listen-v1",
            packID: "listen-daily",
            version: 1,
            audioName: "v1_voice.m4a",
            imageName: "v1_board.png"
        )
        store.prepareImport(from: v1Folder)
        store.confirmPendingImport()

        let packV1 = try #require(store.packs.first)
        let groupV1 = try #require(packV1.groups.first)
        let questionV1 = try #require(groupV1.questions.first)
        let inFlightQuestionV1 = DrawnQuestion(
            packID: packV1.packID,
            version: packV1.version,
            group: groupV1,
            question: questionV1
        )
        let v1AudioURL = store.mediaURL(for: inFlightQuestionV1, path: "audio/v1_voice.m4a")
        #expect(FileManager.default.fileExists(atPath: v1AudioURL.path))

        // Mô phỏng phiên báo thức đang mở giống WakeStore.protectedIDs (chứa packID).
        let activeProtectedIDs: Set<String> = ["listen-daily"]

        // Cố xóa khi đang trong protectedIDs phải bị từ chối.
        store.deletePack(packV1, protectedIDs: activeProtectedIDs)
        #expect(store.errorMessage != nil)
        #expect(store.packs.count == 1)

        // Nâng cấp lên v2 trong khi phiên v1 vẫn đang chạy.
        let v2Folder = try sandbox.makeMultimediaPackageFolder(
            folderName: "listen-v2",
            packID: "listen-daily",
            version: 2,
            audioName: "v2_voice.m4a",
            imageName: "v2_board.png"
        )
        store.prepareImport(from: v2Folder)
        let stagedV2 = try #require(store.pendingImport)
        #expect(stagedV2.isUpgrade)
        #expect(stagedV2.previousVersion == 1)

        store.confirmPendingImport(protectedIDs: activeProtectedIDs)
        #expect(store.errorMessage == nil)
        #expect(store.packs.count == 1)
        #expect(store.packs.first?.version == 2)
        #expect(store.retainedArchivedVersionCount == 1)

        // Phiên cũ vẫn đọc được tệp âm thanh v1, đồng thời phiên mới đọc được âm thanh v2.
        #expect(FileManager.default.fileExists(atPath: store.mediaURL(for: inFlightQuestionV1, path: "audio/v1_voice.m4a").path))

        let packV2 = try #require(store.packs.first)
        let groupV2 = try #require(packV2.groups.first)
        let questionV2 = try #require(groupV2.questions.first)
        let newQuestionV2 = DrawnQuestion(
            packID: packV2.packID,
            version: packV2.version,
            group: groupV2,
            question: questionV2
        )
        let v2AudioURL = store.mediaURL(for: newQuestionV2, path: "audio/v2_voice.m4a")
        #expect(FileManager.default.fileExists(atPath: v2AudioURL.path))

        // Khi phiên báo thức kết thúc (protectedIDs rỗng), dọn phiên bản cũ v1 nhưng giữ nguyên v2.
        store.pruneArchivedVersions(protectedIDs: [])
        #expect(store.retainedArchivedVersionCount == 0)
        #expect(!FileManager.default.fileExists(atPath: v1AudioURL.path))
        #expect(FileManager.default.fileExists(atPath: v2AudioURL.path))
    }

    @Test("Xóa và khôi phục bộ câu mẫu starter đi kèm ứng dụng")
    func deleteAndRestoreBundledStarterPack() throws {
        let sandbox = try TestSandbox()
        defer { sandbox.cleanup() }

        let starterURL = try sandbox.writeStarterJSON(packID: "starter-15", questionCount: 15)
        let store = LibraryStore(storageRootURL: sandbox.storageRoot, starterResourceURL: starterURL)
        let starter = try #require(store.packs.first)
        #expect(store.isBundledStarter(starter))
        #expect(store.totalAvailableQuestions == 15)

        store.deletePack(starter, protectedIDs: [])
        #expect(store.packs.isEmpty)
        #expect(store.canRestoreStarterPack)

        // Mở lại vẫn ghi nhớ trạng thái đã ẩn starter cho đến khi người dùng bấm khôi phục.
        let reloadedHidden = LibraryStore(storageRootURL: sandbox.storageRoot, starterResourceURL: starterURL)
        #expect(reloadedHidden.packs.isEmpty)
        #expect(reloadedHidden.canRestoreStarterPack)

        reloadedHidden.restoreStarterPack()
        #expect(reloadedHidden.packs.count == 1)
        #expect(reloadedHidden.totalAvailableQuestions == 15)
        #expect(!reloadedHidden.canRestoreStarterPack)
    }
}

// MARK: - Isolated Filesystem & Real Media Generator

@MainActor
private struct TestSandbox {
    let root: URL
    let storageRoot: URL
    let fixturesRoot: URL

    init() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClockTOEICLibraryTests-\(UUID().uuidString)", isDirectory: true)
        self.root = base
        self.storageRoot = base.appendingPathComponent("Storage", isDirectory: true)
        self.fixturesRoot = base.appendingPathComponent("Fixtures", isDirectory: true)
        try FileManager.default.createDirectory(at: storageRoot, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: fixturesRoot, withIntermediateDirectories: true)
    }

    func cleanup() {
        try? FileManager.default.removeItem(at: root)
    }

    func writeStarterJSON(packID: String, questionCount: Int) throws -> URL {
        let groups = (1...questionCount).map { idx in
            QuestionGroup(
                id: "sg\(idx)",
                part: 5,
                questions: [
                    BankQuestion(
                        id: "sq\(idx)",
                        prompt: "Starter item \(idx) requires _____ answer.",
                        choices: ["an", "many", "few", "much"],
                        answer: 0
                    )
                ]
            )
        }
        let pack = ContentPack(packID: packID, version: 1, title: "Bộ mẫu \(questionCount) câu", groups: groups)
        let url = fixturesRoot.appendingPathComponent("starter.json", isDirectory: false)
        try JSONEncoder().encode(pack).write(to: url, options: .atomic)
        return url
    }

    func writeStandalonePart5JSON(
        fileName: String,
        packID: String,
        version: Int,
        promptPrefix: String
    ) throws -> URL {
        let pack = ContentPack(
            packID: packID,
            version: version,
            title: "\(promptPrefix) Pack v\(version)",
            groups: [
                QuestionGroup(
                    id: "g1",
                    part: 5,
                    questions: [
                        BankQuestion(
                            id: "q1",
                            prompt: "\(promptPrefix): Please review the _____ contract.",
                            choices: ["attached", "attaching", "attachment", "attach"],
                            answer: 0
                        )
                    ]
                )
            ]
        )
        let url = fixturesRoot.appendingPathComponent(fileName, isDirectory: false)
        try JSONEncoder().encode(pack).write(to: url, options: .atomic)
        return url
    }

    func makeMultimediaPackageFolder(
        folderName: String,
        packID: String,
        version: Int,
        audioName: String,
        imageName: String
    ) throws -> URL {
        let folder = fixturesRoot.appendingPathComponent(folderName, isDirectory: true)
        let audioDir = folder.appendingPathComponent("audio", isDirectory: true)
        let imagesDir = folder.appendingPathComponent("images", isDirectory: true)
        try FileManager.default.createDirectory(at: audioDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: imagesDir, withIntermediateDirectories: true)

        try writeValidM4AAudio(to: audioDir.appendingPathComponent(audioName, isDirectory: false))
        try writeValidPNGImage(to: imagesDir.appendingPathComponent(imageName, isDirectory: false))

        let pack = ContentPack(
            packID: packID,
            version: version,
            title: "Multimedia \(packID) v\(version)",
            groups: [
                QuestionGroup(
                    id: "p1_g1",
                    part: 1,
                    audio: "audio/\(audioName)",
                    images: ["images/\(imageName)"],
                    questions: [
                        BankQuestion(
                            id: "p1_q1",
                            choices: ["A", "B", "C", "D"],
                            answer: 1,
                            explanationVi: "Mô tả tranh mẫu v\(version)."
                        )
                    ]
                )
            ]
        )
        try JSONEncoder().encode(pack).write(
            to: folder.appendingPathComponent("questions.json", isDirectory: false),
            options: .atomic
        )
        return folder
    }

    func writeValidPNGImage(to url: URL) throws {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 24, height: 24))
        let data = renderer.pngData { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 24, height: 24))
        }
        try data.write(to: url, options: .atomic)
    }

    func writeValidM4AAudio(to url: URL) throws {
        let sampleRate = 44_100.0
        let frameCount: AVAudioFrameCount = 8_820 // 0.2 giây
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            throw NSError(domain: "TestSandbox", code: 1)
        }
        buffer.frameLength = frameCount
        if let samples = buffer.floatChannelData?[0] {
            for idx in 0..<Int(frameCount) {
                samples[idx] = Float(sin(2.0 * .pi * 440.0 * Double(idx) / sampleRate)) * 0.25
            }
        }

        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 64_000
        ]
        let audioFile = try AVAudioFile(forWriting: url, settings: settings)
        try audioFile.write(from: buffer)
    }
}
#endif
