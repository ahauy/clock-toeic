import SwiftUI
import AlarmKit
import OSLog

@Observable @MainActor
final class WakeStore {
    static let shared = WakeStore()
    private let log = Logger(subsystem: "vn.clocktoeic.personal.wake", category: "wake")
    private let storage: SessionStorage?
    private let scheduler: any WakeScheduler
    private(set) var sessions: [WakeSession] = []
    private var scheduling: Set<UUID> = []
    private var needsRepair: Set<UUID> = []
    var library = LibraryStore()
    var message: String?
    var presented: UUID?
    var demo: WakeSession?
    var saving = false

    init(scheduler: any WakeScheduler = AlarmBridge(), inMemory: Bool = false) {
        self.scheduler = scheduler
        do {
            let box = try SessionStorage(inMemory: inMemory)
            let saved = try box.load()
            storage = box
            sessions = saved
        } catch {
            storage = nil
            message = "Không mở được dữ liệu. " + error.localizedDescription
        }
    }

    var protectedIDs: Set<String> {
        Set((sessions + [demo].compactMap { $0 }).filter(\.inChallenge).flatMap { $0.deck.map(\.packID) })
    }

    func lookup(_ id: UUID) -> WakeSession? {
        if demo?.id == id { return demo }
        return sessions.first { $0.id == id }
    }

    private func matching(_ id: UUID) -> WakeSession? {
        sessions.first { $0.registration?.id == id }
    }

    func repairNeeded(_ item: WakeSession) -> Bool { needsRepair.contains(item.id) }

    private func retire(_ id: UUID) {
        do { try scheduler.retire(id) }
        catch { message = "Chưa dọn được chuông cũ. " + error.localizedDescription }
    }

    // Persist the intended registration before talking to the system. An intent
    // can arrive while schedule() is suspended, so match the resulting ID again.
    @discardableResult
    private func commit(_ item: WakeSession) -> Bool {
        if item.id == demo?.id { demo = item; return true }
        guard let storage else { message = "Kho lưu trữ chưa sẵn sàng."; return false }
        let prior = lookup(item.id)?.registration
        do { try storage.save(item, id: item.id) }
        catch { message = "Không lưu được tiến độ. " + error.localizedDescription; return false }
        sessions.removeAll { $0.id == item.id }
        sessions.append(item)
        sessions.sort { $0.scheduledAt < $1.scheduledAt }
        if prior != item.registration {
            needsRepair.remove(item.id)
            if let prior { retire(prior.id) }
        }
        log.info("Phiên \(item.id.uuidString.prefix(8), privacy: .public) • \(item.phase.rawValue, privacy: .public) • nhắc \(item.retries)")
        return true
    }

    private func register(_ item: WakeSession) async {
        guard item.id != demo?.id, let alarm = item.registration,
              matching(alarm.id) != nil, scheduling.insert(alarm.id).inserted else { return }
        defer { scheduling.remove(alarm.id) }
        do {
            try await scheduler.install(alarm, sessionID: item.id, tone: item.tone)
            if matching(alarm.id) == nil { retire(alarm.id); return }
            needsRepair.remove(item.id)
            log.info("Đã đặt \(alarm.kind.rawValue, privacy: .public) • \(alarm.fireAt, privacy: .public)")
        } catch {
            guard matching(alarm.id) != nil else { return }
            needsRepair.insert(item.id)
            message = "Chưa đặt được chuông. " + error.localizedDescription
        }
    }

    func save(_ item: WakeSession) async -> Bool {
        guard !saving else { return false }
        guard BankEngine.canDraw(from: library.packs, count: item.count) else {
            message = "Kho chưa ghép được đủ \(item.count) câu. Hãy thêm bộ câu hỏi hoặc đổi số câu."
            return false
        }
        saving = true
        defer { saving = false }
        do {
            guard try await scheduler.authorize() else {
                message = "Hãy cho phép báo thức trong Cài đặt rồi thử lại."
                return false
            }
        } catch { message = error.localizedDescription; return false }
        guard item.scheduledAt > Date(), lookup(item.id)?.inChallenge != true else { return false }
        guard commit(item) else { return false }
        await register(item)
        return !repairNeeded(item)
    }

