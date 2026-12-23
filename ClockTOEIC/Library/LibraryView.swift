import SwiftUI
import UniformTypeIdentifiers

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

    private static let partTitles: [Int: String] = [
        1: "Mô tả tranh",
        2: "Hỏi – Đáp",
        3: "Hội thoại ngắn",
        4: "Bài nói ngắn",
        5: "Điền câu",
        6: "Điền đoạn văn",
        7: "Đọc hiểu"
    ]

    private var readinessSummary: String {
        let sizes = BankEngine.supportedSessionCounts
        let ready = sizes.filter { BankEngine.canDraw(from: store.packs, count: $0) }
        if ready.count == sizes.count {
            return "Có thể làm bài 5, 10 hoặc 15 câu"
        }
        if ready.isEmpty {
            return "Chưa ghép được đề. Hãy thêm câu hỏi."
        }
        let readyList = ready.map(String.init).joined(separator: ", ")
        return "Có thể làm bài \(readyList) câu"
    }

    private var activeParts: [Int] {
        let counts = store.questionCountsByPart
        return (1...7).filter { counts[$0, default: 0] > 0 }
    }

    private var emptyPartsSummary: String? {
        let counts = store.questionCountsByPart
        let missing = (1...7).filter { counts[$0, default: 0] == 0 }
        guard !missing.isEmpty, missing.count < 7 else { return nil }
        return "Chưa có câu: Part " + missing.map(String.init).joined(separator: ", ")
    }

    var body: some View {
        NavigationStack {
            List {
                if let errorMessage = store.errorMessage {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Chưa thể nhập dữ liệu", systemImage: "exclamationmark.circle")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.white)

                            Text(errorMessage)
                                .font(.subheadline)
                                .foregroundStyle(Color.white.opacity(0.75))

                            Button("Đóng thông báo") {
                                store.clearError()
                            }
                            .font(.subheadline.weight(.medium))
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(Color.libraryElevated)
                }

                if let statusMessage = store.statusMessage {
                    Section {
                        HStack(spacing: 12) {
                            Text(statusMessage)
                                .font(.subheadline)
                                .foregroundStyle(Color.white.opacity(0.88))

                            Spacer(minLength: 8)

                            Button {
                                store.clearStatusMessage()
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Color.white.opacity(0.6))
                                    .frame(minWidth: 36, minHeight: 36)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Đóng thông báo")
                        }
                    }
                    .listRowBackground(Color.librarySurface)
                }

                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(store.totalAvailableQuestions)")
                                .font(.largeTitle.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(Color.white)
                            Text("câu khả dụng")
                                .font(.title3.weight(.medium))
                                .foregroundStyle(Color.white.opacity(0.72))
                        }

                        Text(store.packs.isEmpty ? "Nhập bộ câu hỏi đầu tiên từ Tệp để đặt báo thức." : readinessSummary)
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.6))
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)

                    Button {
                        presentImporter(for: [.folder])
                    } label: {
                        Label("Nhập thư mục có ảnh hoặc âm thanh", systemImage: "folder.badge.plus")
                            .font(.body.weight(.medium))
                            .foregroundStyle(Color.white)
                    }

                    Button {
                        presentImporter(for: [.json])
                    } label: {
                        Label("Nhập tệp JSON", systemImage: "doc.badge.plus")
                            .font(.body.weight(.medium))
                            .foregroundStyle(Color.white)
                    }

                    if store.canRestoreStarterPack {
                        Button {
                            store.restoreStarterPack()
                        } label: {
                            Label("Khôi phục bộ mẫu đi kèm (15 câu)", systemImage: "arrow.counterclockwise")
                                .font(.body)
                                .foregroundStyle(Color.white.opacity(0.82))
                        }
                    }
                }
                .listRowBackground(Color.librarySurface)

                if !store.packs.isEmpty {
                    Section {
                        ForEach(store.packs, id: \.packID) { pack in
                            let isProtected = store.isPackProtected(pack, protectedIDs: protectedIDs)
                            NavigationLink {
                                InstalledPackDetailView(
                                    pack: pack,
                                    isBundledStarter: store.isBundledStarter(pack),
                                    isProtected: isProtected,
                                    partTitles: Self.partTitles,
                                    onRequestDelete: { packPendingDeletion = pack }
                                )
                            } label: {
                                PackRow(
                                    pack: pack,
                                    isBundledStarter: store.isBundledStarter(pack),
                                    isProtected: isProtected
                                )
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                if !isProtected {
                                    Button {
                                        packPendingDeletion = pack
                                    } label: {
                                        Label("Xóa", systemImage: "trash")
                                    }
                                    .tint(Color(white: 0.24))
                                }
                            }
                        }
                    } header: {
                        Text("Bộ câu hỏi (\(store.packs.count))")
                    } footer: {
                        if store.retainedArchivedVersionCount > 0 {
                            Text("Đang giữ tạm \(store.retainedArchivedVersionCount) bản media cũ cho phiên chưa kết thúc.")
                        }
                    }
                    .listRowBackground(Color.librarySurface)

                    if !activeParts.isEmpty {
                        Section {
                            ForEach(activeParts, id: \.self) { part in
                                let count = store.questionCountsByPart[part, default: 0]
                                LabeledContent(
                                    "Part \(part) · \(Self.partTitles[part] ?? "")",
                                    value: "\(count) câu"
                                )
                                .monospacedDigit()
                            }
                        } header: {
                            Text("Phân bố theo Part")
                        } footer: {
                            if let emptyPartsSummary {
                                Text(emptyPartsSummary)
                            }
                        }
                        .listRowBackground(Color.librarySurface)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Kho câu hỏi")
            .navigationBarTitleDisplayMode(.large)
            .toolbarColorScheme(.dark, for: .navigationBar)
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
                    partTitles: Self.partTitles,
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
                Button("Xóa '\(pack.title)'") {
                    store.deletePack(pack, protectedIDs: protectedIDs)
                    packPendingDeletion = nil
                }
                Button("Hủy", role: .cancel) {
                    packPendingDeletion = nil
                }
            } message: { pack in
                Text("Bộ '\(pack.title)' (v\(pack.version) · \(pack.totalQuestionCount) câu) sẽ bị gỡ khỏi máy. Giữ bản nguồn JSON bên ngoài nếu muốn nhập lại.")
            }
            .task {
                store.pruneArchivedVersions(protectedIDs: protectedIDs)
            }
            .onChange(of: protectedIDs) { _, updatedProtectedIDs in
                store.pruneArchivedVersions(protectedIDs: updatedProtectedIDs)
            }
        }
        .tint(Color.white)
        .preferredColorScheme(.dark)
    }

    private func presentImporter(for types: [UTType]) {
        importerContentTypes = types
        isShowingFileImporter = true
    }
}

