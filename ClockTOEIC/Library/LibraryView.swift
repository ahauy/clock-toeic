import SwiftUI
import UniformTypeIdentifiers

/// Màn hình quản lý Kho câu hỏi TOEIC theo phong cách đơn sắc tối (đen – trắng – xám trung tính):
/// tinh gọn thông tin trọng tâm, nhập gói offline từ Tệp, xem trước nâng cấp và khóa bảo vệ bộ đang dùng.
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
            libraryContent
            .navigationTitle("Kho câu hỏi")
            .navigationBarTitleDisplayMode(.large)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            presentImporter(for: [.folder])
                        } label: {
                            Label("Thư mục gói (có audio / ảnh)", systemImage: "folder.badge.plus")
                        }

                        Button {
                            presentImporter(for: [.json])
                        } label: {
                            Label("Tệp JSON lẻ (thuần chữ)", systemImage: "doc.badge.plus")
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Color.white)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.white.opacity(0.12)))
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
                Button("Xóa '\(pack.title)'") {
                    store.deletePack(pack, protectedIDs: protectedIDs)
                    packPendingDeletion = nil
                }
                Button("Hủy", role: .cancel) {
                    packPendingDeletion = nil
                }
            } message: { pack in
                Text("Bộ '\(pack.title)' (v\(pack.version) · \(pack.totalQuestionCount) câu) sẽ bị gỡ khỏi máy. Hãy giữ bản nguồn JSON bên ngoài nếu muốn nhập lại.")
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

    private var packList: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("BỘ CÂU HỎI")
                    .font(.caption.weight(.bold))
                    .tracking(1.6)
                    .foregroundStyle(Color.white.opacity(0.5))
                Spacer()
                Text("\(store.packs.count) bộ")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color.white.opacity(0.45))
            }
            .padding(.horizontal, 4)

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
                    ContentPackCardRow(
                        pack: pack,
                        isBundledStarter: store.isBundledStarter(pack),
                        isProtected: isProtected
                    )
                }
                .buttonStyle(.plain)
                .contextMenu {
                    if !isProtected {
                        Button {
                            packPendingDeletion = pack
                        } label: {
                            Label("Xóa bộ câu hỏi", systemImage: "trash")
                        }
                    }
                }
            }

            if store.canRestoreStarterPack {
                Button("Khôi phục bộ câu mẫu", systemImage: "arrow.counterclockwise") {
                    store.restoreStarterPack()
                }
                .buttonStyle(.bordered)
            }

            LibraryFooterNote(retainedArchivedCount: store.retainedArchivedVersionCount)
                .padding(.horizontal, 4)
                .padding(.top, 2)
        }
    }

    private var libraryContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let errorMessage = store.errorMessage {
                    LibraryErrorCard(
                        message: errorMessage,
                        onRetryFolder: { presentImporter(for: [.folder]) },
                        onRetryJSON: { presentImporter(for: [.json]) },
                        onDismiss: { store.clearError() }
                    )
                }

                if let statusMessage = store.statusMessage {
                    LibraryStatusCard(
                        message: statusMessage,
                        onDismiss: { store.clearStatusMessage() }
                    )
                }

                if store.packs.isEmpty {
                    LibraryEmptyCard(
                        canRestoreStarter: store.canRestoreStarterPack,
                        onImportFolder: { presentImporter(for: [.folder]) },
                        onImportJSON: { presentImporter(for: [.json]) },
                        onRestoreStarter: { store.restoreStarterPack() }
                    )
                } else {
                    LibraryHeroSummaryCard(
                        store: store,
                        onImportFolder: { presentImporter(for: [.folder]) },
                        onImportJSON: { presentImporter(for: [.json]) }
                    )

                    PartDistributionCard(
                        countsByPart: store.questionCountsByPart,
                        totalQuestions: store.totalAvailableQuestions
                    )

                    packList
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Color.black.ignoresSafeArea())
    }

    private func presentImporter(for types: [UTType]) {
        importerContentTypes = types
        isShowingFileImporter = true
    }
}

private struct SessionSizeBadge: View {
    let count: Int
    let ready: Bool

