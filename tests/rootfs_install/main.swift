import Foundation

let files = FileManager.default
let base = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
defer { try? files.removeItem(at: base) }

func unpack(_ path: String) throws {
    let directory = URL(fileURLWithPath: path, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    try FileManager.default.createDirectory(at: directory.appendingPathComponent("data"), withIntermediateDirectories: false)
    try Data("test".utf8).write(to: directory.appendingPathComponent("meta.db"))
}

let root = base.appendingPathComponent("default", isDirectory: true)
do {
    try RootfsInstaller.install(at: root) { path in
        try unpack(path)
        throw CocoaError(.fileReadCorruptFile)
    }
    fatalError("Accepted a failed import")
} catch let error as CocoaError where error.code == .fileReadCorruptFile {}
let remaining = try files.contentsOfDirectory(atPath: base.path)
precondition(remaining.isEmpty)
try RootfsInstaller.install(at: root, unpack: unpack)
let marker = root.appendingPathComponent("data/keep")
try Data("keep".utf8).write(to: marker)
do {
    try RootfsInstaller.install(at: root, unpack: unpack)
    fatalError("Overwrote an installed filesystem")
} catch let error as POSIXError where error.code == .ENOTEMPTY || error.code == .EEXIST {}
let original = try Data(contentsOf: marker)
precondition(original == Data("keep".utf8))

let legacy = base.appendingPathComponent("legacy", isDirectory: true)
try files.createDirectory(at: legacy, withIntermediateDirectories: false)
try RootfsInstaller.install(at: legacy, unpack: unpack)
precondition(files.fileExists(atPath: legacy.appendingPathComponent("meta.db").path))
