import Foundation

enum GuideGoal: String, Codable, CaseIterable, Sendable {
    case text = "调大字体"
    case brightness = "调亮屏幕"
    case wifi = "连接无线网络"
    case battery = "开启低电量模式"

    var steps: [String] {
        switch self {
        case .text: ["打开 iPhone 上的「设置」", "轻点「显示与亮度」", "轻点「文字大小」", "向右拖动底部滑块，直到看清文字"]
        case .brightness: ["打开 iPhone 上的「设置」", "轻点「显示与亮度」", "把两个太阳之间的滑块向右拖"]
        case .wifi: ["打开 iPhone 上的「设置」", "轻点「无线局域网」", "打开无线局域网，先停止共享，再选择信任的网络"]
        case .battery: ["打开 iPhone 上的「设置」", "轻点「电池」", "轻点「电源模式」", "如果「低电量模式」是关闭的，轻点开关"]
        }
    }

    func recognize(_ lines: [String]) -> GuideStep {
        let labels = Set(lines.map { $0.filter { !$0.isWhitespace } })
        if labels.contains(where: { label in
            ["验证码", "密码", "付款", "支付", "银行卡", "转账", "passcode", "password", "verificationcode"].contains { label.localizedCaseInsensitiveContains($0) }
        }) { return .privatePage }
        if labels.contains(where: { $0.contains("自己跟着做") || $0.contains("长按灵动岛查看") }) { return .step(0) }
        func has(_ options: String...) -> Bool { options.contains(where: labels.contains) }
        let settings = has("设置") && has("蓝牙", "通用", "飞行模式", "蜂窝网络")
        let display = has("显示与亮度") && has("原彩显示", "夜览", "浅色", "深色", "亮度")
        switch self {
        case .text:
            if has("文字大小") && labels.contains(where: { $0.contains("动态字体") || $0.contains("下方的滑块") }) { return .step(3) }
            if display && has("文字大小") { return .step(2) }
            if settings && has("显示与亮度") { return .step(1) }
        case .brightness:
            if display && has("亮度") { return .step(2) }
            if settings && has("显示与亮度") { return .step(1) }
        case .wifi:
            if has("无线局域网", "Wi-Fi") && has("我的网络", "其他…", "其他网络", "询问是否加入网络", "自动加入热点") { return .step(2) }
            if settings && has("无线局域网", "Wi-Fi") { return .step(1) }
        case .battery:
            if has("低电量模式") && has("电源模式", "电池健康", "自适应电量") { return .step(3) }
            if has("电池", "电池健康") && has("电源模式") { return .step(2) }
            if settings && has("电池") { return .step(1) }
        }
        if settings { return .scroll }
        return .unknown
    }
}

enum GuideStep: Codable, Hashable, Sendable {
    case waiting, step(Int), scroll, unknown, privatePage, paused, unavailable, ended

    func instruction(for goal: GuideGoal) -> String {
        switch self {
        case .waiting: "在手机指导页点录屏按钮，选择「开始直播」"
        case .step(let index): goal.steps.indices.contains(index) ? goal.steps[index] : "返回设置主页"
        case .scroll: "在设置列表向上轻扫，找「\(goal == .wifi ? "无线局域网" : goal == .battery ? "电池" : "显示与亮度")」"
        case .unknown: "没认出当前页面。请打开 iPhone 的「设置」主页"
        case .privatePage: "可能有敏感信息。请先停止屏幕共享"
        case .paused: "屏幕共享已暂停"
        case .unavailable: "暂时读不到屏幕，请返回指导查看步骤"
        case .ended: "指导已结束。若仍在录屏，请点红色标志停止共享"
        }
    }

    var compact: String {
        switch self {
        case .step(let index): "第\(index + 1)步"
        case .scroll: "上滑"
        case .privatePage: "隐私"
        case .paused: "暂停"
        case .waiting: "待开启"
        case .ended: "结束"
        case .unknown, .unavailable: "查看"
        }
    }
}