    var body: some View {
        Text(String(count))
            .font(.caption.bold().monospacedDigit())
            .frame(minWidth: 32, minHeight: 28)
            .foregroundStyle(ready ? Color.black : Color.white.opacity(0.65))
            .background(ready ? Color.white : Color.clear, in: .capsule)
            .overlay { Capsule().strokeBorder(.white.opacity(0.25)) }
            .accessibilityLabel("\(count) câu")
            .accessibilityValue(ready ? "Đủ câu" : "Chưa đủ tổ hợp nhóm")
    }
}

private struct LibraryHeroSummaryCard: View {
    let store: LibraryStore
    let onImportFolder: () -> Void
    let onImportJSON: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("TỔNG KHO OFFLINE")
                        .font(.caption.weight(.bold))
                        .tracking(1.6)
                        .foregroundStyle(Color.white.opacity(0.48))

                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(store.totalAvailableQuestions)")
                            .font(.system(size: 46, weight: .bold, design: .default))
                            .monospacedDigit()
                            .foregroundStyle(Color.white)
                        Text("câu")
                            .font(.title3.weight(.medium))
                            .foregroundStyle(Color.white.opacity(0.62))
                    }
                }

                Spacer()

                HStack(spacing: 6) {
                    ForEach(BankEngine.supportedSessionCounts, id: \.self) { targetCount in
                        let ready = BankEngine.canDraw(from: store.packs, count: targetCount)
                        SessionSizeBadge(count: targetCount, ready: ready)
                    }
                }
            }

            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(height: 1)

            HStack(spacing: 10) {
                Button(action: onImportFolder) {
                    HStack(spacing: 6) {
                        Image(systemName: "folder.badge.plus")
                        Text("Nhập thư mục")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.black)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.white)
                    )
                }
                .buttonStyle(.plain)

                Button(action: onImportJSON) {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.badge.plus")
                        Text("Nhập JSON")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(white: 0.13))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(white: 0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
}

private struct PartDistributionCard: View {
    let countsByPart: [Int: Int]
    let totalQuestions: Int

    fileprivate static let partTitles: [Int: String] = [
        1: "Mô tả tranh",
        2: "Hỏi – Đáp",
        3: "Hội thoại ngắn",
        4: "Bài nói ngắn",
        5: "Điền câu",
        6: "Điền đoạn văn",
        7: "Đọc hiểu"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("PHÂN BỐ 7 PART")
                .font(.caption.weight(.bold))
                .tracking(1.6)
                .foregroundStyle(Color.white.opacity(0.48))

            VStack(spacing: 10) {
                ForEach(1...7, id: \.self) { part in
                    let count = countsByPart[part, default: 0]
                    let ratio = totalQuestions > 0 ? Double(count) / Double(totalQuestions) : 0

                    HStack(spacing: 12) {
                        Text("P\(part)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(count > 0 ? Color.white : Color.white.opacity(0.35))
                            .frame(width: 26, alignment: .leading)

                        Text(Self.partTitles[part] ?? "")
                            .font(.footnote)
                            .foregroundStyle(count > 0 ? Color.white.opacity(0.85) : Color.white.opacity(0.38))
                            .lineLimit(1)

                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.08))
                                if count > 0 {
                                    Capsule()
                                        .fill(Color.white)
                                        .frame(width: max(6, proxy.size.width * ratio))
                                }
                            }
                            .frame(maxHeight: .infinity, alignment: .center)
                        }
                        .frame(height: 4)
                        .accessibilityHidden(true)

                        Text("\(count)")
                            .font(.footnote.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(count > 0 ? Color.white : Color.white.opacity(0.35))
                            .frame(width: 30, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Part \(part), \(Self.partTitles[part] ?? ""): \(count) câu")
                }
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(white: 0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
}

private struct ContentPackCardRow: View {
    let pack: ContentPack
    let isBundledStarter: Bool
    let isProtected: Bool

    private var partSummary: String {
        let parts = Set(pack.groups.map(\.part)).sorted()
        let list = parts.map { "P\($0)" }.joined(separator: " · ")
        return list.isEmpty ? "—" : list
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(pack.title)
                        .font(.headline)
                        .foregroundStyle(Color.white)
                        .multilineTextAlignment(.leading)

                    Text("v\(pack.version)")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .foregroundStyle(Color.white.opacity(0.85))
                        .background(Capsule().fill(Color.white.opacity(0.14)))
                }

                Text("\(pack.totalQuestionCount) câu · \(partSummary) · \(isBundledStarter ? "Đi kèm" : pack.packID)")
                    .font(.footnote)
                    .foregroundStyle(Color.white.opacity(0.55))
                    .lineLimit(1)

                if isProtected {
                    HStack(spacing: 5) {
                        Image(systemName: "lock.fill")
                            .font(.caption2)
                        Text("Đang dùng trong phiên")
                            .font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(Color.white.opacity(0.85))
                    .padding(.top, 2)
                }
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.white.opacity(0.32))
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(white: 0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
}

private struct LibraryErrorCard: View {
    let message: String
    let onRetryFolder: () -> Void
    let onRetryJSON: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Color.white)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Chưa thể nhập dữ liệu")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(Color.white.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 10) {
                Menu {
                    Button("Chọn lại thư mục gói", systemImage: "folder", action: onRetryFolder)
                    Button("Chọn lại tệp JSON lẻ", systemImage: "doc.text", action: onRetryJSON)
                } label: {
                    Label("Chọn tệp khác", systemImage: "arrow.clockwise")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.black)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 36)
                        .background(Capsule().fill(Color.white))
                }

                Button(action: onDismiss) {
                    Text("Đóng")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 36)
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(white: 0.1))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(Color.white.opacity(0.32), lineWidth: 1)
        )
    }
}

