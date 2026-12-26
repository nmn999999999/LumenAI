import Combine
import Foundation

@MainActor
final class ChatStore: ObservableObject {

    @Published var conversations: [Conversation] = [] {
        didSet {
            rebuildIndex()
            scheduleSave()
        }
    }
    @Published var currentConversationID: UUID?

    /// id → 数组下标 的索引：会话多时让 conversation(id:)/current 从 O(n) 降到 O(1)
    private var indexByID: [UUID: Int] = [:]

    private var saveTask: Task<Void, Never>?
    private let archive: ChatArchive

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let saveURL = docs.appendingPathComponent("conversations.json")
        let savedData = try? Data(contentsOf: saveURL)
        archive = ChatArchive(url: saveURL, savedData: savedData)
        load(data: savedData)
        if conversations.isEmpty {
            let conv = Conversation()
            conversations.append(conv)
            currentConversationID = conv.id
        }
    }

    // MARK: - 访问

    var current: Conversation? {
        get {
            if let id = currentConversationID, let i = indexByID[id] {
                return conversations[i]
            }
            return conversations.first
        }
        set {
            guard let newValue else { return }
            upsert(newValue)
        }
    }

    var currentOrNew: Conversation {
        if let current { return current }
        let conv = Conversation()
        conversations.insert(conv, at: 0)
        currentConversationID = conv.id
        return conv
    }

    func conversation(id: UUID) -> Conversation? {
        if let i = indexByID[id] { return conversations[i] }
        return nil
    }

    /// 重建 id 索引（conversations 每次变更后调用，O(n)）
    private func rebuildIndex() {
        var idx: [UUID: Int] = [:]
        idx.reserveCapacity(conversations.count)
        for (i, conv) in conversations.enumerated() {
            idx[conv.id] = i
        }
        indexByID = idx
    }

    func upsert(_ conversation: Conversation) {
        if let idx = conversations.firstIndex(where: { $0.id == conversation.id }) {
            conversations[idx] = conversation
        } else {
            conversations.insert(conversation, at: 0)
        }
        // 只在**真的变了**的时候写。流式期间 upsert 每 80ms 被调一次，而
        // `currentConversationID` 绝大多数时候本来就等于这个 id —— 无条件赋值会让这个
        // @Published 也发一次通知，等于每次上屏都白白多触发一轮全页重建。
        if currentConversationID != conversation.id {
            currentConversationID = conversation.id
        }
    }

    /// Updates an existing conversation without selecting it or restoring a deleted one.
    func updateConversation(_ conversation: Conversation) {
        guard let index = indexByID[conversation.id] else { return }
        conversations[index] = conversation
    }

    func createNew() -> Conversation {
        let conv = Conversation()
        conversations.insert(conv, at: 0)
        currentConversationID = conv.id
        return conv
    }

    func delete(_ conversation: Conversation) {
        conversations.removeAll { $0.id == conversation.id }
        if currentConversationID == conversation.id {
            currentConversationID = conversations.first?.id
        }
        if conversations.isEmpty {
            let conv = Conversation()
            conversations.append(conv)
            currentConversationID = conv.id
        }
    }

    func deleteAll() {
        conversations.removeAll()
        let conv = Conversation()
        conversations.append(conv)
        currentConversationID = conv.id
    }

    /// 从备份整体恢复会话（Backup/Restore）
    func restoreFromBackup(_ newConversations: [Conversation]) {
        let sanitized = newConversations.map { conv -> Conversation in
            var c = conv
            c.messages = c.messages.map { m in
                var mm = m
                mm.isStreaming = false
                return mm
            }
            return c
        }
        conversations = sanitized.isEmpty ? [Conversation()] : sanitized
        currentConversationID = conversations.first?.id
    }

    // MARK: - 持久化

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            persist()
        }
    }

    /// 立即落盘（忽略防抖）：App 切后台 / 即将终止时调用，避免 500ms 防抖窗口内
    /// 强杀 App 丢失最近消息。流式中也允许写（快照，重启后 isStreaming 会被复位）。
    func flushSave() {
        saveTask?.cancel()
        saveTask = nil
        archive.flush(conversations)
    }

    private func persist() {
        archive.enqueue(conversations)
    }

    private func load(data: Data?) {
        guard let data else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = (try? decoder.decode([Conversation].self, from: data)) ?? []
        conversations = decoded.map { conv in
            var c = conv
            c.messages = c.messages.map { m in
                var mm = m
                mm.isStreaming = false
                return mm
            }
            return c
        }
        currentConversationID = conversations.first?.id
    }

    // MARK: - 搜索功能

    struct SearchResult: Identifiable {
        let id = UUID()
        let conversationID: UUID
        let conversationTitle: String
        let messageID: UUID
        let messageContent: String
        let matchRange: NSRange
        let timestamp: Date
    }

    func search(query: String) -> [SearchResult] {
        guard !query.isEmpty else { return [] }

        var results: [SearchResult] = []
        // 上限：防止超大会话库时主线程扫描过久 / 结果刷屏
        let resultCap = 100

        for conversation in conversations {
            for message in conversation.messages {
                if results.count >= resultCap { return results }
                let content = message.content
                guard !content.isEmpty,
                      let range = content.range(of: query, options: .caseInsensitive) else { continue }
                
                let start = content.distance(from: content.startIndex, to: range.lowerBound)
                let length = content.distance(from: range.lowerBound, to: range.upperBound)
                let nsRange = NSRange(location: start, length: length)
                
                let result = SearchResult(
                    conversationID: conversation.id,
                    conversationTitle: conversation.title,
                    messageID: message.id,
                    messageContent: content,
                    matchRange: nsRange,
                    timestamp: message.timestamp
                )
                results.append(result)
            }
        }
        
        return results.sorted { $0.timestamp > $1.timestamp }
    }

    func search(query: String, in conversationID: UUID) -> [SearchResult] {
        guard !query.isEmpty, let conversation = conversation(id: conversationID) else { return [] }

        var results: [SearchResult] = []
        let resultCap = 100

        for message in conversation.messages {
            if results.count >= resultCap { return results }
            let content = message.content
            guard !content.isEmpty,
                  let range = content.range(of: query, options: .caseInsensitive) else { continue }
            
            let start = content.distance(from: content.startIndex, to: range.lowerBound)
            let length = content.distance(from: range.lowerBound, to: range.upperBound)
            let nsRange = NSRange(location: start, length: length)
            
            let result = SearchResult(
                conversationID: conversation.id,
                conversationTitle: conversation.title,
                messageID: message.id,
                messageContent: content,
                matchRange: nsRange,
                timestamp: message.timestamp
            )
            results.append(result)
        }
        
        return results.sorted { $0.timestamp > $1.timestamp }
    }
}

/// Submissions arrive in main-actor order. Only the serial queue accesses the last written data.
final class ChatArchive: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.lumenai.chat-archive", qos: .utility)
    private let url: URL
    private var lastWrittenData: Data?

    init(url: URL, savedData: Data?) {
        self.url = url
        lastWrittenData = savedData
    }

    func enqueue(_ snapshot: [Conversation]) {
        queue.async { self.write(snapshot) }
    }

    func flush(_ snapshot: [Conversation]) {
        queue.sync { write(snapshot) }
    }

    private func write(_ snapshot: [Conversation]) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        do {
            let data = try encoder.encode(snapshot)
            guard data != lastWrittenData else { return }
            try data.write(to: url, options: .atomic)
            lastWrittenData = data
        } catch {
            NSLog("Failed to save conversation archive: %@", error.localizedDescription)
        }
    }
}
