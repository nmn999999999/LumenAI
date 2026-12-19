import ActivityKit
import SwiftUI
import WidgetKit

struct GuideWidget: Widget {
    private let destination = URL(string: "lumenai://guide")

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: GuideActivity.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                Label("手机指导 · \(context.attributes.goal.rawValue)", systemImage: "hand.tap.fill")
                    .font(.subheadline.weight(.semibold))
                instruction(context)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .widgetURL(destination)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.goal.rawValue, systemImage: "hand.tap.fill")
                        .font(.subheadline.bold()).foregroundStyle(.mint)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.isStale ? "待刷新" : context.state.step.compact)
                        .font(.subheadline.monospacedDigit())
                }
                DynamicIslandExpandedRegion(.bottom) {
                    instruction(context).padding(.top, 4)
                }
            } compactLeading: {
                Image(systemName: "hand.tap.fill").foregroundStyle(.mint)
            } compactTrailing: {
                Text(context.isStale ? "刷新" : context.state.step.compact).font(.caption.bold())
            } minimal: {
                Image(systemName: "hand.tap.fill").foregroundStyle(.mint)
            }
            .widgetURL(destination)
            .keylineTint(.mint)
        }
    }

    private func instruction(_ context: ActivityViewContext<GuideActivity>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(context.isStale ? "提示可能已过期，请刷新" : context.state.step.instruction(for: context.attributes.goal))
                .font(.headline).lineLimit(3).fixedSize(horizontal: false, vertical: true)
            if context.state.step != .ended {
                HStack {
                    Button(intent: RefreshGuideIntent()) { Label("刷新提示", systemImage: "arrow.clockwise") }
                    Spacer()
                    Button(intent: EndGuideIntent(sessionID: context.attributes.sessionID.uuidString)) {
                        Text("结束指导")
                    }
                    .tint(.red)
                }
                .buttonStyle(.bordered)
                .font(.subheadline)
            }
        }
    }
}
