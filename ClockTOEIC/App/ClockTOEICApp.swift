import SwiftUI
import AlarmKit

@main
struct ClockTOEICApp: App {
    @Environment(\.scenePhase) private var phase
    @State private var store = WakeStore.shared

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
                .preferredColorScheme(.dark)
                .tint(.primary)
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
                    .preferredColorScheme(.light)
                    .tint(.black)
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
    private var next: WakeSession? {
        store.sessions.filter { $0.enabled && $0.registration != nil }
            .min { ($0.registration?.fireAt ?? .distantFuture) < ($1.registration?.fireAt ?? .distantFuture) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        if let next {
                            if next.scheduledAt <= .now { Task { await store.activate() } }
                            else { edit = next }
                        } else { add() }
                    } label: {
                        WakeDial(alarm: next)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(next == nil ? "Đặt báo thức" : "Mở báo thức")
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                if !store.sessions.isEmpty {
                    Section("Lịch báo thức") {
                        ForEach(store.sessions) { item in
                            alarmRow(item)
                                .swipeActions {
                                    Button("Xóa", systemImage: "trash") { deletion = item }
                                        .tint(.gray)
                                }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(.black)
            .navigationTitle("Báo thức")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Thử 5 câu") { store.preview() }
                        .font(.subheadline.weight(.medium))
                        .accessibilityIdentifier("preview")
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: add) {
                    Label("Đặt báo thức", systemImage: "plus")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 56)
                        .foregroundStyle(.black).background(.white, in: .capsule)
                }
                .accessibilityIdentifier("addAlarm")
                .padding(.horizontal, 24).padding(.vertical, 12)
                .background(.black, ignoresSafeAreaEdges: [])
            }
            .confirmationDialog("Xóa báo thức và dừng mọi lượt nhắc của phiên này?",
                                isPresented: Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } }),
                                titleVisibility: .visible, presenting: deletion) { item in
                Button("Xóa báo thức") { store.delete(item.id) }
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
                        Text(item.scheduledAt.clockDigits)
                            .font(.system(.largeTitle, design: .rounded, weight: .medium))
                        Text("\(item.count) câu · \(item.seconds) giây")
                            .font(.subheadline)
                        Text(status(item)).font(.caption).foregroundStyle(.secondary)
                    }
                    .foregroundStyle(item.enabled ? Color.primary : Color.secondary)
                }
                .buttonStyle(.plain)
                Spacer()
                Toggle("Báo thức lúc \(item.scheduledAt.clockDigits)", isOn: Binding(get: { item.enabled && !problem }, set: { on in
                    if on {
                        Task { _ = await store.save(item.rearmed(at: nextTime(item.scheduledAt))) }
                    } else { store.finish(item.id, disable: true) }
                })).tint(.gray).labelsHidden().disabled(store.saving || due || problem)
            }
            if problem {
                Button("Chưa đặt được chuông · Thử lại", systemImage: "exclamationmark.triangle") {
                    Task { await store.repair(item) }
                }.buttonStyle(.borderless).tint(.white)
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

private struct WakeDial: View {
    let alarm: WakeSession?

    var body: some View {
        TimelineView(.everyMinute) { context in
            let scheduled = alarm?.registration?.fireAt
            let time = scheduled ?? context.date
            VStack(spacing: 24) {
                ZStack {
                    DialMarks(minute: Calendar.current.component(.minute, from: time))
                        .accessibilityHidden(true)
                    VStack(spacing: 12) {
                        Text(scheduled == nil ? "Bây giờ" : "Báo thức tiếp theo")
                            .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                        Text(time.clockDigits)
                            .font(.system(size: 86, weight: .medium, design: .rounded))
                            .monospacedDigit().tracking(-3).minimumScaleFactor(0.4).lineLimit(1)
                            .accessibilityLabel(time.formatted(date: .omitted, time: .shortened))
                        Text(time, format: .dateTime.weekday(.wide).day().month(.wide))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 42)
                }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 370)
                if let scheduled {
                    if scheduled > context.date {
                        HStack(spacing: 5) {
                            Text("Còn")
                            Text(scheduled, style: .relative)
                            Image(systemName: "pencil")
                        }
                    } else { Text("Mở thử thách") }
                } else {
                    Text("Chưa đặt báo thức").foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .contentShape(.rect)
            .accessibilityElement(children: .combine)
        }
    }
}

private struct DialMarks: View {
    let minute: Int

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            context.translateBy(x: size.width / 2, y: size.height / 2)
            for index in 0..<60 {
                let major = index.isMultiple(of: 5)
                let length: CGFloat = major ? 15 : 7
                let width: CGFloat = major ? 2.5 : 1.5
                let mark = CGRect(x: -width / 2, y: 9 - radius, width: width, height: length)
                context.fill(Path(roundedRect: mark, cornerRadius: width / 2),
                             with: .color(.white.opacity(major ? 0.86 : 0.34)))
                if index == minute {
                    context.fill(Path(ellipseIn: CGRect(x: -4, y: 27 - radius, width: 8, height: 8)),
                                 with: .color(.white))
                }
                context.rotate(by: .degrees(6))
            }
        }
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
    @State private var writing = false
    @State private var tone: AlarmTone
    @FocusState private var editingDuration: Bool

    init(store: WakeStore, initial: WakeSession) {
        self.store = store
        self.initial = initial
        _time = State(initialValue: initial.scheduledAt)
        _tone = State(initialValue: initial.tone)
        _count = State(initialValue: initial.count)
        _seconds = State(initialValue: String(initial.seconds))
        _customized = State(initialValue: initial.seconds != initial.count * 30)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Giờ reo", selection: $time, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity)
                    Button("Viết giờ", systemImage: "pencil.and.scribble") { writing = true }
                        .accessibilityIdentifier("writeTime")
                        .sheet(isPresented: $writing) { WriteTime(time: $time) }
                    NavigationLink {
                        AlarmTonePicker(selection: $tone)
                    } label: {
                        LabeledContent("Nhạc chuông", value: tone.title)
                    }
                    .accessibilityIdentifier("alarmTone")
                } footer: {
                    let next = nextTime(time)
                    Text("Báo một lần lúc \(next.clockDigits) · \(next.formatted(.dateTime.weekday(.wide).day().month()))")
                }
                Section {
                    Picker("Số câu", selection: $count) {
                        ForEach(WakeSession.sizes, id: \.self) { n in Text("\(n) câu").tag(n) }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: count) { if !customized { seconds = String(count * 30) } }
                    HStack {
                        Text("Thời gian")
                        TextField("Giây", text: Binding(get: { seconds }, set: {
                            seconds = String($0.filter(\.isNumber).prefix(5))
                            customized = true
                        }))
                        .keyboardType(.numberPad).multilineTextAlignment(.trailing)
                        .frame(minWidth: 64)
                        .focused($editingDuration)
                        .accessibilityLabel("Thời gian làm bài, giây")
                        .accessibilityIdentifier("duration")
                        Text("giây").foregroundStyle(.secondary)
                        if customized {
                            Button {
                                seconds = String(count * 30)
                                customized = false
                            } label: {
                                Image(systemName: "arrow.counterclockwise")
                                    .frame(minWidth: 44, minHeight: 44)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Dùng gợi ý · \(count * 30) giây")
                        }
                    }
                } header: {
                    Text("Thử thách")
                } footer: {
                    if (Int(seconds) ?? 0) <= 0 {
                        Text("Nhập thời gian lớn hơn 0 giây.")
                    } else {
                        Text("Nếu bạn dừng chuông mà chưa mở bài, ứng dụng sẽ nhắc lại sau 30 giây, tối đa 10 lần.")
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Đặt báo thức").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Xong") { editingDuration = false }
                }
                ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        guard let x = Int(seconds), x > 0 else { return }
                        let new = WakeSession(id: initial.id, at: nextTime(time), count: count, seconds: x, tone: tone)
                        Task { if await store.save(new) { dismiss() } }
                    }
                    .disabled(store.saving || (Int(seconds) ?? 0) <= 0)
                    .accessibilityIdentifier("saveAlarm")
                }
            }
        }.wakeErrors(store)
    }
}
