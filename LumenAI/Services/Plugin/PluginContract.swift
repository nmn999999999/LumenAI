import Foundation

enum PluginContract {
    static let permissions = ["network", "storage"]
    static let example = "registerTool({name:'demo_echo',description:'原样返回文本',parameters:{text:{type:'string',description:'输入文本'}},run:function(args){return String(args.text ?? '');}});"

    enum PermissionParse: Equatable {
        case ok([String])
        case invalid(String)
    }

    static func parsePermissions(_ raw: Any?) -> PermissionParse {
        guard let raw, !(raw is NSNull) else { return .ok([]) }
        let values: [String]
        if let array = raw as? [String] {
            values = array
        } else if let string = raw as? String {
            let text = string.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.hasPrefix("[") {
                guard let array = try? JSONDecoder().decode([String].self, from: Data(text.utf8)) else {
                    return .invalid("permissions 应为字符串数组")
                }
                values = array
            } else {
                values = text.split { [",", " ", "，", ";"].contains($0) }.map(String.init)
            }
        } else {
            return .invalid("permissions 应为字符串数组")
        }
        var names: [String] = []
        for value in values {
            let name = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if name.isEmpty || name == "none" { continue }
            guard permissions.contains(name) else { return .invalid(String(name.prefix(40))) }
            if !names.contains(name) { names.append(name) }
        }
        return .ok(names)
    }
}
