import Foundation

@MainActor
final class AgentApprovalCenter: ObservableObject {
    static let shared = AgentApprovalCenter()
    @Published private(set) var requestID: String?
    @Published var pendingInstallCall: ChatMessage.ToolCall?
    private var continuation: CheckedContinuation<ApprovalDecision, Never>?
    private var requiresInstallReview = false

    private init() {}

    func park(_ call: ChatMessage.ToolCall, _ next: CheckedContinuation<ApprovalDecision, Never>) {
        cancelIfWaiting()
        continuation = next
        requestID = call.id
        requiresInstallReview = call.name == "create_plugin"
        pendingInstallCall = requiresInstallReview ? call : nil
    }

    func resolveFromLiveActivity(approve: Bool, id: String) {
        guard !requiresInstallReview else { return }
        resolve(approve ? .once : .deny, id: id)
    }

    func resolve(_ decision: ApprovalDecision, id: String) {
        guard requestID == id, let pending = continuation else { return }
        continuation = nil
        requestID = nil
        pendingInstallCall = nil
        requiresInstallReview = false
        pending.resume(returning: decision)
    }

    func cancelIfWaiting() {
        if let requestID { resolve(.deny, id: requestID) }
    }
}
