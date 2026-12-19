import SwiftUI

enum AppSection: Hashable {
    case chat, models, workspace, services, settings
}

struct MainTabView: View {
    @State private var selection: AppSection = .chat
    @State private var showingGuide = false
    @ObservedObject private var preferences = SettingsStorage.shared
    /// 审批中心（全局单例）。观察它以驱动 create_plugin 安装确认卡，
    /// 该卡是 App 级 UI：用户在任意 tab 都能批准 AI 生成的插件。
    @ObservedObject private var approvalCenter = AgentApprovalCenter.shared

    var body: some View {
        TabView(selection: $selection) {
            Tab(t("聊天"), systemImage: "bubble.left.and.bubble.right", value: AppSection.chat) {
                ChatView(selection: $selection)
            }
            Tab(t("模型"), systemImage: "cpu", value: AppSection.models) {
                ModelListView()
            }
            Tab(t("工作区"), systemImage: "folder", value: AppSection.workspace) {
                FilesView()
            }
            Tab(t("服务"), systemImage: "square.grid.2x2", value: AppSection.services) {
                ProvidersView()
            }
            Tab(t("设置"), systemImage: "gearshape", value: AppSection.settings) {
                SettingsView()
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .environment(\.openPhoneGuide, { showingGuide = true })
        .sheet(isPresented: $showingGuide) { PhoneGuideView() }
        .onOpenURL { url in
            guard url.scheme == "lumenai" else { return }
            switch url.host {
            case "guide": showingGuide = true
            case "chat": showingGuide = false; selection = .chat
            case "models": showingGuide = false; selection = .models
            default: break
            }
        }
        // create_plugin 安装卡的根层挂载点（零尺寸，不影响布局）
        .overlay(PluginInstallSheetAnchor(item: $approvalCenter.pendingInstallCall))
        // iOS 26+ 滚动时标签栏最小化（部署目标 26.0，API 直接可用；
        // 旧写法 #if swift(>=27.0) 用 Swift 版本判断系统特性，永远不会命中，属死代码）
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}

extension EnvironmentValues {
    @Entry var openPhoneGuide: @MainActor () -> Void = {}
}
