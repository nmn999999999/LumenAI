import ActivityKit
import WidgetKit
import SwiftUI

private typealias TaskState = LumenAIActivityAttributes.ContentState

private extension LumenAIActivityAttributes {
    var destination: URL { URL(string: isDownload == true ? "lumenai://models" : "lumenai://chat")! }
}

private extension TaskState {
    var accent: Color {
        switch phase {
        case .thinking, .downloading: .cyan
        case .tool, .done: .mint
        case .failed: .red
        case .paused, .awaitingApproval: .orange
        }
    }

    var fraction: Double? {
        if let progress, progress.isFinite { return min(max(progress, 0), 1) }
        guard let totalSteps, totalSteps > 0 else { return nil }
        return min(max(Double(step) / Double(totalSteps), 0), 1)
    }

    var summary: String {
        if phase == .awaitingApproval { return "确认" }
        if let totalSteps, totalSteps > 0 { return "\(step)/\(totalSteps)" }
        if let fraction { return "\(Int(fraction * 100))%" }
        if step > 0 { return "第\(step)轮" }
        return shortPhaseText
    }
}

struct LumenAILiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LumenAIActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(context.state.shortPhaseText, systemImage: context.state.symbolName)
                        .font(.subheadline.bold()).foregroundStyle(context.state.accent)
                    Spacer()
                    if context.state.summary != context.state.shortPhaseText {
                        Text(context.state.summary).font(.subheadline.monospacedDigit())
                    }
                }
                TaskDetail(state: context.state)
            }
            .padding()
            .foregroundStyle(.white)
            .activityBackgroundTint(.black.opacity(0.85))
            .widgetURL(context.attributes.destination)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.state.shortPhaseText, systemImage: context.state.symbolName)
                        .font(.subheadline.bold()).foregroundStyle(context.state.accent)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if context.state.summary != context.state.shortPhaseText {
                        Text(context.state.summary).font(.subheadline.monospacedDigit())
                    } else if context.state.phase == .thinking || context.state.phase == .tool {
                        Text(context.state.startedAt, style: .timer).font(.caption.monospacedDigit()).frame(maxWidth: 68)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    TaskDetail(state: context.state).padding(.top, 6)
                }
            } compactLeading: {
                Image(systemName: context.state.symbolName).foregroundStyle(context.state.accent)
            } compactTrailing: {
                Text(context.state.summary).font(.caption.bold().monospacedDigit()).minimumScaleFactor(0.75)
            } minimal: {
                if let fraction = context.state.fraction {
                    ProgressView(value: fraction).progressViewStyle(.circular).tint(context.state.accent)
                } else {
                    Image(systemName: context.state.symbolName).foregroundStyle(context.state.accent)
                }
            }
            .keylineTint(context.state.accent)
            .widgetURL(context.attributes.destination)
        }
    }
}

private struct TaskDetail: View {
    let state: TaskState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(state.title).font(.headline).lineLimit(2).privacySensitive()
            if state.phase == .awaitingApproval {
                if let id = state.requestID, state.pendingToolName != "create_plugin" {
                    HStack {
                        Button(intent: ToolDecisionIntent(requestID: id, approve: false)) {
                            Text("拒绝").frame(maxWidth: .infinity)
                        }.tint(.gray)
                        Button(intent: ToolDecisionIntent(requestID: id, approve: true)) {
                            Text("仅允许一次").frame(maxWidth: .infinity)
                        }.tint(.blue)
                    }
                    .controlSize(.large).buttonStyle(.borderedProminent)
                } else {
                    Link(destination: URL(string: "lumenai://chat")!) {
                        Label("打开应用查看详情", systemImage: "arrow.up.forward.app")
                    }
                }
            } else {
                if let fraction = state.fraction { ProgressView(value: fraction).tint(state.accent) }
                if let detail = state.detail, !detail.isEmpty {
                    Text(detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(1).privacySensitive()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
