import ActivityKit
import AppIntents
import Foundation

struct RefreshGuideIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "查看下一步" }

    func perform() async throws -> some IntentResult {
        let session = GuideSession.read()
        for activity in Activity<GuideActivity>.activities {
            guard let session, session.attributes.sessionID == activity.attributes.sessionID,
                  session.attributes.expires > Date() else {
                await activity.end(nil, dismissalPolicy: .immediate)
                continue
            }
            let step = Date().timeIntervalSince(session.updated) > 25 && session.step != .waiting ? GuideStep.unavailable : session.step
            await activity.update(GuideActivity.content(step, until: session.attributes.expires))
        }
        return .result()
    }
}

struct EndGuideIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "结束手机指导" }
    @Parameter(title: "指导编号") var sessionID: String

    init() {}
    init(sessionID: String) { self.sessionID = sessionID }

    func perform() async throws -> some IntentResult {
        if GuideSession.read()?.attributes.sessionID.uuidString == sessionID { GuideSession.clear() }
        for activity in Activity<GuideActivity>.activities where activity.attributes.sessionID.uuidString == sessionID {
            let dismissal = Date().addingTimeInterval(6)
            await activity.end(GuideActivity.content(.ended, until: dismissal), dismissalPolicy: .after(dismissal))
        }
        return .result()
    }
}
