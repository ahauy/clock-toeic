import Foundation
import SwiftData

@Model
final class SessionRecord {
    @Attribute(.unique) var id: UUID
    var payload: Data
    init(id: UUID, payload: Data) {
        self.id = id
        self.payload = payload
    }
}

@MainActor
final class SessionStorage {
    private let container: ModelContainer

    init(inMemory: Bool = false) throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        container = try ModelContainer(for: SessionRecord.self, configurations: config)
    }

    func load() throws -> [WakeSession] {
        try container.mainContext.fetch(FetchDescriptor<SessionRecord>()).map {
            try JSONDecoder().decode(WakeSession.self, from: $0.payload)
        }.sorted { $0.scheduledAt < $1.scheduledAt }
    }

    func save(_ session: WakeSession?, id: UUID) throws {
        let context = container.mainContext
        do {
            let descriptor = FetchDescriptor<SessionRecord>(predicate: #Predicate { $0.id == id })
            let record = try context.fetch(descriptor).first
            if let session {
                let data = try JSONEncoder().encode(session)
                if let record { record.payload = data }
                else { context.insert(SessionRecord(id: id, payload: data)) }
            } else if let record { context.delete(record) }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
