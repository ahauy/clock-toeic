import SwiftUI
import UniformTypeIdentifiers

/// Màn hình quản lý Kho câu hỏi TOEIC: hiển thị danh sách bộ đề, phân bố 7 Part,
/// nhập thư mục gói hoặc tệp JSON lẻ từ Tệp, xem trước, xác nhận nâng cấp phiên bản và bảo vệ bộ đang dùng.
struct LibraryView: View {
    @Bindable var store: LibraryStore
    let protectedIDs: Set<String>

    @State private var isShowingFileImporter = false
    @State private var importerContentTypes: [UTType] = [.folder]
    @State private var packPendingDeletion: ContentPack?

    init(store: LibraryStore, protectedIDs: Set<String> = []) {
        self.store = store
        self.protectedIDs = protectedIDs
    }

    var body: some View {
        NavigationStack {
            List {
                if let errorMessage = store.errorMessage {
                    Section {
                        LibraryErrorResolutionCard(
                            message: errorMessage,
                            onRetryFolder: { presentImporter(for: [.folder]) },
                            onRetryJSON: { presentImporter(for: [.json]) },
                            onDismiss: { store.clearError() }
                        )
                    }
                }

                if let statusMessage = store.statusMessage {
                    Section {
                        LibraryStatusBanner(
                            message: statusMessage,
                            onDismiss: { store.clearStatusMessage() }
                        )
                    }
                }

                if store.packs.isEmpty {
                    Section {
                        LibraryEmptyStateCard(
                            canRestoreStarter: store.canRestoreStarterPack,
                            onImportFolder: { presentImporter(for: [.folder]) },
                            onImportJSON: { presentImporter(for: [.json]) },
                            onRestoreStarter: { store.restoreStarterPack() }
                        )
                    }
                } else {
                    Section("Tổng quan kho") {
                        LibraryReadinessOverview(store: store)
                    }

                    Section("Phân bố theo Part") {
                        PartDistributionList(
                            countsByPart: store.questionCountsByPart,
                            totalQuestions: store.totalAvailableQuestions
                        )
                    }

                    Section {
                        ForEach(store.packs, id: \.packID) { pack in
                            let isProtected = store.isPackProtected(pack, protectedIDs: protectedIDs)
                            NavigationLink {
                                InstalledPackDetailView(
                                    pack: pack,
                                    isBundledStarter: store.isBundledStarter(pack),
                                    isProtected: isProtected,
                                    onRequestDelete: { packPendingDeletion = pack }
                                )
                            } label: {
                                ContentPackRow(
                                    pack: pack,
                                    isBundledStarter: store.isBundledStarter(pack),
                                    isProtected: isProtected
                                )
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                if !isProtected {
                                    Button(role: .destructive) {
                                        packPendingDeletion = pack
                                    } label: {
                                        Label("Xóa", systemImage: "trash")
                                    }
                                }
                            }
                        }

                        if store.canRestoreStarterPack {
                            Button {
                                store.restoreStarterPack()
                            } label: {
                                Label("Khôi phục bộ câu mẫu ban đầu", systemImage: "arrow.counterclockwise")
                            }
                        }
                    } header: {
                        Text("Các bộ câu hỏi (\(store.packs.count))")
                    } footer: {
                        LibraryPacksFooterText(retainedArchivedCount: store.retainedArchivedVersionCount)
                    }
                }

                Section("Hướng dẫn nhập offline") {
                    LibraryImportGuideCard(
                        onImportFolder: { presentImporter(for: [.folder]) },
                        onImportJSON: { presentImporter(for: [.json]) }
                    )
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Kho câu hỏi")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            presentImporter(for: [.folder])
                        } label: {
                            Label("Chọn thư mục gói (có audio / ảnh)", systemImage: "folder.badge.plus")
                        }

                        Button {
                            presentImporter(for: [.json])
                        } label: {
                            Label("Chọn tệp JSON lẻ (thuần chữ)", systemImage: "doc.badge.plus")
                        }
                    } label: {
                        Label("Nhập từ Tệp", systemImage: "square.and.arrow.down")
                    }
                    .accessibilityLabel("Nhập bộ câu hỏi từ ứng dụng Tệp")
                }
            }
            .fileImporter(
                isPresented: $isShowingFileImporter,
                allowedContentTypes: importerContentTypes,
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let firstURL = urls.first {
                        store.prepareImport(from: firstURL)
                    }
                case .failure(let error):
                    store.handleFileImporterResult(.failure(error))
                }
            }
            .sheet(
                item: Binding(
                    get: { store.pendingImport },
                    set: { newValue in
                        if newValue == nil {
                            store.cancelPendingImport()
                        }
                    }
                )
            ) { staged in
                StagedImportPreviewSheet(
                    staged: staged,
                    isPreviousVersionInUse: staged.previousVersion.map {
                        store.isVersionProtected(
                            packID: staged.pack.packID,
                            version: $0,
                            protectedIDs: protectedIDs
                        )
                    } ?? false,
                    onCancel: { store.cancelPendingImport() },
                    onConfirm: { store.confirmPendingImport(protectedIDs: protectedIDs) }
                )
            }
            .confirmationDialog(
                "Xóa bộ câu hỏi?",
                isPresented: Binding(
                    get: { packPendingDeletion != nil },
                    set: { if !$0 { packPendingDeletion = nil } }
                ),
                titleVisibility: .visible,
                presenting: packPendingDeletion
            ) { pack in
                Button("Xóa '\(pack.title)'", role: .destructive) {
                    store.deletePack(pack, protectedIDs: protectedIDs)
                    packPendingDeletion = nil
                }
                Button("Hủy", role: .cancel) {
                    packPendingDeletion = nil
                }
            } message: { pack in
                Text("Bộ '\(pack.title)' (v\(pack.version) · \(pack.totalQuestionCount) câu) sẽ bị gỡ khỏi kho trên máy. Hãy giữ bản nguồn JSON ở ngoài ứng dụng nếu muốn nhập lại sau.")
            }
            .task {
                store.pruneArchivedVersions(protectedIDs: protectedIDs)
            }
            .onChange(of: protectedIDs) { _, updatedProtectedIDs in
                store.pruneArchivedVersions(protectedIDs: updatedProtectedIDs)
            }
        }
        .tint(.teal)
    }

    private func presentImporter(for types: [UTType]) {
        importerContentTypes = types
        isShowingFileImporter = true
    }
}

