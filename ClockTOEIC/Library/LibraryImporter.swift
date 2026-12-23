import AVFoundation
import Foundation
import ImageIO

/// Bộ đọc gói câu hỏi từ ứng dụng Tệp vào vùng tạm, kiểm tra thoát thư mục/symlink và giải mã thử toàn bộ ảnh/audio.
enum LibraryImporter {

    /// Đọc thư mục hoặc tệp `.json` đơn lẻ vào thư mục staging tạm, xác thực toàn diện trước khi cho phép kích hoạt.
    static func stagePackage(
        from selectedURL: URL,
        existingPacks: [ContentPack],
        stagingParentDirectory: URL
    ) throws -> (staged: StagedPackImport?, duplicatePack: ContentPack?) {
        let didAccess = selectedURL.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                selectedURL.stopAccessingSecurityScopedResource()
            }
        }

        let fileManager = FileManager.default
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: selectedURL.path, isDirectory: &isDirectory) else {
            throw LibraryImportError.securityScopeUnavailable
        }

        let stagingID = UUID()
        let stagingDir = stagingParentDirectory.appendingPathComponent(stagingID.uuidString, isDirectory: true)
        do {
            try fileManager.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        } catch {
            throw LibraryImportError.storageWriteFailed(error.localizedDescription)
        }

        do {
            if isDirectory.boolValue {
                return try stageFromDirectory(
                    folderURL: selectedURL,
                    existingPacks: existingPacks,
                    stagingID: stagingID,
                    stagingDir: stagingDir
                )
            } else {
                return try stageFromSingleJSONFile(
                    jsonFileURL: selectedURL,
                    existingPacks: existingPacks,
                    stagingID: stagingID,
                    stagingDir: stagingDir
                )
            }
        } catch {
            try? fileManager.removeItem(at: stagingDir)
            throw error
        }
    }

    // MARK: - Directory & Single-File Staging

    private static func stageFromDirectory(
        folderURL: URL,
        existingPacks: [ContentPack],
        stagingID: UUID,
        stagingDir: URL
    ) throws -> (staged: StagedPackImport?, duplicatePack: ContentPack?) {
        let fileManager = FileManager.default

        if try isSymbolicLink(at: folderURL) {
            throw LibraryImportError.pathEscapesPackage(
                groupID: nil,
                field: "root",
                path: folderURL.lastPathComponent
            )
        }

        let canonicalRoot = canonicalDirectoryPrefix(for: folderURL)
        let jsonURL = try locateQuestionsJSON(in: folderURL)
        try verifyContainedRegularFile(
            at: jsonURL,
            canonicalRootPrefix: canonicalRoot,
            groupID: nil,
            field: "questions.json",
            displayPath: jsonURL.lastPathComponent
        )

        let jsonData = try Data(contentsOf: jsonURL)
        let pack = try BankEngine.decode(jsonData)
        let decision = try BankEngine.checkImportVersion(incoming: pack, against: existingPacks)

        if decision == .ignoreIdenticalDuplicate {
            try? fileManager.removeItem(at: stagingDir)
            return (nil, pack)
        }

        // Ghi bản JSON chuẩn hóa vào vùng tạm trước.
        try jsonData.write(to: stagingDir.appendingPathComponent("questions.json"), options: .atomic)

        // Kiểm tra từng nhóm, chống symlink thoát gói, sao chép sang vùng tạm và giải mã thử ảnh/audio.
        var verifiedAudioPaths = Set<String>()
        var verifiedImagePaths = Set<String>()

        for group in pack.groups {
            if let audioRelPath = group.audio {
                let sourceAudioURL = folderURL.appendingPathComponent(audioRelPath, isDirectory: false)
                try verifyContainedRegularFile(
                    at: sourceAudioURL,
                    canonicalRootPrefix: canonicalRoot,
                    groupID: group.id,
                    field: "audio",
                    displayPath: audioRelPath
                )

                let stagedAudioURL = stagingDir.appendingPathComponent(audioRelPath, isDirectory: false)
                if verifiedAudioPaths.insert(audioRelPath).inserted {
                    try copyFileToStaging(from: sourceAudioURL, to: stagedAudioURL)
                    try verifyAudioDecodable(at: stagedAudioURL, groupID: group.id, displayPath: audioRelPath)
                }
            }

            if let imageRelPaths = group.images {
                for imageRelPath in imageRelPaths {
                    let sourceImageURL = folderURL.appendingPathComponent(imageRelPath, isDirectory: false)
                    try verifyContainedRegularFile(
                        at: sourceImageURL,
                        canonicalRootPrefix: canonicalRoot,
                        groupID: group.id,
                        field: "images",
                        displayPath: imageRelPath
                    )

                    let stagedImageURL = stagingDir.appendingPathComponent(imageRelPath, isDirectory: false)
                    if verifiedImagePaths.insert(imageRelPath).inserted {
                        try copyFileToStaging(from: sourceImageURL, to: stagedImageURL)
                        try verifyImageDecodable(at: stagedImageURL, groupID: group.id, displayPath: imageRelPath)
                    }
                }
            }
        }

        let countsByPart = (try? BankEngine.questionCountsByPart(in: [pack])) ?? [:]
        let staged = StagedPackImport(
            id: stagingID,
            pack: pack,
            stagingDirectory: stagingDir,
            decision: decision,
            verifiedAudioCount: verifiedAudioPaths.count,
            verifiedImageCount: verifiedImagePaths.count,
            countsByPart: countsByPart
        )
        return (staged, nil)
    }

    private static func stageFromSingleJSONFile(
        jsonFileURL: URL,
        existingPacks: [ContentPack],
        stagingID: UUID,
        stagingDir: URL
    ) throws -> (staged: StagedPackImport?, duplicatePack: ContentPack?) {
        if try isSymbolicLink(at: jsonFileURL) {
            throw LibraryImportError.pathEscapesPackage(
                groupID: nil,
                field: "questions.json",
                path: jsonFileURL.lastPathComponent
            )
        }

        let jsonData = try Data(contentsOf: jsonFileURL)
        let pack = try BankEngine.decode(jsonData)

        let mediaPaths = BankEngine.referencedMediaPaths(in: pack)
        if let firstMedia = mediaPaths.first {
            throw LibraryImportError.standaloneJSONRequiresFolder(mediaPath: firstMedia)
        }

        let decision = try BankEngine.checkImportVersion(incoming: pack, against: existingPacks)
        if decision == .ignoreIdenticalDuplicate {
            try? FileManager.default.removeItem(at: stagingDir)
            return (nil, pack)
        }

        try jsonData.write(to: stagingDir.appendingPathComponent("questions.json"), options: .atomic)

        let countsByPart = (try? BankEngine.questionCountsByPart(in: [pack])) ?? [:]
        let staged = StagedPackImport(
            id: stagingID,
            pack: pack,
            stagingDirectory: stagingDir,
            decision: decision,
            verifiedAudioCount: 0,
            verifiedImageCount: 0,
            countsByPart: countsByPart
        )
        return (staged, nil)
    }

    // MARK: - File, Symlink & Media Decoding Checks

    private static func locateQuestionsJSON(in folderURL: URL) throws -> URL {
        let preferred = folderURL.appendingPathComponent("questions.json", isDirectory: false)
        if FileManager.default.fileExists(atPath: preferred.path) {
            return preferred
        }

        let contents = (try? FileManager.default.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        let topLevelJSONFiles = contents.filter { $0.pathExtension.lowercased() == "json" }
        if topLevelJSONFiles.count == 1, let singleJSON = topLevelJSONFiles.first {
            return singleJSON
        }

        throw LibraryImportError.missingQuestionsJSON(folderURL.lastPathComponent)
    }

    private static func canonicalDirectoryPrefix(for directoryURL: URL) -> String {
        let resolved = directoryURL.resolvingSymlinksInPath().standardizedFileURL.path
        return resolved.hasSuffix("/") ? resolved : (resolved + "/")
    }

    private static func isSymbolicLink(at url: URL) throws -> Bool {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        if let fileType = attributes?[.type] as? FileAttributeType, fileType == .typeSymbolicLink {
            return true
        }
        let values = try? url.resourceValues(forKeys: [.isSymbolicLinkKey])
        return values?.isSymbolicLink == true
    }

    private static func verifyContainedRegularFile(
        at fileURL: URL,
        canonicalRootPrefix: String,
        groupID: String?,
        field: String,
        displayPath: String
    ) throws {
        let fileManager = FileManager.default

        // Kiểm tra từng chặng cha (audio/, images/) không phải là symlink trỏ ra ngoài gói.
        let parentURL = fileURL.deletingLastPathComponent()
        if parentURL.path != fileURL.path, fileManager.fileExists(atPath: parentURL.path) {
            if try isSymbolicLink(at: parentURL) {
                throw LibraryImportError.pathEscapesPackage(groupID: groupID, field: field, path: displayPath)
            }
        }

        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: fileURL.path, isDirectory: &isDir) else {
            if let groupID {
                throw LibraryImportError.missingMediaFile(groupID: groupID, field: field, path: displayPath)
            }
            throw LibraryImportError.missingQuestionsJSON(displayPath)
        }

        if try isSymbolicLink(at: fileURL) {
            throw LibraryImportError.pathEscapesPackage(groupID: groupID, field: field, path: displayPath)
        }

        let resolvedPath = fileURL.resolvingSymlinksInPath().standardizedFileURL.path
        guard resolvedPath.hasPrefix(canonicalRootPrefix), !isDir.boolValue else {
            throw LibraryImportError.pathEscapesPackage(groupID: groupID, field: field, path: displayPath)
        }
    }

    private static func copyFileToStaging(from sourceURL: URL, to destinationURL: URL) throws {
        let fileManager = FileManager.default
        let parentDir = destinationURL.deletingLastPathComponent()
        do {
            try fileManager.createDirectory(at: parentDir, withIntermediateDirectories: true)
            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            try fileManager.copyItem(at: sourceURL, to: destinationURL)
        } catch {
            throw LibraryImportError.storageWriteFailed(error.localizedDescription)
        }
    }

    private static func verifyImageDecodable(at fileURL: URL, groupID: String, displayPath: String) throws {
        guard let imageSource = CGImageSourceCreateWithURL(fileURL as CFURL, nil),
              CGImageSourceGetCount(imageSource) > 0,
              let cgImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil),
              cgImage.width > 0,
              cgImage.height > 0 else {
            throw LibraryImportError.unreadableImage(groupID: groupID, path: displayPath)
        }
    }

    private static func verifyAudioDecodable(at fileURL: URL, groupID: String, displayPath: String) throws {
        do {
            let player = try AVAudioPlayer(contentsOf: fileURL)
            guard player.duration > 0 else {
                throw LibraryImportError.unreadableAudio(
                    groupID: groupID,
                    path: displayPath,
                    detail: "thời lượng bằng 0 giây"
                )
            }
        } catch let importError as LibraryImportError {
            throw importError
        } catch {
            throw LibraryImportError.unreadableAudio(
                groupID: groupID,
                path: displayPath,
                detail: error.localizedDescription
            )
        }
    }
}
