import ActivityKit
import CoreImage
import PhotosUI
import ReplayKit
import SwiftUI

struct PhoneGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var goal = GuideGoal.text
    @State private var session: GuideSession?
    @State private var message: String?
    @State private var screenshot: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            List {
                if let session {
                    Section {
                        Label(session.step.instruction(for: session.attributes.goal), systemImage: "hand.tap.fill")
                            .font(.title3.bold()).accessibilityAddTraits(.isHeader)
                        if session.step == .waiting {
                            HStack {
                                BroadcastPicker().frame(width: 60, height: 60)
                                Text("点左边的圆形按钮，再点「开始直播」。倒计时后打开系统设置。")
                            }
                        } else {
                            Text("长按灵动岛查看下一步。提示没变化时点「刷新提示」。")
                        }
                        Button(session.step == .waiting ? "取消准备" : "结束指导", role: .destructive) { end() }
                    } header: {
                        Text(session.attributes.goal.rawValue)
                    } footer: {
                        Text("要立即停止共享，点屏幕顶部的红色录屏标志，选择「停止」。关闭此页面不会停止广播。")
                    }
                } else {
                    Section("你想做什么？") {
                        Picker("选择目标", selection: $goal) {
                            ForEach(GuideGoal.allCases, id: \.self) { item in Text(item.rawValue).tag(item) }
                        }
                        .pickerStyle(.inline).labelsHidden()
                    }
                    Section {
                        Label("仅在这台 iPhone 上识别", systemImage: "lock.shield")
                            .font(.headline)
                        Text("系统广播会共享整个屏幕，包括通知。仅识别简体中文设置页面，不保存或上传画面，不使用声音。请勿打开支付、密码或私人聊天页面。")
                        Button { start() } label: {
                            Label("准备屏幕指导", systemImage: "rectangle.on.rectangle")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                    } footer: {
                        Text("下一步还需你在系统中确认。指导限时 10 分钟，不会替你点击或修改设置。")
                    }
                    Section {
                        PhotosPicker(selection: $screenshot, matching: .images) {
                            Label("选一张设置截图，看看下一步", systemImage: "photo")
                                .frame(minHeight: 44)
                        }
                    } footer: {
                        Text("无需直播。只分析你选择的图片，请避开个人信息。")
                    }
                }
                if let message { Text(message).foregroundStyle(.secondary) }
                Section("自己跟着做 · 不需要共享") {
                    ForEach(Array(goal.steps.enumerated()), id: \.offset) { index, text in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text("\(index + 1)").font(.headline.monospacedDigit()).foregroundStyle(.tint)
                            Text(text).font(.body)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .navigationTitle("手机指导")
            .onChange(of: goal) { message = nil; screenshot = nil }
            .task(id: screenshot) {
                guard let screenshot else { return }
                let selectedGoal = goal
                message = "正在本机识别…"
                guard let data = try? await screenshot.loadTransferable(type: Data.self) else {
                    if !Task.isCancelled { message = "图片读取失败，请重新选择。"; self.screenshot = nil }
                    return
                }
                let step = await Task.detached(priority: .userInitiated) { () -> GuideStep in
                    guard let image = CIImage(data: data, options: [.applyOrientationProperty: true]) else { return .unavailable }
                    return GuideReader.read(image, for: selectedGoal)
                }.value
                guard !Task.isCancelled, session == nil, selectedGoal == goal else { return }
                message = step == .privatePage ? "截图可能含有敏感信息，请换一张。" : step.instruction(for: selectedGoal)
                self.screenshot = nil
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
            .task(id: phase) {
                guard phase == .active else { return }
                while !Task.isCancelled {
                    sync()
                    do { try await Task.sleep(for: .seconds(2)) } catch { return }
                }
            }
        }
    }

    private func start() {
        screenshot = nil
        guard GuideSession.container != nil else {
            message = "当前安装包没有共享权限，请使用下方步骤。需要为主程序和屏幕广播扩展签署相同的 App Group。"
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            message = "请在 iPhone 设置中为 LumenAI 打开「实时活动」，或直接按下方步骤操作。"
            return
        }
        let attributes = GuideActivity(goal: goal, expires: Date().addingTimeInterval(600), sessionID: UUID())
        let pending = GuideSession(attributes: attributes, step: .waiting)
        do {
            try pending.write()
            _ = try Activity.request(attributes: attributes, content: GuideActivity.content(.waiting, until: attributes.expires))
            message = nil
            session = pending
        } catch {
            GuideSession.clear()
            message = "无法启动手机指导：\(error.localizedDescription)"
        }
    }

    private func sync() {
        let current = GuideSession.read()
        if let current, current.attributes.expires > Date(),
           current.step != .waiting || Date().timeIntervalSince(current.updated) < 120 {
            goal = current.attributes.goal
            session = current
        } else if session != nil || current != nil || !Activity<GuideActivity>.activities.isEmpty {
            end()
        }
    }

    private func end() {
        let active = Activity<GuideActivity>.activities
        GuideSession.clear()
        session = nil
        message = "指导已结束。如果屏幕顶部仍有红色录屏标志，请点它停止共享。"
        Task { for activity in active { await activity.end(nil, dismissalPolicy: .immediate) } }
    }
}

private struct BroadcastPicker: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let picker = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 60, height: 60))
        picker.preferredExtension = (Bundle.main.bundleIdentifier ?? "com.lumenai.app") + ".guide"
        picker.showsMicrophoneButton = false
        picker.accessibilityLabel = "开启手机指导屏幕广播"
        return picker
    }

    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}