// MARK: - Error, Status & Empty Subviews

private struct LibraryErrorResolutionCard: View {
    let message: String
    let onRetryFolder: () -> Void
    let onRetryJSON: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .font(.title3)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Không thể thực hiện thao tác")
                        .font(.headline)
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 12) {
                Menu {
                    Button("Chọn lại thư mục gói", systemImage: "folder", action: onRetryFolder)
                    Button("Chọn lại tệp JSON lẻ", systemImage: "doc.text", action: onRetryJSON)
                } label: {
                    Label("Chọn tệp khác", systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)

                Button("Đóng", action: onDismiss)
                    .font(.subheadline)
                    .buttonStyle(.bordered)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct LibraryStatusBanner: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .foregroundStyle(.teal)
                .accessibilityHidden(true)

            Text(message)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Đóng thông báo")
        }
        .padding(.vertical, 2)
    }
}

private struct LibraryEmptyStateCard: View {
    let canRestoreStarter: Bool
    let onImportFolder: () -> Void
    let onImportJSON: () -> Void
    let onRestoreStarter: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            ContentUnavailableView {
                Label("Chưa có câu hỏi", systemImage: "books.vertical")
            } description: {
                Text("Chưa có câu hỏi. Nhập bộ đầu tiên từ Tệp.")
            } actions: {
                VStack(spacing: 10) {
                    Button(action: onImportFolder) {
                        Label("Nhập thư mục gói (audio / ảnh)", systemImage: "folder.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)

                    Button(action: onImportJSON) {
                        Label("Nhập tệp JSON thuần chữ", systemImage: "doc.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    if canRestoreStarter {
                        Button("Khôi phục bộ mẫu đi kèm (15 câu)", action: onRestoreStarter)
                            .font(.footnote)
                    }
                }
            }
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Overview & Part Distribution

private struct LibraryReadinessOverview: View {
    let store: LibraryStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(store.totalAvailableQuestions) câu khả dụng")
                        .font(.title3.weight(.semibold))
                    Text("\(store.packs.count) bộ đang kích hoạt · Dùng offline")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "internaldrive.fill")
                    .font(.title2)
                    .foregroundStyle(.teal)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Khả năng ghép đề báo thức")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    ForEach(BankEngine.supportedSessionCounts, id: \.self) { targetCount in
                        let ready = BankEngine.canDraw(from: store.packs, count: targetCount)
                        HStack(spacing: 4) {
                            Image(systemName: ready ? "checkmark.circle.fill" : "exclamationmark.circle")
                                .foregroundStyle(ready ? .teal : .secondary)
                                .accessibilityHidden(true)
                            Text("\(targetCount) câu")
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(ready ? Color.teal.opacity(0.12) : Color.secondary.opacity(0.12))
                        .clipShape(.capsule)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Mốc \(targetCount) câu: \(ready ? "đủ điều kiện ghép đề" : "chưa đủ tổ hợp nhóm")")
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct PartDistributionList: View {
    let countsByPart: [Int: Int]
    let totalQuestions: Int
    @ScaledMetric(relativeTo: .caption) private var barHeight: CGFloat = 6

    private static let partTitles: [Int: String] = [
        1: "Mô tả tranh",
        2: "Hỏi – Đáp",
        3: "Hội thoại ngắn",
        4: "Bài nói ngắn",
        5: "Điền câu",
        6: "Điền đoạn văn",
        7: "Đọc hiểu"
    ]

    var body: some View {
        ForEach(1...7, id: \.self) { part in
            let count = countsByPart[part, default: 0]
            let ratio = totalQuestions > 0 ? Double(count) / Double(totalQuestions) : 0

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Part \(part) · \(Self.partTitles[part] ?? "")")
                        .font(.subheadline)
                    Spacer()
                    Text("\(count) câu")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(count > 0 ? .primary : .secondary)
                }

                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.secondary.opacity(0.15))
                        if count > 0 {
                            Capsule()
                                .fill(Color.teal)
                                .frame(width: max(8, proxy.size.width * ratio))
                        }
                    }
                }
                .frame(height: barHeight)
                .accessibilityHidden(true)
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Part \(part), \(Self.partTitles[part] ?? ""): \(count) câu")
        }
    }
}

// MARK: - Pack Row & Detail Preview

private struct ContentPackRow: View {
    let pack: ContentPack
    let isBundledStarter: Bool
    let isProtected: Bool

