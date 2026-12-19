import Darwin
import Foundation

enum RootfsInstaller {
    static func install(at root: URL, unpack: (String) throws -> Void) throws {
        let files = FileManager.default
        let parent = root.deletingLastPathComponent()
        try files.createDirectory(at: parent, withIntermediateDirectories: true)
        let staging = parent.appendingPathComponent(".import-\(UUID().uuidString)", isDirectory: true)
        defer { try? files.removeItem(at: staging) }
        try unpack(staging.path)
        var isDirectory: ObjCBool = false
        guard files.fileExists(atPath: staging.appendingPathComponent("data").path, isDirectory: &isDirectory),
              isDirectory.boolValue, files.fileExists(atPath: staging.appendingPathComponent("meta.db").path) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        if rename(staging.path, root.path) != 0 {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }
}
