// swiftc -swift-version 6 LumenAI/Data/ChatMessage.swift LumenAI/Services/ChatStore.swift tests/chat_archive/main.swift -o /tmp/lumen-chat-archive && /tmp/lumen-chat-archive
import Foundation

let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: directory) }

let url = directory.appendingPathComponent("conversations.json")
let archive = ChatArchive(url: url, savedData: nil)
let x = Conversation(messages: [ChatMessage(role: .user, content: "X")])
var y = x
y.messages[0].content = "Y"

func readArchive(_ url: URL) throws -> [Conversation] {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try decoder.decode([Conversation].self, from: Data(contentsOf: url))
}

archive.flush([x])
let savedX = try Data(contentsOf: url)
let reopened = ChatArchive(url: url, savedData: savedX)
reopened.flush([y])
let decodedY = try readArchive(url)
precondition(decodedY.first?.messages.first?.content == "Y")
reopened.flush([x])
let restoredX = try Data(contentsOf: url)
precondition(restoredX == savedX)

reopened.enqueue([x, Conversation()])
reopened.enqueue([x])
reopened.flush([y])
let latest = try readArchive(url)
precondition(latest.map(.id) == [y.id] && latest.first?.messages.first?.content == "Y")

let missingParent = directory.appendingPathComponent("missing")
let retryURL = missingParent.appendingPathComponent("conversations.json")
let retryArchive = ChatArchive(url: retryURL, savedData: nil)
retryArchive.flush([x])
precondition(!FileManager.default.fileExists(atPath: retryURL.path))
try FileManager.default.createDirectory(at: missingParent, withIntermediateDirectories: true)
retryArchive.flush([x])
let retried = try readArchive(retryURL)
precondition(retried.first?.messages.first?.content == "X")
print("Chat archive ordering, deduplication, deletion and write retry passed")