private extension Color {
    static let librarySurface = Color(white: 0.09)
    static let libraryElevated = Color(white: 0.13)
}

private struct PackRow: View {
    let pack: ContentPack
    let isBundledStarter: Bool
    let isProtected: Bool

    private var partSummary: String {
        let parts = Set(pack.groups.map(\.part)).sorted()
        return parts.isEmpty ? "—" : "Part " + parts.map(String.init).joined(separator: ", ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(pack.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.white)
                Spacer(minLength: 8)
                Text("v\(pack.version)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Color.white.opacity(0.55))
            }

            Text("\(pack.totalQuestionCount) câu · \(partSummary) · \(isBundledStarter ? "Đi kèm" : pack.packID)")
                .font(.subheadline)
                .foregroundStyle(Color.white.opacity(0.6))

            if isProtected {
                Label("Đang dùng trong phiên", systemImage: "lock.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.82))
                    .padding(.top, 2)
            }
        }
        .padding(.vertical, 2)
    }
}

private struct InstalledPackDetailView: View {
    let pack: ContentPack
    let isBundledStarter: Bool
    let isProtected: Bool
    let partTitles: [Int: String]
    let onRequestDelete: () -> Void

    @State private var revealAnswers = false

    private var activeParts: [Int] {
        let counts = (try? BankEngine.questionCountsByPart(in: [pack])) ?? [:]
        return (1...7).filter { counts[$0, default: 0] > 0 }
    }