    private var partSummary: String {
        let parts = Set(pack.groups.map(\.part)).sorted()
        let list = parts.map { "P\($0)" }.joined(separator: ", ")
        return list.isEmpty ? "Chưa rõ Part" : list
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(pack.title)
                    .font(.headline)
                Spacer(minLength: 8)
                Text("v\(pack.version)")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.teal.opacity(0.14))
                    .foregroundStyle(.teal)
                    .clipShape(.capsule)
            }

            Text("Mã bộ: \(pack.packID) · \(pack.totalQuestionCount) câu (\(pack.groups.count) nhóm) · \(partSummary)")
                .font(.footnote)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                Label(
                    isBundledStarter ? "Bộ mẫu đi kèm" : "Đã nhập từ Tệp",
                    systemImage: isBundledStarter ? "sparkles" : "square.and.arrow.down.on.square"
                )
                .font(.caption2)
                .foregroundStyle(.secondary)

                if isProtected {
                    Label("Đang dùng trong phiên", systemImage: "lock.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

private struct LibraryPacksFooterText: View {
    let retainedArchivedCount: Int

    var body: some View {
        if retainedArchivedCount > 0 {
            Text("Đang tạm giữ \(retainedArchivedCount) phiên bản media cũ cho phiên báo thức chưa kết thúc; hệ thống tự dọn sau khi hoàn tất phiên.")
        } else {
            Text("Bộ đang phục vụ phiên báo thức chưa đóng sẽ được khóa xóa để bảo toàn câu hỏi và âm thanh.")
        }
    }
}

private struct LibraryImportGuideCard: View {
    let onImportFolder: () -> Void
    let onImportJSON: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("• Gói có âm thanh/hình ảnh (Part 1–4, 7): chuẩn bị thư mục gồm questions.json cùng thư mục con audio/ và images/, tải sẵn về máy rồi chọn thư mục.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text("• Gói thuần văn bản (Part 5–7 không ảnh): có thể chọn trực tiếp một tệp .json đơn lẻ.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                Button(action: onImportFolder) {
                    Label("Chọn thư mục", systemImage: "folder")
                }
                .buttonStyle(.bordered)

                Button(action: onImportJSON) {
                    Label("Chọn tệp JSON", systemImage: "doc.text")
                }
                .buttonStyle(.bordered)
            }
            .padding(.top, 2)
        }
        .padding(.vertical, 2)
    }
}

private struct InstalledPackDetailView: View {
    let pack: ContentPack
    let isBundledStarter: Bool
    let isProtected: Bool
    let onRequestDelete: () -> Void

    @State private var revealAnswers = false

