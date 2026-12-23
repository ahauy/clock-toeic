import Foundation
import Testing
@testable import ClockTOEIC

struct WakeTests {
    @Test func toneSurvivesStorageAndOlderPayloads() throws {
        let plan = WakeSession(at: origin, count: 5, seconds: 60, tone: .pulse)
        let data = try JSONEncoder().encode(plan)
        let decoded = try JSONDecoder().decode(WakeSession.self, from: data)
        #expect(decoded.tone == .pulse)
        var payload = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for id in [nil, "removedTone"] as [String?] {
            payload["toneID"] = id
            let legacy = try JSONSerialization.data(withJSONObject: payload)
            let restored = try JSONDecoder().decode(WakeSession.self, from: legacy)
            #expect(restored.tone == .system)
            #expect(restored.registration == plan.registration)
        }
    }

    let origin = Date(timeIntervalSince1970: 1_800_000_000)
    var session: WakeSession { WakeSession(at: origin, count: 5, seconds: 60) }
    var deck: [DrawnQuestion] {
        (0..<5).map { i in
            let q = BankQuestion(id: "q\(i)", prompt: "Test", choices: ["A","B","C","D"], answer: 0)
            let g = QuestionGroup(id: "g\(i)", part: 5, questions: [q])
            return DrawnQuestion(packID: "demo", version: 1, group: g, question: q)
        }
    }

    @Test func stopRelativeAndLimited() throws {
        var s = session
        for i in 1...10 {
            let old = try #require(s.registration)
            let stop = old.fireAt.addingTimeInterval(40)
            s.stop(alarmID: old.id, now: stop)
            s.stop(alarmID: old.id, now: stop)
            #expect(s.retries == i)
            #expect(s.registration?.fireAt == stop.addingTimeInterval(30))
        }
        let final = try #require(s.registration)
        s.stop(alarmID: final.id, now: final.fireAt)
        #expect(s.phase == .missed && s.registration == nil)
    }

    @Test func staleStopAndRestart() throws {
        var s = session
        let id = try #require(s.registration?.id)
        s.start(deck, now: origin)
        s.stop(alarmID: id, now: origin)
        s.answer(1, turn: 0, now: origin)
        s.answer(0, turn: 0, now: origin)
        s.answer(0, turn: 1, now: origin)
        s.answer(1, turn: 2, now: origin)
        let restored = try JSONDecoder().decode(WakeSession.self, from: JSONEncoder().encode(s))
        #expect(restored.pending == [3,4,0,2])
        #expect(restored.score == 1)
        #expect(restored.registration?.kind == .deadline)
        for _ in 0..<4 { s.answer(0, turn: s.turn, now: origin) }
        #expect(s.phase == .completed && s.registration == nil && s.score == 5)
    }

