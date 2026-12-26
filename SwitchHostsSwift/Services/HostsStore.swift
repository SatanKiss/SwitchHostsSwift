import Foundation

extension Notification.Name {
    static let hostsListChanged = Notification.Name("hostsListChanged")
    static let hostsContentChanged = Notification.Name("hostsContentChanged") // object: id
    static let prefsChanged = Notification.Name("prefsChanged")
    static let systemHostsApplied = Notification.Name("systemHostsApplied")
}

/// 数据存储：方案树 list.json + 每方案内容 contents/<id>.txt + 回收站 + 偏好
final class HostsStore {
    static let shared = HostsStore()

    let dir: URL
    private let contentsDir: URL
    private let listURL: URL
    private let trashURL: URL
    private let prefsURL: URL

    private(set) var list: [HostsItem] = []
    private(set) var trash: [TrashEntry] = []
    var prefs = Preferences()

    private let ioQueue = DispatchQueue(label: "switchhosts.store.io")

    private init() {
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        dir = support.appendingPathComponent("SwitchHostsSwift", isDirectory: true)
        contentsDir = dir.appendingPathComponent("contents", isDirectory: true)
        listURL = dir.appendingPathComponent("list.json")
        trashURL = dir.appendingPathComponent("trash.json")
        prefsURL = dir.appendingPathComponent("prefs.json")
        try? fm.createDirectory(at: contentsDir, withIntermediateDirectories: true)
        load()
    }

    // MARK: - 读取

    private func load() {
        let decoder = JSONDecoder()
        if let data = try? Data(contentsOf: listURL),
           let decoded = try? decoder.decode([HostsItem].self, from: data) {
            list = decoded
        } else {
            // 首次运行：创建一个示例方案
            let sample = HostsItem(title: L("new.defaultTitle"), type: .local)
            list = [sample]
            let sampleContent = "# " + L("new.defaultTitle") + "\n# 127.0.0.1 example.com\n# ::1 example.com\n"
            try? sampleContent.data(using: .utf8)?.write(to: contentURL(sample.id), options: .atomic)
            saveList()
        }
        if let data = try? Data(contentsOf: trashURL),
           let decoded = try? decoder.decode([TrashEntry].self, from: data) {
            trash = decoded
        }
        if let data = try? Data(contentsOf: prefsURL),
           let decoded = try? decoder.decode(Preferences.self, from: data) {
            prefs = decoded
        }
    }

    private func contentURL(_ id: String) -> URL {
        return contentsDir.appendingPathComponent(id + ".txt")
    }

    func content(of id: String) -> String {
        return (try? String(contentsOf: contentURL(id), encoding: .utf8)) ?? ""
    }

    func find(_ id: String) -> HostsItem? {
        return HostsTree.find(list, id: id)
    }

    // MARK: - 写入

    func saveList() {
        saveListQuietly()
        NotificationCenter.default.post(name: .hostsListChanged, object: nil)
    }

