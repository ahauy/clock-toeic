#if os(iOS)
import ActivityKit
import AVFoundation
import Foundation
import Testing
@testable import ClockTOEIC

@MainActor
private final class RecordingClock: WakeScheduler {
    var allowed = true
    var fail = false
    var records: [UUID: WakeSession.Registration] = [:]
    var tones: [AlarmTone] = []
    var beforeInstall: (() async -> Void)?

    func authorize() async throws -> Bool { allowed }
    func install(_ alarm: WakeSession.Registration, sessionID: UUID, tone: AlarmTone) async throws {
        if fail { throw CocoaError(.fileWriteUnknown) }
        tones.append(tone)
        let handler = beforeInstall
        beforeInstall = nil
        await handler?()
        records[alarm.id] = alarm
    }
    func retire(_ id: UUID) throws { records[id] = nil }
}

@MainActor
struct CoordinatorTests {
    @Test func bundledSounds() throws {
        #expect(AlarmTone.system.alertSound == .default)
        for tone in AlarmTone.allCases where tone != .system {
            let url = try #require(tone.audioURL)
            #expect(tone.alertSound == .named(url.lastPathComponent))
            let player = try AVAudioPlayer(contentsOf: url)
            #expect(player.duration > 0 && player.duration < 30)
        }
    }

    @Test func selectedToneFollowsRetryAndDeadline() async throws {
        let clock = RecordingClock()
        let store = WakeStore(scheduler: clock, inMemory: true)
        let time = Date().addingTimeInterval(60)
        let plan = WakeSession(at: time, count: 5, seconds: 60, tone: .bells)
        let saved = await store.save(plan)
        try #require(saved)
        let main = try #require(plan.registration)
        await store.stopped(main.id.uuidString, at: time)
        #expect(clock.records.values.first?.kind == .retry)
        await store.begin(plan.id, now: time.addingTimeInterval(5))
        #expect(clock.records.values.first?.kind == .deadline)
        let deadline = try #require(clock.records.values.first)
        await store.stopped(deadline.id.uuidString, at: deadline.fireAt)
        await store.extend(plan.id)
        #expect(clock.tones == [.bells, .bells, .bells, .bells])
        store.finish(plan.id, disable: true)
        let disabled = try #require(store.lookup(plan.id))
        let rearmed = disabled.rearmed(at: time.addingTimeInterval(120))
        #expect(rearmed.tone == .bells)
        #expect(rearmed.id == plan.id && rearmed.registration?.id != main.id)
    }

    @Test func bundledPermissionAndQuestions() throws {
        let purpose = Bundle.main.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") as? String
        #expect(purpose?.isEmpty == false)
        let packs = LibraryStore().packs
        for count in WakeSession.sizes {
            #expect(try BankEngine.draw(from: packs, count: count).count == count)
        }
    }

    @Test func openDuringDelayedRetry() async throws {
        let clock = RecordingClock()
        let store = WakeStore(scheduler: clock, inMemory: true)
        let time = Date().addingTimeInterval(60)
        let plan = WakeSession(at: time, count: 5, seconds: 60)
        let saved = await store.save(plan)
        #expect(saved)
        let main = try #require(plan.registration)
        let openTime = time.addingTimeInterval(65)
        clock.beforeInstall = { await store.begin(plan.id, now: openTime) }
        await store.stopped(main.id.uuidString, at: time.addingTimeInterval(40))
        #expect(clock.records.count == 1)
        #expect(clock.records.values.first?.fireAt == openTime.addingTimeInterval(60))
        #expect(clock.records.values.first?.kind == .deadline)
        for turn in 0..<5 {
            let answer = try #require(store.lookup(plan.id)?.current?.question.answer)
            store.answer(answer, id: plan.id, turn: turn)
        }
        #expect(store.lookup(plan.id)?.phase == .completed)
        #expect(clock.records.isEmpty)
    }

    @Test func deniedFailedAndRetried() async throws {
        let clock = RecordingClock()
        let store = WakeStore(scheduler: clock, inMemory: true)
        let item = WakeSession(at: .now.addingTimeInterval(60), count: 15, seconds: 450)
        clock.allowed = false
        let denied = await store.save(item)
        #expect(!denied && store.sessions.isEmpty)
        clock.allowed = true
        clock.fail = true
        let failed = await store.save(item)
        #expect(!failed && store.repairNeeded(item))
        clock.fail = false
        await store.repair(item)
        #expect(!store.repairNeeded(item) && clock.records.count == 1)
        store.delete(item.id)
        #expect(clock.records.isEmpty && store.sessions.isEmpty)
    }

    @Test func previewDoesNotSchedule() {
        let clock = RecordingClock()
        let store = WakeStore(scheduler: clock, inMemory: true)
        store.preview()
        #expect(store.demo?.deck.count == 5)
        #expect(clock.records.isEmpty)
        #expect(store.sessions.isEmpty)
    }
}
#endif