    @Test(arguments: [59.9, 60.0, 61.0])
    func deadlineAndExtension(elapsed: Double) throws {
        var s = session
        s.start(deck, now: origin)
        s.answer(0, turn: 0, now: origin)
        let end = origin.addingTimeInterval(elapsed)
        s.answer(0, turn: 1, now: end)
        if elapsed < 60 { #expect(s.score == 2); return }
        #expect(s.score == 1 && s.phase == .overtime)
        let old = try #require(s.registration?.id)
        s.stop(alarmID: old, now: end)
        #expect(s.retries == 0 && s.registration == nil)
        s.extend(now: end)
        s.extend(now: end.addingTimeInterval(1))
        #expect(s.deadline == end.addingTimeInterval(60) && s.score == 1)
    }

    @MainActor @Test func persistence() throws {
        let storage = try SessionStorage(inMemory: true)
        var s = session
        try storage.save(s, id: s.id)
        s.start(deck, now: origin)
        try storage.save(s, id: s.id)
        let rows = try storage.load()
        #expect(rows.count == 1 && rows.first?.deck == deck)
        try storage.save(nil, id: s.id)
        #expect(try storage.load().isEmpty)
    }

    @MainActor @Test func recoverAcrossWaitingAndOvertimeRestart() throws {
        let storage = try SessionStorage(inMemory: true)
        var initial = session
        let mainAlarm = try #require(initial.registration)
        initial.stop(alarmID: mainAlarm.id, now: origin.addingTimeInterval(15))
        try storage.save(initial, id: initial.id)

        var afterStop = try #require(try storage.load().first)
        #expect(afterStop.phase == .waiting && afterStop.retries == 1)
        let retry1 = try #require(afterStop.registration)
        #expect(retry1.kind == .retry && retry1.fireAt == origin.addingTimeInterval(45))

        // Phát lại sự kiện dừng cũ sau khi khôi phục không được tiêu hao thêm lượt nhắc.
        afterStop.stop(alarmID: mainAlarm.id, now: origin.addingTimeInterval(20))
        #expect(afterStop.retries == 1 && afterStop.registration == retry1)

        let openTime = origin.addingTimeInterval(50)
        afterStop.start(deck, now: openTime)
        let firstDeadline = try #require(afterStop.registration)
        #expect(firstDeadline.kind == .deadline && firstDeadline.fireAt == openTime.addingTimeInterval(60))

        // Sự kiện dừng đến muộn từ chuông nhắc cũ không được ghi đè lịch hết giờ của phiên đang giải.
        afterStop.stop(alarmID: retry1.id, now: openTime.addingTimeInterval(1))
        #expect(afterStop.phase == .solving && afterStop.registration == firstDeadline)

        afterStop.answer(0, turn: 0, now: openTime.addingTimeInterval(10))
        afterStop.answer(2, turn: 1, now: openTime.addingTimeInterval(20))
        afterStop.answer(0, turn: 2, now: openTime.addingTimeInterval(30))
        try storage.save(afterStop, id: afterStop.id)

        // Khôi phục sau khi đã quá hạn trong lúc đóng app: giữ nguyên đề, hàng chờ và từ chối nộp câu sau hạn.
        var reopenedLate = try #require(try storage.load().first)
        #expect(reopenedLate.deck == deck && reopenedLate.pending == [3, 4, 1])
        #expect(reopenedLate.score == 2 && reopenedLate.turn == 3)

        let resumeTime = openTime.addingTimeInterval(75)
        reopenedLate.answer(0, turn: 3, now: resumeTime)
        #expect(reopenedLate.phase == .overtime && reopenedLate.score == 2 && reopenedLate.turn == 3 && reopenedLate.retries == 1)

        reopenedLate.extend(now: resumeTime)
        let secondDeadline = try #require(reopenedLate.registration)
        #expect(secondDeadline.id != firstDeadline.id)
        #expect(secondDeadline.kind == .deadline && secondDeadline.fireAt == resumeTime.addingTimeInterval(60))

        // Sự kiện dừng trễ của chuông hết giờ cũ không được đẩy phiên vừa gia hạn quay lại trạng thái quá hạn.
        reopenedLate.stop(alarmID: firstDeadline.id, now: resumeTime.addingTimeInterval(1))
        #expect(reopenedLate.phase == .solving && reopenedLate.registration == secondDeadline)

        try storage.save(reopenedLate, id: reopenedLate.id)
        var finalRestored = try #require(try storage.load().first)
        for step in 1...3 {
            finalRestored.answer(0, turn: finalRestored.turn, now: resumeTime.addingTimeInterval(Double(step * 5)))
        }
        #expect(finalRestored.phase == .completed && finalRestored.score == 5)
        #expect(finalRestored.pending.isEmpty && finalRestored.registration == nil && finalRestored.deadline == nil)
    }

    @Test func clockCannotReopenFinishedSession() throws {
        var s = session
        let main = try #require(s.registration)
        s.start(deck, now: origin.addingTimeInterval(-1))
        #expect(s.phase == .armed)
        s.start(deck, now: origin)
        let limit = try #require(s.registration)
        s.finish(.cancelled)
        s.start(deck, now: origin)
        s.extend(now: origin)
        s.stop(alarmID: main.id, now: origin)
        s.stop(alarmID: limit.id, now: limit.fireAt)
        #expect(s.phase == .cancelled)
        #expect(s.registration == nil)
    }

    @Test func onlyWrongQuestionRemains() {
        var s = session
        s.start(deck, now: origin)
        for _ in 0..<4 { s.answer(0, turn: s.turn, now: origin) }
        for _ in 0..<3 { s.answer(2, turn: s.turn, now: origin) }
        #expect(s.pending == [4] && s.score == 4 && s.phase == .solving)
        s.answer(0, turn: s.turn, now: origin)
        #expect(s.phase == .completed)
    }

    #if os(macOS)
    @Test func shippedContent() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let demoURL = repo.appendingPathComponent("Samples/SevenParts/questions.json")
        let folder = demoURL.deletingLastPathComponent()
        let pack = try BankEngine.decode(Data(contentsOf: demoURL))
        let draw = try BankEngine.draw(from: [pack], count: 10)
        #expect(Set(draw.map(\.group.part)) == Set(1...7))
        for path in BankEngine.referencedMediaPaths(in: pack) {
            let data = try Data(contentsOf: folder.appendingPathComponent(path))
            #expect(!data.isEmpty)
        }
        let starter = try BankEngine.decode(Data(contentsOf: repo.appendingPathComponent("ClockTOEIC/Resources/starter.json")))
        for count in WakeSession.sizes {
            #expect(try BankEngine.draw(from: [starter], count: count).count == count)
        }
    }
    #endif
}
