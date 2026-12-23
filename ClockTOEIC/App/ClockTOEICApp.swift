import SwiftUI
import AlarmKit

@main
struct ClockTOEICApp: App {
    @Environment(\.scenePhase) private var phase
    @State private var store = WakeStore.shared

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
                .tint(Color.brand)
                .task {
                    for await alarms in AlarmBridge.manager.alarmUpdates {
                        store.reconcile(alarms)
                    }
                }
                .task(id: phase) {
                    if phase == .active { await store.activate() }
                }
        }
    }
}

extension Color {
    static let brand = Color(red: 0.02, green: 0.55, blue: 0.52)
}

struct RootView: View {
    @Bindable var store: WakeStore
    @State private var edit: WakeSession?
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            Tab("Báo thức", systemImage: "alarm", value: 0) {
                AlarmList(store: store, edit: $edit)
            }
            Tab("Kho câu hỏi", systemImage: "books.vertical", value: 1) {
                LibraryView(store: store.library, protectedIDs: store.protectedIDs)
            }
        }
        .onChange(of: store.presented) { _, id in
            if id != nil { edit = nil; tab = 0 }
        }
        .sheet(item: $edit) { item in
            AlarmEditor(store: store, initial: item).id(item.id)
        }
        .fullScreenCover(isPresented: Binding(get: { store.presented != nil }, set: { if !$0 { store.presented = nil } })) {
            if let id = store.presented {
                ChallengeScreen(store: store, id: id)
                    .id(id)
                    .interactiveDismissDisabled()
                    .wakeErrors(store)
            }
        }
        .wakeErrors(store)
    }
}

extension View {
    func wakeErrors(_ store: WakeStore) -> some View {
        alert("Clock TOEIC", isPresented: Binding(get: { store.message != nil },
                                                set: { if !$0 { store.message = nil } })) {
            Button("Đóng", role: .cancel) { store.message = nil }
            if AlarmBridge.manager.authorizationState == .denied,
               let url = URL(string: UIApplication.openSettingsURLString) {
                Link("Cài đặt", destination: url)
            }
        } message: { Text(store.message ?? "") }
    }
}

func nextTime(_ date: Date) -> Date {
    let cal = Calendar.current
    let match = cal.dateComponents([.hour, .minute], from: date)
    return cal.nextDate(after: Date(), matching: match, matchingPolicy: .nextTime) ?? date
}

private struct AlarmList: View {
    let store: WakeStore
    @Binding var edit: WakeSession?
    @State private var deletion: WakeSession?
    private var next: WakeSession? { store.sessions.first(where: \.enabled) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    MorningCard(next: next) { store.preview() }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                if store.sessions.isEmpty {
                    Section {
                        Button(action: add) {
                            Label("Đặt báo thức đầu tiên", systemImage: "plus.circle.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    } footer: {
                        Text("Chọn 5, 10 hoặc 15 câu. Trả lời đúng từng câu để hoàn thành nhiệm vụ buổi sáng.")
                    }
                } else {
                    Section("Lịch báo thức") {
                        ForEach(store.sessions) { item in
                            alarmRow(item)
                                .swipeActions {
                                    Button("Xóa", systemImage: "trash", role: .destructive) { deletion = item }
                                }
                        }
                    }
                }
            }
            .navigationTitle("Báo thức")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Thêm báo thức", systemImage: "plus", action: add)
                        .accessibilityIdentifier("addAlarm")
                }
            }
            .confirmationDialog("Xóa báo thức và dừng mọi lượt nhắc của phiên này?",
                                isPresented: Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } }),
                                titleVisibility: .visible, presenting: deletion) { item in
                Button("Xóa báo thức", role: .destructive) { store.delete(item.id) }
            }
        }
    }

    @ViewBuilder
    func alarmRow(_ item: WakeSession) -> some View {
        let due = item.enabled && item.scheduledAt <= Date()
        let problem = store.repairNeeded(item)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button {
                    if due { Task { await store.activate() } }
                    else { edit = item }
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.scheduledAt, format: .dateTime.hour().minute())
                            .font(.system(.largeTitle, design: .rounded, weight: .medium))
                        Text("\(item.count) câu · \(item.seconds) giây")
                            .font(.subheadline)
                        Text(status(item)).font(.caption).foregroundStyle(.secondary)
                    }
                    .foregroundStyle(item.enabled ? Color.primary : Color.secondary)
                }
                .buttonStyle(.plain)
                Spacer()
                Toggle("Bật báo thức", isOn: Binding(get: { item.enabled && !problem }, set: { on in
                    if on {
                        Task { _ = await store.save(WakeSession(id: item.id, at: nextTime(item.scheduledAt), count: item.count, seconds: item.seconds)) }
                    } else { store.finish(item.id, disable: true) }
                })).labelsHidden().disabled(store.saving || due || problem)
            }
            if problem {
                Button("Chưa đặt được chuông · Thử lại", systemImage: "exclamationmark.triangle") {
                    Task { await store.repair(item) }
                }.buttonStyle(.borderless).tint(.orange)
            }
            if due {
                Button("Mở thử thách") { Task { await store.activate() } }.buttonStyle(.bordered)
            }
        }
    }

    func status(_ item: WakeSession) -> String {
        switch item.phase {
        case .armed: item.scheduledAt.formatted(.dateTime.weekday(.wide).day().month())
        case .disabled: "Đã tắt"
        case .cancelled: "Đã hủy"
        case .waiting: "Nhắc lại \(item.retries)/10"
        case .solving: "Đang làm bài"
        case .overtime: "Đã hết giờ"
        case .completed: "Đã hoàn thành"
        case .missed: "Đã bỏ lỡ"
        }
    }

    func add() {
        let morning = Calendar.current.date(bySettingHour: 6, minute: 30, second: 0, of: .now) ?? .now
        edit = WakeSession(at: nextTime(morning), count: 5, seconds: 150)
    }
}

