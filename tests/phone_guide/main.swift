import Foundation

let settings = ["设置", "蓝牙", "无线局域网", "显示与亮度", "电池"]
let display = ["显示与亮度", "亮度", "原彩显示", "文字大小"]
for goal in GuideGoal.allCases {
    precondition(goal.recognize(settings) == .step(1))
    precondition(goal.recognize([]) == .unknown)
    precondition(goal.recognize(["电池", "显示与亮度"]) == .unknown)
    precondition(goal.recognize(settings + ["输入验证码"]) == .privatePage)
    precondition(goal.recognize(["手机指导", "长按灵动岛查看下一步"]) == .step(0))
    precondition(goal.recognize(["设置", "通用"]) == .scroll)
}
precondition(GuideGoal.text.recognize(display) == .step(2))
precondition(GuideGoal.text.recognize(["文字大小", "支持动态字体的 App"]) == .step(3))
precondition(GuideGoal.brightness.recognize(display) == .step(2))
precondition(GuideGoal.wifi.recognize(["无线局域网", "我的网络"]) == .step(2))
precondition(GuideGoal.wifi.recognize(["无线局域网", "我的网络", "输入密码"]) == .privatePage)
precondition(GuideGoal.battery.recognize(["电池", "电源模式"]) == .step(2))
precondition(GuideGoal.battery.recognize(["电源模式", "低电量模式"]) == .step(3))
