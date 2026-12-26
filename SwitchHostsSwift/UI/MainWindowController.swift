import AppKit

final class MainWindowController: NSWindowController, NSToolbarDelegate, NSSearchFieldDelegate {
    let sidebarVC = SidebarViewController()
    let editorVC = EditorViewController()
    private let splitVC = NSSplitViewController()
    private let searchField = NSSearchField()

    private let tbNew = NSToolbarItem.Identifier("new")
    private let tbRefresh = NSToolbarItem.Identifier("refresh")
    private let tbHistory = NSToolbarItem.Identifier("history")
    private let tbTrash = NSToolbarItem.Identifier("trash")
    private let tbPrefs = NSToolbarItem.Identifier("prefs")
    private let tbSearch = NSToolbarItem.Identifier("search")

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 960, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false)
        window.title = L("app.name")
        window.minSize = NSSize(width: 720, height: 420)
        window.setFrameAutosaveName("MainWindow")
        super.init(window: window)

        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        guard let window = window else { return }

        // 分栏
        let sidebarItem = NSSplitViewItem(sidebarWithViewController: sidebarVC)
        sidebarItem.minimumThickness = 200
        sidebarItem.maximumThickness = 360
        sidebarItem.canCollapse = true
        let editorItem = NSSplitViewItem(viewController: editorVC)
        splitVC.addSplitViewItem(sidebarItem)
        splitVC.addSplitViewItem(editorItem)
        splitVC.splitView.autosaveName = "MainSplit"
        window.contentViewController = splitVC

        sidebarVC.onSelectionChange = { [weak self] item in
            self?.editorVC.load(item: item)
        }

        // 工具栏
        let toolbar = NSToolbar(identifier: "MainToolbar")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        window.toolbar = toolbar

        // 初始选择系统 hosts
        DispatchQueue.main.async { [weak self] in
            self?.sidebarVC.selectSystem()
        }
    }

    // MARK: - 工具栏

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        return [tbNew, tbRefresh, .flexibleSpace, tbHistory, tbTrash, tbPrefs, tbSearch]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        return toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(_ toolbar: NSToolbar,
                 itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        item.target = self
        switch itemIdentifier {
        case tbNew:
            item.label = L("toolbar.new")
            item.image = NSImage(named: NSImage.addTemplateName)
            item.action = #selector(showNewMenu(_:))
        case tbRefresh:
            item.label = L("toolbar.refreshAll")
            item.image = NSImage(named: NSImage.refreshTemplateName)
            item.action = #selector(refreshAll(_:))
        case tbHistory:
            item.label = L("toolbar.history")
            item.image = NSImage(named: NSImage.bookmarksTemplateName)
            item.action = #selector(openHistory(_:))
        case tbTrash:
            item.label = L("toolbar.trash")
            item.image = NSImage(named: NSImage.trashFullName)
            item.action = #selector(openTrash(_:))
        case tbPrefs:
            item.label = L("toolbar.prefs")
            item.image = NSImage(named: NSImage.preferencesGeneralName)
            item.action = #selector(openPrefs(_:))
        case tbSearch:
            searchField.placeholderString = L("sidebar.search")
            searchField.delegate = self
            searchField.target = self
            searchField.action = #selector(searchChanged(_:))
            item.view = searchField
            item.minSize = NSSize(width: 140, height: 22)
            item.maxSize = NSSize(width: 200, height: 22)
            item.label = L("sidebar.search")
        default:
            return nil
        }
        return item
    }

    func controlTextDidChange(_ obj: Notification) {
        sidebarVC.searchText = searchField.stringValue
    }

    @objc private func searchChanged(_ sender: Any?) {
        sidebarVC.searchText = searchField.stringValue
    }

    @objc private func showNewMenu(_ sender: Any?) {
        let menu = NSMenu()
        menu.addItem(withTitle: L("ctx.newLocal"), action: #selector(newLocal(_:)), keyEquivalent: "")
        menu.addItem(withTitle: L("ctx.newRemote"), action: #selector(newRemote(_:)), keyEquivalent: "")
        menu.addItem(withTitle: L("ctx.newGroup"), action: #selector(newGroup(_:)), keyEquivalent: "")
        menu.addItem(withTitle: L("ctx.newFolder"), action: #selector(newFolder(_:)), keyEquivalent: "")
        for mi in menu.items { mi.target = self }
        if let toolbarItem = window?.toolbar?.items.first(where: { $0.itemIdentifier == tbNew }),
           let view = toolbarItem.view {
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.height), in: view)
        } else if let contentView = window?.contentView {
            menu.popUp(positioning: nil, at: NSPoint(x: 20, y: contentView.bounds.height - 40), in: contentView)
        }
    }

    @objc private func refreshAll(_ sender: Any?) {
        RemoteRefresher.shared.refreshAllRemote()
    }

    @objc private func openHistory(_ sender: Any?) {
        AppDelegate.shared.showHistory(sender)
    }

    @objc private func openTrash(_ sender: Any?) {
        AppDelegate.shared.showTrash(sender)
    }

    @objc private func openPrefs(_ sender: Any?) {
        AppDelegate.shared.showPreferences(sender)
    }

    // MARK: - 新建方案（菜单也路由到这里）

    @objc func newLocal(_ sender: Any?) {
        sidebarVC.createNew(type: .local)
    }

    @objc func newRemote(_ sender: Any?) {
        sidebarVC.createNew(type: .remote)
    }

    @objc func newGroup(_ sender: Any?) {
        sidebarVC.createNew(type: .group)
    }

    @objc func newFolder(_ sender: Any?) {
        sidebarVC.createNew(type: .folder)
    }
}
