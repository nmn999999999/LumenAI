import ActivityKit
import Foundation

struct GuideActivity: ActivityAttributes, Sendable {
    struct ContentState: Codable, Hashable, Sendable {
        let step: GuideStep
    }

    let goal: GuideGoal
    let expires: Date
    let sessionID: UUID

    static func content(_ step: GuideStep, until limit: Date) -> ActivityContent<ContentState> {
        ActivityContent(state: ContentState(step: step), staleDate: min(limit, Date().addingTimeInterval(25)), relevanceScore: 100)
    }
}

struct GuideSession: Codable, Sendable {
    let attributes: GuideActivity
    var step: GuideStep
    var updated = Date()

    static var container: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.lumenai.app.guide")
    }

    static func read() -> GuideSession? {
        guard let url = container?.appendingPathComponent("guide.json"), let data = try? Data(contentsOf: url) else { return nil }
        guard let pending = try? JSONDecoder().decode(Self.self, from: data) else { return nil }
        let progress = url.deletingLastPathComponent().appendingPathComponent("guide-progress.json")
        guard let snapshot = try? Data(contentsOf: progress),
              let current = try? JSONDecoder().decode(Self.self, from: snapshot),
              current.attributes.sessionID == pending.attributes.sessionID else { return pending }
        return current
    }

    func write() throws {
        let name = step == .waiting ? "guide.json" : "guide-progress.json"
        guard let url = Self.container?.appendingPathComponent(name) else { throw CocoaError(.fileWriteNoPermission) }
        try JSONEncoder().encode(self).write(to: url, options: [.atomic, .completeFileProtection])
    }

    static func clear() {
        guard let url = container?.appendingPathComponent("guide.json") else { return }
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent().appendingPathComponent("guide-progress.json"))
    }
}
