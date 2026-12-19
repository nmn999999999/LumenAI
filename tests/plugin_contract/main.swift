import Foundation

precondition(PluginContract.parsePermissions(nil) == .ok([]))
precondition(PluginContract.parsePermissions([] as [String]) == .ok([]))
precondition(PluginContract.parsePermissions("[]") == .ok([]))
precondition(PluginContract.parsePermissions(#"["network","storage","NETWORK"]"#) == .ok(["network", "storage"]))
precondition(PluginContract.parsePermissions("storage, network") == .ok(["storage", "network"]))
for input: Any in ["[", "[1]", ["network", "unknown"], "[\"unknown\"]", [false]] as [Any] {
    guard case .invalid = PluginContract.parsePermissions(input) else {
        fatalError("Unexpectedly accepted \(input)")
    }
}