    /// 只落盘不发通知（用于展开/折叠状态等纯 UI 持久化，避免触发刷新循环）
    func saveListQuietly() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(list) else { return }
        try? data.write(to: listURL, options: .atomic)
    }

    private func saveTrash() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(trash) else { return }
        try? data.write(to: trashURL, options: .atomic)
    }

    func savePrefs() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(prefs) {
            try? data.write(to: prefsURL, options: .atomic)
        }
        NotificationCenter.default.post(name: .prefsChanged, object: nil)
    }

    func setContent(_ id: String, content: String) {
        try? content.data(using: .utf8)?.write(to: contentURL(id), options: .atomic)
        NotificationCenter.default.post(name: .hostsContentChanged, object: id)
    }

    // MARK: - 方案操作

    func add(_ item: HostsItem, parentId: String? = nil) {
        HostsTree.insert(&list, item: item, parentId: parentId)
        saveList()
    }

    /// 开关方案。单选模式下自动关闭同级其他方案。
    func setOn(_ id: String, on: Bool) {
        guard let item = find(id) else { return }
        item.on = on
        if on {
            let parent = HostsTree.parent(list, of: id)
            let single: Bool
            if let p = parent {
                switch p.folderMode {
                case FolderMode.single: single = true
                case FolderMode.multiple: single = false
                default: single = prefs.choiceMode == 1
                }
            } else {
                single = prefs.choiceMode == 1
            }
            if single {
                for sibling in HostsTree.siblings(list, of: id) {
                    sibling.on = false
                }
            }
        }
        saveList()
    }

    func rename(_ id: String, title: String) {
        guard let item = find(id) else { return }
        item.title = title
        saveList()
    }

    func duplicate(_ id: String) {
        guard let item = find(id) else { return }
        let copy = HostsItem(title: item.title + " copy", type: item.type)
        copy.url = item.url
        copy.refreshInterval = item.refreshInterval
        copy.folderMode = item.folderMode
        if item.type == .group {
            copy.include = item.include
        } else if item.type == .folder {
            // 深拷贝子方案
            var newChildren: [HostsItem] = []
            for child in item.children ?? [] {
                let c = HostsItem(title: child.title, type: child.type)
                c.url = child.url
                c.refreshInterval = child.refreshInterval
                c.on = child.on
                c.include = child.include
                setContent(c.id, content: content(of: child.id))
                newChildren.append(c)
            }
            copy.children = newChildren
        } else {
            setContent(copy.id, content: content(of: id))
        }
        let parent = HostsTree.parent(list, of: id)
        HostsTree.insert(&list, item: copy, parentId: parent?.id)
        saveList()
    }

    /// 删除到回收站
    func moveToTrash(_ id: String) {
        let parent = HostsTree.parent(list, of: id)
        guard let removed = HostsTree.remove(&list, id: id) else { return }
        var contents: [String: String] = [:]
        for sid in HostsTree.subtreeIds(removed) {
            contents[sid] = content(of: sid)
        }
        let entry = TrashEntry(item: removed,
                               contents: contents,
                               addTimeMs: Date().timeIntervalSince1970 * 1000,
                               parentId: parent?.id)
        trash.insert(entry, at: 0)
        saveTrash()
        saveList()
    }

    func restoreFromTrash(_ itemId: String) {
        guard let idx = trash.firstIndex(where: { $0.item.id == itemId }) else { return }
        let entry = trash.remove(at: idx)
        for (sid, text) in entry.contents {
            setContent(sid, content: text)
        }
        var parentId = entry.parentId
        if let pid = parentId, find(pid) == nil { parentId = nil }
        HostsTree.insert(&list, item: entry.item, parentId: parentId)
        saveTrash()
        saveList()
    }

    func deleteFromTrashForever(_ itemId: String) {
        guard let idx = trash.firstIndex(where: { $0.item.id == itemId }) else { return }
        let entry = trash.remove(at: idx)
        for sid in entry.contents.keys {
            try? FileManager.default.removeItem(at: contentURL(sid))
        }
        saveTrash()
    }

    func emptyTrash() {
        for entry in trash {
            for sid in entry.contents.keys {
                try? FileManager.default.removeItem(at: contentURL(sid))
            }
        }
        trash.removeAll()
        saveTrash()
    }

    /// 拖拽移动：把节点移动到目标父节点（nil 为顶层）的指定位置
    func move(_ id: String, toParent parentId: String?, index: Int) {
        guard let item = find(id) else { return }
        // 不允许移动到自身或自身的后代中
        if let pid = parentId, HostsTree.subtreeIds(item).contains(pid) { return }
        guard let removed = HostsTree.remove(&list, id: id) else { return }
        if let pid = parentId, let p = find(pid), p.type == .folder {
            var children = p.children ?? []
            let i = max(0, min(index, children.count))
            children.insert(removed, at: i)
            p.children = children
        } else {
            let i = max(0, min(index, list.count))
            list.insert(removed, at: i)
        }
        saveList()
    }

    // MARK: - 历史（由 HistoryService 使用）

    func deleteContentFile(_ id: String) {
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            try? FileManager.default.removeItem(at: self.contentURL(id))
        }
    }
}
