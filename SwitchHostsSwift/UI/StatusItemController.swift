import AppKit

/// 系统托盘（菜单栏）快速切换
final class StatusItemController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let store = HostsStore.shared

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        if let button = statusItem.button {
            button.title = "H"
            button.toolTip = L("app.name")
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    // 每次打开菜单时重建，保证状态最新
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let flat = store.list
        if flat.isEmpty {
            let empty = menu.addItem(withTitle: L("tray.noItems"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
        } else {
            appendItems(flat, depth: 0, to: menu)
        }
        menu.addItem(NSMenuItem.separator())
        let open = menu.addItem(withTitle: L("tray.open"), action: #selector(openMain(_:)), keyEquivalent: "")
        open.target = self
        menu.addItem(NSMenuItem.separator())
        let quit = menu.addItem(withTitle: L("tray.quit"), action: #selector(quit(_:)), keyEquivalent: "")
        quit.target = self
    }

    private func appendItems(_ items: [HostsItem], depth: Int, to menu: NSMenu) {
        for item in items {
            let indent = String(repeating: "    ", count: depth)
            let title = indent + item.title
            let mi = menu.addItem(withTitle: title, action: #selector(toggle(_:)), keyEquivalent: "")
            mi.target = self
            mi.state = item.on ? .on : .off
            mi.representedObject = item.id
            if item.type == .folder, let children = item.children, !children.isEmpty {
                appendItems(children, depth: depth + 1, to: menu)
            }
        }
    }

    @objc private func toggle(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let item = store.find(id) else { return }
        store.setOn(id, on: !item.on)
        AppController.shared.applyToSystem(completion: nil)
    }

    @objc private func openMain(_ sender: Any?) {
        AppDelegate.shared.showMainWindow()
    }

    @objc private func quit(_ sender: Any?) {
        NSApp.terminate(nil)
    }
}