    var body: some View {
        List {
            Section("Thông tin") {
                LabeledContent("Mã bộ", value: pack.packID)
                LabeledContent("Phiên bản", value: "v\(pack.version)")
                LabeledContent("Nguồn", value: isBundledStarter ? "Bộ mẫu đi kèm" : "Nhập từ Tệp")
                LabeledContent("Quy mô", value: "\(pack.totalQuestionCount) câu · \(pack.groups.count) nhóm")
                let mediaCount = BankEngine.referencedMediaPaths(in: pack).count
                if mediaCount > 0 {
                    LabeledContent("Tệp media", value: "\(mediaCount) tệp")
                }
            }
            .listRowBackground(Color.librarySurface)

            if activeParts.count > 1 {
                let counts = (try? BankEngine.questionCountsByPart(in: [pack])) ?? [:]
                Section("Phân bố Part") {
                    ForEach(activeParts, id: \.self) { part in
                        LabeledContent(
                            "Part \(part) · \(partTitles[part] ?? "")",
                            value: "\(counts[part, default: 0]) câu"
                        )
                        .monospacedDigit()
                    }
                }
                .listRowBackground(Color.librarySurface)
            }

            Section {
                Toggle("Hiện đáp án và lời giải", isOn: $revealAnswers)
                    .tint(Color(white: 0.42))
            } footer: {
                Text("Mặc định ẩn để không lộ bài trước giờ báo thức.")
            }
            .listRowBackground(Color.librarySurface)

            PackGroupsPreviewSections(groups: pack.groups, revealAnswers: revealAnswers)

            Section {
                if isProtected {
                    Label(
                        "Đang dùng trong phiên chưa kết thúc — chỉ xóa được sau khi đóng phiên.",
                        systemImage: "lock.fill"
                    )
                    .font(.footnote)
                    .foregroundStyle(Color.white.opacity(0.75))
                } else {
                    Button(action: onRequestDelete) {
                        Label("Xóa bộ câu hỏi này", systemImage: "trash")
                            .foregroundStyle(Color.white)
                    }
                }
            }
            .listRowBackground(Color.librarySurface)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.black.ignoresSafeArea())
        .navigationTitle(pack.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .preferredColorScheme(.dark)
    }
}

private struct StagedImportPreviewSheet: View {
    let staged: StagedPackImport
    let isPreviousVersionInUse: Bool
    let partTitles: [Int: String]
    let onCancel: () -> Void
    let onConfirm: () -> Void

    @State private var revealAnswers = false

    private var activeParts: [Int] {
        (1...7).filter { staged.countsByPart[$0, default: 0] > 0 }
    }

    var body: some View {
        NavigationStack {
            List {
                if let oldVersion = staged.previousVersion {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Nâng cấp v\(oldVersion) → v\(staged.pack.version)")
                                .font(.headline)
                                .foregroundStyle(Color.white)

                            Text(
                                isPreviousVersionInUse
                                    ? "Phiên đang mở vẫn giữ media v\(oldVersion); các phiên mới dùng v\(staged.pack.version)."
                                    : "Bản v\(staged.pack.version) sẽ thay thế bản v\(oldVersion) hiện hành."
                            )
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.7))
                        }
                        .padding(.vertical, 2)
                    }
                    .listRowBackground(Color.libraryElevated)
                }

