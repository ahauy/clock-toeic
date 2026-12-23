import Foundation

enum AlarmTone: String, CaseIterable, Sendable {
    case system
    case dawn = "Dawn"
    case bells = "Bells"
    case pulse = "Pulse"
}

struct WakeSession: Identifiable, Codable, Sendable {
    enum Phase: String, Codable, Sendable {
        case armed, waiting, solving, overtime, completed, cancelled, missed, disabled
    }
    struct Registration: Codable, Equatable, Sendable {
        let id: UUID
        let fireAt: Date
        let kind: Kind
        enum Kind: String, Codable, Sendable { case main, retry, deadline }

        init(_ kind: Kind, at date: Date) {
            self.id = UUID()
            self.kind = kind
            self.fireAt = date
        }
    }

    let id: UUID
    let scheduledAt: Date
    let count: Int
    let seconds: Int
    // Older payloads have no tone. Unknown filenames must not block session recovery.
    private let toneID: String?
    var tone: AlarmTone { toneID.flatMap(AlarmTone.init(rawValue:)) ?? .system }
    private(set) var phase: Phase
    private(set) var registration: Registration?
    private(set) var retries = 0
    private(set) var deck: [DrawnQuestion] = []
    private(set) var pending: [Int] = []
    private(set) var turn = 0
    private(set) var deadline: Date?
    private(set) var openedAt: Date?
    private(set) var stoppedAt: Date?

    var inChallenge: Bool { phase == .solving || phase == .overtime }
    var pendingStart: Bool { phase == .waiting || phase == .armed }
    var current: DrawnQuestion? { pending.first.map { deck[$0] } }
    var score: Int { deck.count - pending.count }
    var enabled: Bool { pendingStart || inChallenge }
    static let sizes = [5, 10, 15]

    init(id: UUID = UUID(), at date: Date, count: Int, seconds: Int, tone: AlarmTone = .dawn) {
        self.id = id
        self.scheduledAt = date
        self.count = count
        self.seconds = seconds
        self.toneID = tone.rawValue
        self.phase = .armed
        self.registration = Registration(.main, at: date)
    }

    func rearmed(at date: Date) -> WakeSession {
        WakeSession(id: id, at: date, count: count, seconds: seconds, tone: tone)
    }

    mutating func stop(alarmID: UUID, now: Date) {
        guard registration?.id == alarmID else { return }
        registration = nil
        if inChallenge {
            phase = .overtime
            return
        }
        guard pendingStart else { return }
        stoppedAt = now
        guard retries < 10 else { phase = .missed; return }
        phase = .waiting
        retries += 1
        registration = Registration(.retry, at: now.addingTimeInterval(30))
    }

    mutating func start(_ questions: [DrawnQuestion], now: Date) {
        guard pendingStart, scheduledAt <= now, questions.count == count else { return }
        deck = questions
        pending = Array(questions.indices)
        openedAt = now
        grantTime(now)
    }

    private mutating func grantTime(_ now: Date) {
        let end = now.addingTimeInterval(TimeInterval(seconds))
        deadline = end
        registration = Registration(.deadline, at: end)
        phase = .solving
    }

    mutating func refresh(now: Date) {
        if phase == .solving, let deadline, now >= deadline { phase = .overtime }
    }

    mutating func extend(now: Date) {
        guard phase == .overtime else { return }
        grantTime(now)
    }

    // turn changes even if the last question is wrong and immediately repeats.
    mutating func answer(_ choice: Int, turn expected: Int, now: Date) {
        refresh(now: now)
        guard phase == .solving, turn == expected, let current,
              current.question.choices.indices.contains(choice) else { return }
        let index = pending.removeFirst()
        turn += 1
        if choice != current.question.answer { pending.append(index) }
        if pending.isEmpty { finish(.completed) }
    }

    mutating func finish(_ result: Phase) {
        phase = result
        registration = nil
        deadline = nil
    }
}
