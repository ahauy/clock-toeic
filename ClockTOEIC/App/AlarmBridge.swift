import AlarmKit
import ActivityKit
import AppIntents
import SwiftUI

struct WakeMetadata: AlarmMetadata {}

struct StopWake: LiveActivityIntent {
    static let title: LocalizedStringResource = "Dừng chuông"
    static let isDiscoverable = false
    @Parameter(title: "Mã chuông") var key: String
    init() {}
    init(_ id: UUID) { key = id.uuidString }

    func perform() async throws -> some IntentResult {
        await WakeStore.shared.stopped(key, at: Date())
        return .result()
    }
}

struct OpenWake: LiveActivityIntent {
    static let title: LocalizedStringResource = "Mở thử thách"
    static let isDiscoverable = false
    static var supportedModes: IntentModes { .foreground }
    @Parameter(title: "Mã phiên") var session: String
    @Parameter(title: "Mã chuông") var key: String
    init() {}
    init(_ session: UUID, _ key: UUID) {
        self.session = session.uuidString
        self.key = key.uuidString
    }

    func perform() async throws -> some IntentResult {
        await WakeStore.shared.open(session, alarm: key)
        return .result()
    }
}

@MainActor
protocol WakeScheduler {
    func authorize() async throws -> Bool
    func install(_ alarm: WakeSession.Registration, sessionID: UUID, tone: AlarmTone) async throws
    func retire(_ id: UUID) throws
}

@MainActor
struct AlarmBridge: WakeScheduler {
    static var manager: AlarmManager { .shared }

    func authorize() async throws -> Bool {
        try await AlarmManager.shared.requestAuthorization() == .authorized
    }

    func install(_ alarm: WakeSession.Registration, sessionID: UUID, tone: AlarmTone) async throws {
        let isEnd = alarm.kind == .deadline
        let button = AlarmButton(text: isEnd ? "Thêm thời gian" : "Làm bài",
                                 textColor: .white, systemImageName: isEnd ? "timer" : "book.fill")
        let alert = AlarmPresentation.Alert(
            title: isEnd ? "Hết giờ • Tiếp tục bài" : "Dậy thôi • Clock TOEIC",
            secondaryButton: button, secondaryButtonBehavior: .custom)
        let attributes = AlarmAttributes(presentation: AlarmPresentation(alert: alert),
                                         metadata: WakeMetadata(), tintColor: Color.teal)
        _ = try await AlarmManager.shared.schedule(id: alarm.id, configuration: .alarm(
            schedule: .fixed(alarm.fireAt), attributes: attributes,
            stopIntent: StopWake(alarm.id), secondaryIntent: OpenWake(sessionID, alarm.id),
            sound: tone.alertSound))
    }

    func retire(_ id: UUID) throws {
        guard let alarm = try Self.manager.alarms.first(where: { $0.id == id }) else { return }
        if alarm.state == .alerting { try Self.manager.stop(id: id) }
        else { try Self.manager.cancel(id: id) }
    }
}

extension AlarmTone {
    var audioURL: URL? {
        guard self != .system else { return nil }
        return Bundle.main.url(forResource: rawValue, withExtension: "wav")
    }

    var alertSound: AlertConfiguration.AlertSound {
        guard let audioURL else { return .default }
        return .named(audioURL.lastPathComponent)
    }
}