                Section("Kiểm tra hợp lệ") {
                    LabeledContent("Tên bộ", value: staged.pack.title)
                    LabeledContent("Mã bộ", value: staged.pack.packID)
                    LabeledContent("Phiên bản", value: "v\(staged.pack.version)")
                    LabeledContent("Quy mô", value: "\(staged.pack.totalQuestionCount) câu · \(staged.pack.groups.count) nhóm")
                    if staged.verifiedAudioCount > 0 || staged.verifiedImageCount > 0 {
                        LabeledContent("Media đạt", value: "\(staged.verifiedAudioCount) audio · \(staged.verifiedImageCount) ảnh")
                    }
                }
                .listRowBackground(Color.librarySurface)

                if !activeParts.isEmpty {
                    Section("Phân bố Part") {
                        ForEach(activeParts, id: \.self) { part in
                            LabeledContent(
                                "Part \(part) · \(partTitles[part] ?? "")",
                                value: "\(staged.countsByPart[part, default: 0]) câu"
                            )
                            .monospacedDigit()
                        }
                    }
                    .listRowBackground(Color.librarySurface)
                }

                Section {
                    Toggle("Hiện đáp án và lời giải", isOn: $revealAnswers)
                        .tint(Color(white: 0.42))
                }
                .listRowBackground(Color.librarySurface)

                PackGroupsPreviewSections(groups: staged.pack.groups, revealAnswers: revealAnswers)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.black.ignoresSafeArea())
            .navigationTitle(staged.isUpgrade ? "Xác nhận nâng cấp" : "Xem trước bộ đề")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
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
        .tint(Color.white)
        .preferredColorScheme(.dark)
    }
}

private struct PackGroupsPreviewSections: View {
    let groups: [QuestionGroup]
    let revealAnswers: Bool

    private static let optionLetters = ["A", "B", "C", "D"]

    private struct IndexedText: Identifiable {
        let id: Int
        let text: String
    }

    var body: some View {
        ForEach(groups) { group in
            Section("Nhóm \(group.id) · Part \(group.part) (\(group.questions.count) câu)") {
                if let audio = group.audio {
                    Label(audio, systemImage: "waveform")
                        .font(.footnote)
                        .foregroundStyle(Color.white.opacity(0.75))
                }

                if let images = group.images, !images.isEmpty {
                    Label(images.joined(separator: ", "), systemImage: "photo")
                        .font(.footnote)
                        .foregroundStyle(Color.white.opacity(0.75))
                }

                if let passages = group.passages {
                    let items = passages.enumerated().map { IndexedText(id: $0.offset, text: $0.element) }
                    ForEach(items) { item in
                        Text(item.text)
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.68))
                            .lineLimit(4)
                    }
                }

                if revealAnswers, let transcript = group.transcript {
                    Text("Transcript: \(transcript)")
                        .font(.footnote)
                        .foregroundStyle(Color.white.opacity(0.65))
                }

                ForEach(group.questions) { question in
                    let choices = question.choices.enumerated().map { IndexedText(id: $0.offset, text: $0.element) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(question.prompt ?? "Câu \(question.id) (nghe theo băng)")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.white)

                        ForEach(choices) { choice in
                            let letter = choice.id < Self.optionLetters.count ? Self.optionLetters[choice.id] : "\(choice.id + 1)"
                            let isCorrect = revealAnswers && (choice.id == question.answer)

                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("\(letter).")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(isCorrect ? Color.white : Color.white.opacity(0.48))
                                Text(choice.text)
                                    .font(.subheadline)
                                    .fontWeight(isCorrect ? .semibold : .regular)
                                    .foregroundStyle(isCorrect ? Color.white : Color.white.opacity(0.72))
                                if isCorrect {
                                    Text("Đúng")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Color.white)
                                }
                            }
                        }

                        if revealAnswers, let explanationVi = question.explanationVi {
                            Text(explanationVi)
                                .font(.footnote)
                                .foregroundStyle(Color.white.opacity(0.65))
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .listRowBackground(Color.librarySurface)
        }
    }
}
