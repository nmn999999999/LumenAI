import AppIntents
import ActivityKit

@MainActor
enum ApprovalBridge {
    static var resolver: ((Bool, String) -> Void)?
}

struct ToolDecisionIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "确认工具请求" }
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresLocalDeviceAuthentication }
    @Parameter(title: "请求编号") var requestID: String
    @Parameter(title: "允许这一次") var approve: Bool

    init() {}

    init(requestID: String, approve: Bool) {
        self.requestID = requestID
        self.approve = approve
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        ApprovalBridge.resolver?(approve, requestID)
        return .result()
    }
}