private struct LibraryStatusCard: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color.white)
                .accessibilityHidden(true)

            Text(message)
                .font(.footnote)
                .foregroundStyle(Color.white.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.white.opacity(0.6))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Đóng thông báo")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(white: 0.09))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        )
    }
}

private struct LibraryEmptyCard: View {
    let canRestoreStarter: Bool
    let onImportFolder: () -> Void
    let onImportJSON: () -> Void
    let onRestoreStarter: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("CHƯA CÓ CÂU HỎI")
                .font(.caption.weight(.bold))
                .tracking(1.6)
                .foregroundStyle(Color.white.opacity(0.48))

            Text("Nhập bộ câu hỏi đầu tiên từ ứng dụng Tệp để bắt đầu đặt báo thức.")
                .font(.body)
                .foregroundStyle(Color.white.opacity(0.78))

            VStack(spacing: 10) {
                Button(action: onImportFolder) {
                    Label("Nhập thư mục gói (audio / ảnh)", systemImage: "folder.badge.plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.black)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white))
                }
                .buttonStyle(.plain)

                Button(action: onImportJSON) {
                    Label("Nhập tệp JSON thuần chữ", systemImage: "doc.badge.plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color(white: 0.12)))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)

                if canRestoreStarter {
                    Button(action: onRestoreStarter) {
                        Text("Khôi phục bộ mẫu đi kèm (15 câu)")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Color.white.opacity(0.78))
                            .padding(.top, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(white: 0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }
}

private struct LibraryFooterNote: View {
    let retainedArchivedCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if retainedArchivedCount > 0 {
                Text("Đang giữ tạm \(retainedArchivedCount) bản media cũ cho phiên chưa kết thúc; tự dọn khi đóng phiên.")
            } else {
                Text("Gói có audio/ảnh chọn cả thư mục chứa questions.json; gói thuần chữ chọn trực tiếp tệp .json.")
            }
        }
        .font(.caption)
        .foregroundStyle(Color.white.opacity(0.42))
    }
}

// MARK: - Detail & Staged Preview Screens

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
                LabeledContent("Media", value: "\(BankEngine.referencedMediaPaths(in: pack).count) tệp")
            }
            .listRowBackground(Color(white: 0.08))

            Section {
                Toggle("Hiện đáp án & lời giải", isOn: $revealAnswers)
                    .tint(Color(white: 0.42))
            } footer: {
                Text("Mặc định ẩn đáp án để không lộ bài trước giờ báo thức.")
            }
            .listRowBackground(Color(white: 0.08))

            PackGroupsPreviewSections(groups: pack.groups, revealAnswers: revealAnswers)

            Section {
                if isProtected {
                    Label(
                        "Bộ này đang phục vụ phiên chưa kết thúc — chỉ xóa được sau khi đóng phiên.",
                        systemImage: "lock.fill"
                    )
                    .font(.footnote)
                    .foregroundStyle(Color.white.opacity(0.75))
                } else {
                    Button(action: onRequestDelete) {
                        HStack {
                            Image(systemName: "trash")
                            Text("Xóa bộ câu hỏi này")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                    }
                }
            }
            .listRowBackground(Color(white: 0.08))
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
                                "Nâng cấp v\(oldVersion) → v\(staged.pack.version)",
                                systemImage: "arrow.up.doc.fill"
                            )
                            .font(.headline)
                            .foregroundStyle(Color.white)

                            Text(
                                isPreviousVersionInUse
                                    ? "Phiên đang mở vẫn giữ media v\(oldVersion); các phiên mới sẽ dùng v\(staged.pack.version)."
                                    : "Bản v\(staged.pack.version) sẽ thay thế bản v\(oldVersion) hiện hành."
                            )
                            .font(.footnote)
                            .foregroundStyle(Color.white.opacity(0.68))
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(Color(white: 0.08))
                }

                Section("Kiểm tra hợp lệ") {
                    LabeledContent("Tên bộ", value: staged.pack.title)
                    LabeledContent("Mã packID", value: staged.pack.packID)
                    LabeledContent("Phiên bản", value: "v\(staged.pack.version)")
                    LabeledContent("Quy mô", value: "\(staged.pack.totalQuestionCount) câu · \(staged.pack.groups.count) nhóm")
                    LabeledContent("Media đạt", value: "\(staged.verifiedAudioCount) audio · \(staged.verifiedImageCount) ảnh")
                }
                .listRowBackground(Color(white: 0.08))

                Section("Phân bố Part") {
                    ForEach(1...7, id: \.self) { part in
                        let count = staged.countsByPart[part, default: 0]
                        if count > 0 {
                            LabeledContent(
                                "Part \(part) · \(PartDistributionCard.partTitles[part] ?? "")",
                                value: "\(count) câu"
                            )
                        }
                    }
                }
                .listRowBackground(Color(white: 0.08))

                Section {
                    Toggle("Hiện đáp án & lời giải", isOn: $revealAnswers)
                        .tint(Color(white: 0.42))
                }
                .listRowBackground(Color(white: 0.08))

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

    var body: some View {
        ForEach(groups) { group in
            Section("Nhóm \(group.id) · Part \(group.part) (\(group.questions.count) câu)") {
                if let audio = group.audio {
                    Label(audio, systemImage: "waveform")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.75))
                }

                if let images = group.images, !images.isEmpty {
                    Label(images.joined(separator: ", "), systemImage: "photo")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.75))
                }

