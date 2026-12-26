import AppKit

/// 方案树单元格
final class HostsCellView: NSTableCellView {
    let checkbox = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    let label = NSTextField(labelWithString: "")
    let badge = NSTextField(labelWithString: "")
    var itemId: String?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        label.lineBreakMode = .byTruncatingTail
        label.font = NSFont.systemFont(ofSize: 13)
        badge.font = NSFont.systemFont(ofSize: 10)
        badge.textColor = .secondaryLabelColor
        badge.setContentHuggingPriority(.required, for: .horizontal)
        badge.setContentCompressionResistancePriority(.required, for: .horizontal)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let stack = NSStackView(views: [checkbox, label, badge])
        stack.orientation = .horizontal
        stack.spacing = 5
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 4, bottom: 0, right: 6)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// 左侧方案树
final class SidebarViewController: NSViewController, NSOutlineViewDataSource, NSOutlineViewDelegate, NSMenuDelegate {
    private let outlineView = NSOutlineView()
    private let scrollView = NSScrollView()
    private let store = HostsStore.shared

    /// 置顶的“系统 HOSTS”只读节点
    let systemItem: HostsItem = {
        let item = HostsItem(id: "__system__", title: L("sidebar.system"))
        item.isSys = true
        return item
    }()

    var onSelectionChange: ((HostsItem?) -> Void)?

    var searchText: String = "" {
        didSet { reloadData() }
    }

