import AppKit

/// 回收站：恢复 / 彻底删除 / 清空
final class TrashWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate {
    private let tableView = NSTableView()
    private let store = HostsStore.shared

    init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 420),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = L("trash.title")
        window.minSize = NSSize(width: 480, height: 300)
        super.init(window: window)
        window.center()
        buildUI()
        reload()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildUI() {
        guard let contentView = window?.contentView else { return }

        let titleCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("title"))
        titleCol.title = L("common.title")
        titleCol.width = 240
        let typeCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("type"))
        typeCol.title = ""
        typeCol.width = 80
        let dateCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("date"))
        dateCol.title = L("common.delete")
        dateCol.width = 180
        for col in [titleCol, typeCol, dateCol] {
            col.resizingMask = .autoresizingMask
            tableView.addTableColumn(col)
        }
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.dataSource = self
        tableView.delegate = self
        tableView.allowsMultipleSelection = false

        let scroll = NSScrollView()
        scroll.documentView = tableView
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let restoreButton = NSButton(title: L("common.restore"), target: self, action: #selector(restore(_:)))
        let deleteButton = NSButton(title: L("trash.deleteForever"), target: self, action: #selector(deleteForever(_:)))
        let emptyButton = NSButton(title: L("trash.emptyAll"), target: self, action: #selector(emptyAll(_:)))
        let closeButton = NSButton(title: L("common.close"), target: self, action: #selector(closeWindow(_:)))
        let buttons = NSStackView(views: [restoreButton, deleteButton, emptyButton, NSView(), closeButton])
        buttons.orientation = .horizontal
        buttons.spacing = 10
        buttons.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(scroll)
        contentView.addSubview(buttons)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            scroll.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            scroll.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            scroll.bottomAnchor.constraint(equalTo: buttons.topAnchor, constant: -10),
            buttons.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            buttons.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            buttons.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
        ])
    }

    private func reload() {
        tableView.reloadData()
    }

    private var selectedEntry: TrashEntry? {
        let row = tableView.selectedRow
        guard row >= 0 && row < store.trash.count else { return nil }
        return store.trash[row]
    }

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return df
    }()

    // MARK: - 表格

    func numberOfRows(in tableView: NSTableView) -> Int {
        return store.trash.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let entry = store.trash[row]
        let id = tableColumn?.identifier ?? NSUserInterfaceItemIdentifier("cell")
        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = id
            let field = NSTextField(labelWithString: "")
            field.font = NSFont.systemFont(ofSize: 12)
            field.lineBreakMode = .byTruncatingTail
            field.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(field)
            cell.textField = field
            NSLayoutConstraint.activate([
                field.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                field.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                field.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }
        switch id.rawValue {
        case "title":
            cell.textField?.stringValue = entry.item.title
        case "type":
            switch entry.item.type {
            case .local: cell.textField?.stringValue = L("type.local")
            case .remote: cell.textField?.stringValue = L("type.remote")
            case .group: cell.textField?.stringValue = L("type.group")
            case .folder: cell.textField?.stringValue = L("type.folder")
            }
        default:
            cell.textField?.stringValue = TrashWindowController.dateFormatter.string(
                from: Date(timeIntervalSince1970: entry.addTimeMs / 1000))
        }
        return cell
    }

    // MARK: - 操作

    @objc private func restore(_ sender: Any?) {
        guard let entry = selectedEntry else { return }
        store.restoreFromTrash(entry.item.id)
        reload()
    }

    @objc private func deleteForever(_ sender: Any?) {
        guard let entry = selectedEntry else { return }
        confirm(L("trash.confirmForever")) { [weak self] in
            self?.store.deleteFromTrashForever(entry.item.id)
            self?.reload()
        }
    }

    @objc private func emptyAll(_ sender: Any?) {
        guard !store.trash.isEmpty else { return }
        confirm(L("trash.confirmForever")) { [weak self] in
            self?.store.emptyTrash()
            self?.reload()
        }
    }

    private func confirm(_ message: String, action: @escaping () -> Void) {
        let alert = NSAlert()
        alert.messageText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: L("common.ok"))
        alert.addButton(withTitle: L("common.cancel"))
        let handler: (NSApplication.ModalResponse) -> Void = { resp in
            if resp == .alertFirstButtonReturn { action() }
        }
        if let w = window { alert.beginSheetModal(for: w, completionHandler: handler) }
        else { handler(alert.runModal()) }
    }

    @objc private func closeWindow(_ sender: Any?) {
        window?.close()
    }
}