                if let passages = group.passages {
                    ForEach(Array(passages.enumerated()), id: \.offset) { idx, passage in
                        Text("Đoạn \(idx + 1): \(passage)")
                            .font(.footnote)
                            .foregroundStyle(Color.white.opacity(0.62))
                            .lineLimit(4)
                    }
                }

                if revealAnswers, let transcript = group.transcript {
                    Text("Transcript: \(transcript)")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.62))
                }

                ForEach(group.questions) { question in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(question.prompt ?? "Câu \(question.id) (nghe theo băng)")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.white)

                        ForEach(Array(question.choices.enumerated()), id: \.offset) { choiceIdx, choiceText in
                            let letter = choiceIdx < Self.optionLetters.count ? Self.optionLetters[choiceIdx] : "\(choiceIdx + 1)"
                            let isCorrect = revealAnswers && (choiceIdx == question.answer)

                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("\(letter).")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(isCorrect ? Color.white : Color.white.opacity(0.45))
                                Text(choiceText)
                                    .font(.footnote)
                                    .fontWeight(isCorrect ? .semibold : .regular)
                                    .foregroundStyle(isCorrect ? Color.white : Color.white.opacity(0.72))
                                if isCorrect {
                                    Text("ĐÚNG")
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1)
                                        .foregroundStyle(Color.black)
                                        .background(Capsule().fill(Color.white))
                                }
                            }
                        }

                        if revealAnswers, let explanationVi = question.explanationVi {
                            Text("Giải thích: \(explanationVi)")
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.62))
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .listRowBackground(Color(white: 0.08))
        }
    }
}
