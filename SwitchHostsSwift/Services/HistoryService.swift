import Foundation

extension Notification.Name {
    static let historyChanged = Notification.Name("historyChanged")
}

/// 历史记录：每次成功应用系统 hosts 后保存托管区快照
final class HistoryService {
    static let shared = HistoryService()

    private let url: URL
    private(set) var entries: [HistoryEntry] = []
    private let maxEntries = 100

    private init() {
        url = HostsStore.shared.dir.appendingPathComponent("history.json")
        if let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([HistoryEntry].self, from: data) {
            entries = decoded
        }
    }

    func add(content: String, label: String) {
        // 与最近一条内容相同则不重复记录
        if let last = entries.first, last.content == content { return }
        entries.insert(HistoryEntry(content: content, label: label), at: 0)
        if entries.count > maxEntries {
            entries = Array(entries.prefix(maxEntries))
        }
        save()
    }

    func remove(_ id: String) {
        entries.removeAll { $0.id == id }
        save()
    }

    func clear() {
        entries.removeAll()
        save()
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(entries) {
            try? data.write(to: url, options: .atomic)
        }
        NotificationCenter.default.post(name: .historyChanged, object: nil)
    }
}
