import Foundation
import Combine

struct AuditEvent: Identifiable, Codable {
    let id: UUID
    let timestamp: Date
    let kind: String
    let detail: String

    init(kind: String, detail: String) {
        self.id = UUID()
        self.timestamp = Date()
        self.kind = kind
        self.detail = detail
    }
}

@MainActor
final class SecurityAuditLog: ObservableObject {
    static let shared = SecurityAuditLog()

    @Published private(set) var events: [AuditEvent] = []
    private let maxEvents = 200

    private var logFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("XLock", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("audit-log.json")
    }

    private init() {
        load()
    }

    func record(kind: String, detail: String) {
        let event = AuditEvent(kind: kind, detail: detail)
        events.insert(event, at: 0)
        if events.count > maxEvents {
            events = Array(events.prefix(maxEvents))
        }
        save()
    }

    func clear() {
        events.removeAll()
        try? FileManager.default.removeItem(at: logFileURL)
    }

    private func load() {
        guard let data = try? Data(contentsOf: logFileURL),
              let decoded = try? JSONDecoder().decode([AuditEvent].self, from: data) else {
            return
        }
        events = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(events) else { return }
        try? data.write(to: logFileURL, options: .atomic)
    }
}
