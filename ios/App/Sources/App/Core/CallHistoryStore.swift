import Foundation

struct CallRecord: Identifiable, Codable, Equatable {
    enum Direction: String, Codable {
        case incoming
        case outgoing
    }

    enum Outcome: String, Codable {
        case completed
        case missed
        case failed
    }

    let id: UUID
    let number: String
    let direction: Direction
    let outcome: Outcome
    let date: Date

    init(id: UUID = UUID(), number: String, direction: Direction, outcome: Outcome, date: Date = Date()) {
        self.id = id
        self.number = number
        self.direction = direction
        self.outcome = outcome
        self.date = date
    }
}

final class CallHistoryStore {
    static let shared = CallHistoryStore()

    private let storageURL: URL

    private init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        storageURL = dir.appendingPathComponent("call_history.json")
    }

    func load() -> [CallRecord] {
        guard let data = try? Data(contentsOf: storageURL) else { return [] }
        let records = try? JSONDecoder().decode([CallRecord].self, from: data)
        return (records ?? []).sorted { $0.date > $1.date }
    }

    @discardableResult
    func record(number: String, direction: CallRecord.Direction, outcome: CallRecord.Outcome) -> [CallRecord] {
        var records = load()
        records.insert(CallRecord(number: number, direction: direction, outcome: outcome), at: 0)
        if let data = try? JSONEncoder().encode(records) {
            try? data.write(to: storageURL, options: .atomic)
        }
        return records
    }
}