    var body: some View {
        List {
            Section("Thông tin bộ đề") {
                LabeledContent("Tên bộ", value: pack.title)
                LabeledContent("Mã packID", value: pack.packID)
                LabeledContent("Phiên bản", value: "v\(pack.version)")
                LabeledContent("Nguồn", value: isBundledStarter ? "Bộ mẫu đi kèm" : "Nhập cá nhân")
                LabeledContent("Quy mô", value: "\(pack.totalQuestionCount) câu · \(pack.groups.count) nhóm")
                LabeledContent("Tệp media tham chiếu", value: "\(BankEngine.referencedMediaPaths(in: pack).count) tệp")
            }

            Section {
                Toggle("Hiện đáp án & lời giải để rà soát", isOn: $revealAnswers)
            } footer: {
                Text("Mặc định ẩn đáp án để tránh lộ bài trước phiên báo thức.")
            }

            PackGroupsPreviewSections(groups: pack.groups, revealAnswers: revealAnswers)

            Section {
                if isProtected {
                    Label(
                        "Bộ này đang dùng trong phiên chưa kết thúc — chỉ xóa được sau khi phiên đóng.",
                        systemImage: "lock.fill"
                    )
                    .font(.footnote)
                    .foregroundStyle(.orange)
                } else {
                    Button(role: .destructive, action: onRequestDelete) {
                        Label("Xóa bộ câu hỏi này", systemImage: "trash")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(pack.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Staged Import Preview & Upgrade Confirmation Sheet

private struct StagedImportPreviewSheet: View {
    let staged: StagedPackImport
    let isPreviousVersionInUse: Bool
    let onCancel: () -> Void
    let onConfirm: () -> Void

    @State private var revealAnswers = false

    var body: some View {
        NavigationStack {
            List {
                if let oldVersion = staged.previousVersion {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Label(
                                "Nâng cấp phiên bản v\(oldVersion) → v\(staged.pack.version)",
                                systemImage: "arrow.up.doc.fill"
                            )
                            .font(.headline)
                            .foregroundStyle(.teal)

                            Text(
                                isPreviousVersionInUse
                                    ? "Phiên báo thức hiện tại đang dùng bản v\(oldVersion). Khi xác nhận, các lượt mới sẽ dùng v\(staged.pack.version), còn tệp media của v\(oldVersion) vẫn được giữ nguyên cho đến khi phiên hiện tại kết thúc."
                                    : "Bản v\(staged.pack.version) sẽ thay thế bản v\(oldVersion) hiện hành cho các phiên báo thức tiếp theo."
                            )
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Tóm tắt kiểm tra hợp lệ") {
                    LabeledContent("Tên bộ", value: staged.pack.title)
                    LabeledContent("Mã packID", value: staged.pack.packID)
                    LabeledContent("Phiên bản", value: "v\(staged.pack.version)")
                    LabeledContent("Số lượng", value: "\(staged.pack.totalQuestionCount) câu · \(staged.pack.groups.count) nhóm")
                    LabeledContent(
                        "Giải mã media",
                        value: "\(staged.verifiedAudioCount) audio · \(staged.verifiedImageCount) ảnh đạt"
                    )
                }

                Section("Phân bố Part trong gói") {
                    PartDistributionList(
                        countsByPart: staged.countsByPart,
                        totalQuestions: staged.pack.totalQuestionCount
                    )
                }

                Section {
                    Toggle("Hiện đáp án & lời giải để kiểm tra", isOn: $revealAnswers)
                }

                PackGroupsPreviewSections(groups: staged.pack.groups, revealAnswers: revealAnswers)
            }
            .listStyle(.insetGrouped)
            .navigationTitle(staged.isUpgrade ? "Xác nhận nâng cấp" : "Xem trước bộ đề")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(staged.isUpgrade ? "Nâng cấp" : "Nhập vào kho", action: onConfirm)
                        .fontWeight(.semibold)
                }
            }
        }
        .tint(.teal)
    }
}

private struct PackGroupsPreviewSections: View {
    let groups: [QuestionGroup]
    let revealAnswers: Bool

    private static let optionLetters = ["A", "B", "C", "D"]

    var body: some View {
        ForEach(groups) { group in
            Section("Nhóm \(group.id) · Part \(group.part) (\(group.questions.count) câu)") {
                if let audio = group.audio {
                    Label(audio, systemImage: "waveform")
                        .font(.caption)
                        .foregroundStyle(.teal)
                }

                if let images = group.images, !images.isEmpty {
                    Label(images.joined(separator: ", "), systemImage: "photo")
                        .font(.caption)
                        .foregroundStyle(.teal)
                }

                if let passages = group.passages {
                    ForEach(Array(passages.enumerated()), id: \.offset) { idx, passage in
                        Text("Đoạn \(idx + 1): \(passage)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(4)
                    }
                }

                if revealAnswers, let transcript = group.transcript {
                    Text("Transcript: \(transcript)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                ForEach(group.questions) { question in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(question.prompt ?? "Câu \(question.id) (nghe theo băng)")
                            .font(.subheadline.weight(.medium))

                        ForEach(Array(question.choices.enumerated()), id: \.offset) { choiceIdx, choiceText in
                            let letter = choiceIdx < Self.optionLetters.count ? Self.optionLetters[choiceIdx] : "\(choiceIdx + 1)"
                            let isCorrect = revealAnswers && (choiceIdx == question.answer)

                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("\(letter).")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(isCorrect ? .teal : .secondary)
                                Text(choiceText)
                                    .font(.footnote)
                                    .fontWeight(isCorrect ? .semibold : .regular)
                                if isCorrect {
                                    Text("(Đáp án đúng)")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.teal)
                                }
                            }
                        }

                        if revealAnswers, let explanationVi = question.explanationVi {
                            Text("Giải thích: \(explanationVi)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }
}