    func stopped(_ key: String, at time: Date) async {
        guard let id = UUID(uuidString: key), var item = matching(id) else { return }
        item.stop(alarmID: id, now: time)
        if commit(item) { await register(item) }
    }

    func open(_ key: String, alarm: String) async {
        guard let id = UUID(uuidString: key), var item = lookup(id), item.enabled else { return }
        if item.inChallenge {
            item.refresh(now: .now)
            if item.phase == .overtime, item.registration?.id.uuidString == alarm {
                item.extend(now: .now)
                if commit(item) { await register(item) }
            }
            presented = id
        } else { await begin(id) }
    }

    func begin(_ id: UUID, now: Date = .now) async {
        guard var item = lookup(id), item.pendingStart, item.scheduledAt <= now else { return }
        if let busy = sessions.first(where: \.inChallenge) { presented = busy.id; return }
        do {
            let questions = try BankEngine.draw(from: library.packs, count: item.count)
            item.start(questions, now: now)
            guard commit(item) else { return }
            demo = nil
            presented = id
            await register(item)
        } catch {
            item.finish(.cancelled)
            if commit(item) {
                message = "Đã hủy phiên và dừng nhắc vì không tạo được bài. " + error.localizedDescription
            }
        }
    }

    func preview() {
        guard demo == nil else { return }
        do {
            var item = WakeSession(at: .now, count: 5, seconds: 150)
            item.start(try BankEngine.draw(from: library.packs, count: 5), now: .now)
            demo = item
            presented = item.id
        } catch { message = error.localizedDescription }
    }

    func answer(_ choice: Int, id: UUID, turn: Int) {
        guard var item = lookup(id) else { return }
        item.answer(choice, turn: turn, now: .now)
        commit(item)
    }

    func expire(_ id: UUID) {
        guard var item = lookup(id), item.phase == .solving else { return }
        item.refresh(now: .now)
        if item.phase == .overtime { commit(item) }
    }

    func extend(_ id: UUID) async {
        guard var item = lookup(id), item.phase == .overtime else { return }
        item.extend(now: .now)
        if commit(item) { await register(item) }
    }

    func finish(_ id: UUID, disable: Bool = false) {
        guard var item = lookup(id) else { return }
        if item.enabled {
            item.finish(disable ? .disabled : .cancelled)
            guard commit(item) else { return }
        }
        if presented == id { presented = nil }
        if demo?.id == id { demo = nil }
    }

    func delete(_ id: UUID) {
        guard let storage, let item = lookup(id) else { return }
        do {
            try storage.save(nil, id: id)
            sessions.removeAll { $0.id == id }
            if let alarm = item.registration { retire(alarm.id) }
            needsRepair.remove(id)
        } catch { message = error.localizedDescription }
    }

    func reconcile(_ alarms: [Alarm]) {
        let activeIDs = Set(alarms.map(\.id))
        for item in sessions {
            guard let alarm = item.registration, !scheduling.contains(alarm.id) else { continue }
            if activeIDs.contains(alarm.id) { needsRepair.remove(item.id) }
            else if alarm.fireAt > Date() { needsRepair.insert(item.id) }
        }
    }

    func activate() async {
        guard storage != nil else { return }
        if let alarms = try? AlarmBridge.manager.alarms {
            reconcile(alarms)
            for alarm in alarms where matching(alarm.id) == nil && !scheduling.contains(alarm.id) {
                retire(alarm.id)
            }
        }
        if let active = sessions.first(where: \.inChallenge) {
            demo = nil
            expire(active.id)
            presented = active.id
        } else if let due = sessions.first(where: { $0.pendingStart && $0.scheduledAt <= Date() }) {
            await begin(due.id)
        }
    }

    func repair(_ item: WakeSession) async {
        if let date = item.registration?.fireAt, date > Date() { await register(item) }
        else { await activate() }
    }
}
