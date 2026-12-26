import AppKit
import Foundation

/// 导入导出：兼容原版 SwitchHosts 的 JSON 备份格式，另支持纯 hosts 文本
final class ImportExportService {
    static let shared = ImportExportService()
    private init() {}

    // MARK: - 导出备份

    func exportBackup(window: NSWindow?) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "switchhosts-backup.json"
        panel.allowedFileTypes = ["json"]
        let handler: (NSApplication.ModalResponse) -> Void = { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            self?.doExportBackup(to: url, window: window)
        }
        if let w = window { panel.beginSheetModal(for: w, completionHandler: handler) }
        else { handler(panel.runModal()) }
    }

    private func doExportBackup(to url: URL, window: NSWindow?) {
        let store = HostsStore.shared
        var contents: [[String: String]] = []
        for item in HostsTree.flatten(store.list) {
            contents.append(["id": item.id, "content": store.content(of: item.id)])
        }
        let payload: [String: Any] = [
            "version": "4.0",
            "list": store.list.map { itemToDict($0) },
            "contents": contents,
        ]
        do {
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: url, options: .atomic)
            showInfo(L("io.done"), window: window)
        } catch {
            showError(LF("io.fail", error.localizedDescription), window: window)
        }
    }

    private func itemToDict(_ item: HostsItem) -> [String: Any] {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(item),
           let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return dict
        }
        return ["id": item.id, "title": item.title, "type": item.type.rawValue]
    }

    // MARK: - 导入备份

    func importBackup(window: NSWindow?) {
        let panel = NSOpenPanel()
        panel.allowedFileTypes = ["json"]
        panel.allowsMultipleSelection = false
        let handler: (NSApplication.ModalResponse) -> Void = { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            self?.doImportBackup(from: url, window: window)
        }
        if let w = window { panel.beginSheetModal(for: w, completionHandler: handler) }
        else { handler(panel.runModal()) }
    }

    private func doImportBackup(from url: URL, window: NSWindow?) {
        let store = HostsStore.shared
        do {
            let data = try Data(contentsOf: url)
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let listRaw = root["list"] as? [[String: Any]] else {
                showError(LF("io.fail", "invalid backup format"), window: window)
                return
            }
            // contents 兼容数组 [{id, content}] 与字典 {id: content}
            var contentMap: [String: String] = [:]
            if let arr = root["contents"] as? [[String: Any]] {
                for entry in arr {
                    if let id = entry["id"] as? String, let text = entry["content"] as? String {
                        contentMap[id] = text
                    }
                }
            } else if let dict = root["contents"] as? [String: String] {
                contentMap = dict
            }
            let listData = try JSONSerialization.data(withJSONObject: listRaw)
            let items = try JSONDecoder().decode([HostsItem].self, from: listData)

            // 重新分配 id，避免与现有方案冲突
            var idMap: [String: String] = [:]
            for item in HostsTree.flatten(items) {
                idMap[item.id] = UUID().uuidString.lowercased()
            }
            for item in HostsTree.flatten(items) {
                let oldId = item.id
                item.id = idMap[oldId] ?? item.id
                item.include = item.include.map { idMap[$0] ?? $0 }
                item.on = false
                if let text = contentMap[oldId] {
                    store.setContent(item.id, content: text)
                }
            }
            for item in items {
                store.add(item)
            }
            showInfo(LF("io.imported", items.count), window: window)
        } catch {
            showError(LF("io.fail", error.localizedDescription), window: window)
        }
    }

    // MARK: - 纯文本

    func exportHostsText(window: NSWindow?) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "hosts.txt"
        let handler: (NSApplication.ModalResponse) -> Void = { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            do {
                let text = SystemHostsWriter.shared.readSystemHosts()
                try text.data(using: .utf8)?.write(to: url, options: .atomic)
                self?.showInfo(L("io.done"), window: window)
            } catch {
                self?.showError(LF("io.fail", error.localizedDescription), window: window)
            }
        }
        if let w = window { panel.beginSheetModal(for: w, completionHandler: handler) }
        else { handler(panel.runModal()) }
    }

    func importHostsText(window: NSWindow?) {
        let panel = NSOpenPanel()
        panel.allowedFileTypes = ["txt", "hosts"]
        panel.allowsOtherFileTypes = true
        panel.allowsMultipleSelection = false
        let handler: (NSApplication.ModalResponse) -> Void = { resp in
            guard resp == .OK, let url = panel.url else { return }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { return }
            let store = HostsStore.shared
            let item = HostsItem(title: url.deletingPathExtension().lastPathComponent, type: .local)
            store.setContent(item.id, content: text)
            store.add(item)
        }
        if let w = window { panel.beginSheetModal(for: w, completionHandler: handler) }
        else { handler(panel.runModal()) }
    }

    // MARK: - 提示

    private func showInfo(_ message: String, window: NSWindow?) {
        let alert = NSAlert()
        alert.messageText = message
        alert.alertStyle = .informational
        alert.addButton(withTitle: L("common.ok"))
        if let w = window { alert.beginSheetModal(for: w, completionHandler: nil) }
        else { alert.runModal() }
    }

    private func showError(_ message: String, window: NSWindow?) {
        let alert = NSAlert()
        alert.messageText = L("common.error")
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: L("common.ok"))
        if let w = window { alert.beginSheetModal(for: w, completionHandler: nil) }
        else { alert.runModal() }
    }
}