private struct MorningCard: View {
    let next: WakeSession?
    let preview: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("LẦN REO TIẾP THEO", systemImage: "sunrise.fill")
                .font(.caption.bold()).tracking(1.1).foregroundStyle(.mint)
            if let date = next?.registration?.fireAt {
                Text(date, format: .dateTime.hour().minute()).font(.system(.largeTitle, design: .rounded, weight: .semibold))
                Text(date, style: .relative).font(.subheadline)
            } else {
                Text("Chưa đặt giờ").font(.title.bold())
                Text("Thử một lượt trước khi đặt chuông.").font(.subheadline)
            }
            Button(action: preview) {
                Label("Thử 5 câu", systemImage: "play.fill").font(.subheadline.bold())
                    .padding(.horizontal, 6).frame(minHeight: 32)
            }
            .buttonStyle(.borderedProminent).tint(.white.opacity(0.17))
            .accessibilityIdentifier("preview")
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background {
            ZStack(alignment: .bottomTrailing) {
                LinearGradient(colors: [Color(red: 0.04, green: 0.14, blue: 0.21), Color(red: 0.03, green: 0.37, blue: 0.39)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                ZStack {
                    ForEach(0..<4) { i in
                        Circle().stroke(.mint.opacity(0.18), lineWidth: 1).frame(width: CGFloat(104 + i * 38))
                    }
                    Circle().fill(.linearGradient(colors: [.yellow, .orange], startPoint: .top, endPoint: .bottom))
                        .frame(width: 86)
                }.frame(width: 105, height: 85).offset(x: 2, y: 25)
            }
        }.clipShape(.rect(cornerRadius: 26))
    }
}

private struct AlarmEditor: View {
    let store: WakeStore
    let initial: WakeSession
    @Environment(\.dismiss) private var dismiss
    @State private var time: Date
    @State private var count: Int
    @State private var seconds: String
    @State private var customized: Bool

    init(store: WakeStore, initial: WakeSession) {
        self.store = store
        self.initial = initial
        _time = State(initialValue: initial.scheduledAt)
        _count = State(initialValue: initial.count)
        _seconds = State(initialValue: String(initial.seconds))
        _customized = State(initialValue: initial.seconds != initial.count * 30)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Giờ reo", selection: $time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity)
                Section("Thử thách") {
                    Picker("Số câu", selection: $count) {
                        ForEach(WakeSession.sizes, id: \.self) { n in Text("\(n) câu").tag(n) }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: count) { if !customized { seconds = String(count * 30) } }
                    HStack {
                        Text("Thời gian (giây)")
                        TextField("Giây", text: Binding(get: { seconds }, set: {
                            seconds = String($0.filter(\.isNumber).prefix(5))
                            customized = true
                        }))
                        .keyboardType(.numberPad).multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("duration")
                    }
                    Button("Dùng gợi ý · \(count * 30) giây") {
                        customized = false
                        seconds = String(count * 30)
                    }
                }
                Section {
                    Label(nextTime(time).formatted(.dateTime.weekday(.wide).day().month().hour().minute()), systemImage: "calendar")
                } footer: {
                    Text("Báo một lần. Nếu bạn dừng chuông mà chưa mở bài, ứng dụng sẽ nhắc sau 30 giây, tối đa 10 lần. Hết giờ làm bài, bấm Thêm thời gian để tiếp tục.")
                }
            }
            .navigationTitle("Đặt báo thức").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        guard let x = Int(seconds), x > 0 else { return }
                        let new = WakeSession(id: initial.id, at: nextTime(time), count: count, seconds: x)
                        Task { if await store.save(new) { dismiss() } }
                    }
                    .disabled(store.saving || (Int(seconds) ?? 0) <= 0)
                    .accessibilityIdentifier("saveAlarm")
                }
            }
        }.wakeErrors(store)
    }
}