    private var isFiltering: Bool {
        return !searchText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var selectedId: String?
    private static let dragType = NSPasteboard.PasteboardType("net.switchhostsswift.itemid")
    private static let cellId = NSUserInterfaceItemIdentifier("HostsCell")

    // MARK: - 视图

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 240, height: 500))

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("main"))
        column.resizingMask = .autoresizingMask
        outlineView.addTableColumn(column)
        outlineView.outlineTableColumn = column
        outlineView.headerView = nil
        outlineView.rowHeight = 24
        outlineView.indentationPerLevel = 14
        outlineView.floatsGroupRows = false
        outlineView.dataSource = self
        outlineView.delegate = self
        outlineView.allowsMultipleSelection = false
        outlineView.allowsEmptySelection = true
        outlineView.autoresizesOutlineColumn = false
        outlineView.target = self
        outlineView.doubleAction = #selector(doubleClick(_:))
        outlineView.registerForDraggedTypes([SidebarViewController.dragType])
        outlineView.setDraggingSourceOperationMask(.move, forLocal: true)

        let menu = NSMenu()
        menu.delegate = self
        outlineView.menu = menu

        scrollView.documentView = outlineView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(self, selector: #selector(listChanged),
                                               name: .hostsListChanged, object: nil)
        NotificationCenter.default.addObserver(
            forName: NSOutlineView.itemDidExpandNotification, object: outlineView, queue: .main
        ) { [weak self] note in
            if let item = note.userInfo?["NSObject"] as? HostsItem, item.type == .folder {
                item.folderOpen = true
                self?.store.saveListQuietly()
            }
        }
        NotificationCenter.default.addObserver(
            forName: NSOutlineView.itemDidCollapseNotification, object: outlineView, queue: .main
        ) { [weak self] note in
            if let item = note.userInfo?["NSObject"] as? HostsItem, item.type == .folder {
                item.folderOpen = false
                self?.store.saveListQuietly()
            }
        }
        reloadData()
    }

    // MARK: - 数据

    private var displayRoots: [HostsItem] {
        if isFiltering {
            let q = searchText.lowercased()
            return HostsTree.flatten(store.list).filter { $0.title.lowercased().contains(q) }
        }
        return [systemItem] + store.list
    }

    var selectedItem: HostsItem? {
        let row = outlineView.selectedRow
        guard row >= 0 else { return nil }
        return outlineView.item(atRow: row) as? HostsItem
    }

    @objc private func listChanged() {
        reloadData()
    }

    func reloadData() {
        guard isViewLoaded else { return }
        if let item = selectedItem { selectedId = item.id }
        outlineView.reloadData()
        if !isFiltering {
            for item in HostsTree.flatten(store.list) where item.type == .folder && item.folderOpen {
                outlineView.expandItem(item)
            }
        }
        // 恢复选择
        if let sid = selectedId {
            let target: HostsItem? = (sid == systemItem.id) ? systemItem : store.find(sid)
            if let t = target {
                let row = outlineView.row(forItem: t)
                if row >= 0 {
                    outlineView.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
                    return
                }
            }
        }
        selectedId = nil
    }

    func selectSystem() {
        let row = outlineView.row(forItem: systemItem)
        if row >= 0 {
            outlineView.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
            outlineView.scrollRowToVisible(row)
        }
    }

    func select(id: String) {
        guard let item = store.find(id) else { return }
        // 展开祖先文件夹
        var parent = HostsTree.parent(store.list, of: id)
        while let p = parent {
            outlineView.expandItem(p)
            parent = HostsTree.parent(store.list, of: p.id)
        }
        let row = outlineView.row(forItem: item)
        if row >= 0 {
            outlineView.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
            outlineView.scrollRowToVisible(row)
        }
    }

    // MARK: - NSOutlineViewDataSource

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        if item == nil { return displayRoots.count }
        guard let hosts = item as? HostsItem, !isFiltering else { return 0 }
        return hosts.children?.count ?? 0
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        if item == nil { return displayRoots[index] }
        let hosts = item as! HostsItem
        return (hosts.children ?? [])[index]
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        guard let hosts = item as? HostsItem, !isFiltering else { return false }
        return hosts.type == .folder
    }

    // MARK: - NSOutlineViewDelegate

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let hosts = item as? HostsItem else { return nil }
        let cell: HostsCellView
        if let reused = outlineView.makeView(withIdentifier: SidebarViewController.cellId, owner: self) as? HostsCellView {
            cell = reused
        } else {
            cell = HostsCellView(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
            cell.identifier = SidebarViewController.cellId
        }
        cell.itemId = hosts.id
        cell.label.stringValue = hosts.title
        cell.checkbox.target = self
        cell.checkbox.action = #selector(toggleCheckbox(_:))

        if hosts.isSys {
            cell.checkbox.isHidden = true
            cell.label.font = NSFont.boldSystemFont(ofSize: 13)
            cell.badge.stringValue = ""
        } else {
            cell.checkbox.isHidden = false
            cell.checkbox.state = hosts.on ? .on : .off
            cell.label.font = NSFont.systemFont(ofSize: 13)
            switch hosts.type {
            case .local: cell.badge.stringValue = ""
            case .remote:
                cell.badge.stringValue = L("type.remote")
                cell.badge.textColor = (hosts.lastRefreshOk == false) ? .systemRed : .secondaryLabelColor
            case .group: cell.badge.stringValue = L("type.group")
            case .folder: cell.badge.stringValue = L("type.folder")
            }
            if hosts.type != .remote { cell.badge.textColor = .secondaryLabelColor }
        }
        return cell
    }

    func outlineViewSelectionDidChange(_ notification: Notification) {
        let item = selectedItem
        selectedId = item?.id
        onSelectionChange?(item)
    }

    // MARK: - 开关

    @objc private func toggleCheckbox(_ sender: NSButton) {
        guard let cell = sender.superview?.superview as? HostsCellView ?? sender.superview as? HostsCellView,
              let id = cell.itemId,
              store.find(id) != nil else { return }
        store.setOn(id, on: sender.state == .on)
        AppController.shared.applyToSystem(completion: nil)
    }

    @objc private func doubleClick(_ sender: Any?) {
        guard let item = selectedItem, !item.isSys else { return }
        renameItem(item)
    }

    // MARK: - 右键菜单

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let row = outlineView.clickedRow
        let clicked: HostsItem? = row >= 0 ? outlineView.item(atRow: row) as? HostsItem : selectedItem

        let addLocal = menu.addItem(withTitle: L("ctx.newLocal"), action: #selector(menuNewLocal(_:)), keyEquivalent: "")
        let addRemote = menu.addItem(withTitle: L("ctx.newRemote"), action: #selector(menuNewRemote(_:)), keyEquivalent: "")
        let addGroup = menu.addItem(withTitle: L("ctx.newGroup"), action: #selector(menuNewGroup(_:)), keyEquivalent: "")
        let addFolder = menu.addItem(withTitle: L("ctx.newFolder"), action: #selector(menuNewFolder(_:)), keyEquivalent: "")
        for mi in [addLocal, addRemote, addGroup, addFolder] { mi.target = self }

        guard let item = clicked, !item.isSys else { return }
        menu.addItem(NSMenuItem.separator())

        if item.type != .local {
            let edit = menu.addItem(withTitle: L("ctx.edit"), action: #selector(menuEdit(_:)), keyEquivalent: "")
            edit.target = self
            edit.representedObject = item
        }
        let rename = menu.addItem(withTitle: L("common.rename"), action: #selector(menuRename(_:)), keyEquivalent: "")
        rename.target = self
        rename.representedObject = item

        if item.type == .remote {
            let refresh = menu.addItem(withTitle: L("ctx.refresh"), action: #selector(menuRefresh(_:)), keyEquivalent: "")
            refresh.target = self
            refresh.representedObject = item
        }
        if item.type == .local || item.type == .remote {
            let dup = menu.addItem(withTitle: L("ctx.duplicate"), action: #selector(menuDuplicate(_:)), keyEquivalent: "")
            dup.target = self
            dup.representedObject = item
        }
        menu.addItem(NSMenuItem.separator())
        let del = menu.addItem(withTitle: L("common.delete"), action: #selector(menuDelete(_:)), keyEquivalent: "")
        del.target = self
        del.representedObject = item
    }

    private func clickedOrSelectedItem(_ sender: Any?) -> HostsItem? {
        if let mi = sender as? NSMenuItem, let item = mi.representedObject as? HostsItem {
            return item
        }
        return selectedItem
    }

    /// 新建方案的目标文件夹：选中文件夹 → 其内部；选中其他 → 同级；否则顶层
    private func targetFolderForNew() -> String? {
        guard let item = selectedItem, !item.isSys else { return nil }
        if item.type == .folder { return item.id }
        return HostsTree.parent(store.list, of: item.id)?.id
    }

    @objc private func menuNewLocal(_ sender: Any?) { createNew(type: .local) }
    @objc private func menuNewRemote(_ sender: Any?) { createNew(type: .remote) }
    @objc private func menuNewGroup(_ sender: Any?) { createNew(type: .group) }
    @objc private func menuNewFolder(_ sender: Any?) { createNew(type: .folder) }

    func createNew(type: HostsType) {
        let parentId = targetFolderForNew()
        let item = HostsItem(title: L("new.defaultTitle"), type: type)
        if type == .local {
            store.setContent(item.id, content: "# \(item.title)\n")
            store.add(item, parentId: parentId)
            select(id: item.id)
            renameItem(item)
            return
        }
        ItemPropertiesSheet.present(item: item, isNew: true, parentWindow: view.window) { [weak self] accepted in
            guard accepted, let self = self else { return }
            self.store.add(item, parentId: parentId)
            self.select(id: item.id)
            if type == .remote {
                RemoteRefresher.shared.refresh(item.id, manual: true, completion: { ok, msg in
                    if !ok, let msg = msg {
                        let alert = NSAlert()
                        alert.messageText = msg
                        alert.alertStyle = .warning
                        alert.addButton(withTitle: L("common.ok"))
                        if let w = self.view.window {
                            alert.beginSheetModal(for: w, completionHandler: nil)
                        }
                    }
                })
            }
        }
    }

    @objc private func menuEdit(_ sender: Any?) {
        guard let item = clickedOrSelectedItem(sender) else { return }
        ItemPropertiesSheet.present(item: item, isNew: false, parentWindow: view.window) { [weak self] accepted in
            guard accepted, let self = self else { return }
            self.store.saveList()
            if item.on {
                AppController.shared.applyToSystem(completion: nil)
            }
            if item.type == .remote {
                RemoteRefresher.shared.refresh(item.id, manual: true, completion: nil)
            }
            self.onSelectionChange?(self.selectedItem)
        }
    }

    @objc private func menuRename(_ sender: Any?) {
        guard let item = clickedOrSelectedItem(sender) else { return }
        renameItem(item)
    }

    private func renameItem(_ item: HostsItem) {
        let alert = NSAlert()
        alert.messageText = L("common.rename")
        alert.addButton(withTitle: L("common.ok"))
        alert.addButton(withTitle: L("common.cancel"))
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = item.title
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        let handler: (NSApplication.ModalResponse) -> Void = { [weak self] resp in
            guard resp == .alertFirstButtonReturn else { return }
            let title = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if !title.isEmpty {
                self?.store.rename(item.id, title: title)
            }
        }
        if let w = view.window { alert.beginSheetModal(for: w, completionHandler: handler) }
        else { handler(alert.runModal()) }
    }

    @objc private func menuRefresh(_ sender: Any?) {
        guard let item = clickedOrSelectedItem(sender) else { return }
        RemoteRefresher.shared.refresh(item.id, manual: true) { [weak self] ok, msg in
            if !ok, let msg = msg {
                let alert = NSAlert()
                alert.messageText = msg
                alert.alertStyle = .warning
                alert.addButton(withTitle: L("common.ok"))
                if let w = self?.view.window {
                    alert.beginSheetModal(for: w, completionHandler: nil)
                }
            }
        }
    }

    @objc private func menuDuplicate(_ sender: Any?) {
        guard let item = clickedOrSelectedItem(sender) else { return }
        store.duplicate(item.id)
    }

    @objc private func menuDelete(_ sender: Any?) {
        guard let item = clickedOrSelectedItem(sender) else { return }
        let alert = NSAlert()
        alert.messageText = LF("delete.confirm", item.title)
        alert.addButton(withTitle: L("common.delete"))
        alert.addButton(withTitle: L("common.cancel"))
        alert.alertStyle = .warning
        let handler: (NSApplication.ModalResponse) -> Void = { [weak self] resp in
            guard resp == .alertFirstButtonReturn, let self = self else { return }
            let wasActive = HostsTree.flatten([item]).contains { $0.on }
            self.store.moveToTrash(item.id)
            if wasActive {
                AppController.shared.applyToSystem(completion: nil)
            }
        }
        if let w = view.window { alert.beginSheetModal(for: w, completionHandler: handler) }
        else { handler(alert.runModal()) }
    }

    // MARK: - 拖拽

    func outlineView(_ outlineView: NSOutlineView, pasteboardWriterForItem item: Any) -> NSPasteboardWriting? {
        guard let hosts = item as? HostsItem, !hosts.isSys, !isFiltering else { return nil }
        let pb = NSPasteboardItem()
        pb.setString(hosts.id, forType: SidebarViewController.dragType)
        return pb
    }

    func outlineView(_ outlineView: NSOutlineView,
                     validateDrop info: NSDraggingInfo,
                     proposedItem item: Any?,
                     proposedChildIndex index: Int) -> NSDragOperation {
        guard !isFiltering,
              let id = info.draggingPasteboard.string(forType: SidebarViewController.dragType),
              let dragged = store.find(id) else { return [] }
        if let target = item as? HostsItem {
            if target.isSys { return [] }
            if HostsTree.subtreeIds(dragged).contains(target.id) { return [] }
            if index == NSOutlineViewDropOnItemIndex {
                // 只允许放到文件夹上
                if target.type == .folder {
                    outlineView.setDropItem(target, dropChildIndex: NSOutlineViewDropOnItemIndex)
                    return .move
                }
                return []
            }
        }
        return .move
    }

    func outlineView(_ outlineView: NSOutlineView,
                     acceptDrop info: NSDraggingInfo,
                     item: Any?,
                     childIndex index: Int) -> Bool {
        guard let id = info.draggingPasteboard.string(forType: SidebarViewController.dragType) else { return false }
        if let target = item as? HostsItem {
            if target.isSys { return false }
            if index == NSOutlineViewDropOnItemIndex && target.type == .folder {
                let count = target.children?.count ?? 0
                store.move(id, toParent: target.id, index: count)
                target.folderOpen = true
                outlineView.expandItem(target)
            } else {
                store.move(id, toParent: target.id, index: index)
            }
        } else {
            // 顶层：displayRoots 第 0 位是系统节点，需要减 1
            let realIndex = (index == NSOutlineViewDropOnItemIndex) ? store.list.count : max(0, index - 1)
            store.move(id, toParent: nil, index: realIndex)
        }
        select(id: id)
        return true
    }
}
