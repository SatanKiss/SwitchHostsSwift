import AppKit

/// 历史记录：列表 + 预览 + 恢复
final class HistoryWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate {
    private let tableView = NSTableView()
    private let previewView = NSTextView()
    private let history = HistoryService.shared
    private var entries: [HistoryEntry] = []

    private static let colId = NSUserInterfaceItemIdentifier("entry")

    init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 480),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = L("history.title")
        window.minSize = NSSize(width: 600, height: 360)
        super.init(window: window)
        window.center()
        buildUI()
        reload()
        NotificationCenter.default.addObserver(self, selector: #selector(reload),
                                               name: .historyChanged, object: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildUI() {
        guard let contentView = window?.contentView else { return }

        let column = NSTableColumn(identifier: HistoryWindowController.colId)
        column.title = L("history.title")
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.rowHeight = 40
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self

        let listScroll = NSScrollView()
        listScroll.documentView = tableView
        listScroll.hasVerticalScroller = true
        listScroll.borderType = .bezelBorder

        previewView.isEditable = false
        previewView.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        previewView.isVerticallyResizable = true
        previewView.isHorizontallyResizable = false
        previewView.autoresizingMask = [.width]
        previewView.textContainer?.widthTracksTextView = true
        let previewScroll = NSScrollView()
        previewScroll.documentView = previewView
        previewScroll.hasVerticalScroller = true
        previewScroll.borderType = .bezelBorder

        let split = NSSplitView()
        split.isVertical = true
        split.dividerStyle = .thin
        split.addArrangedSubview(listScroll)
        split.addArrangedSubview(previewScroll)
        split.translatesAutoresizingMaskIntoConstraints = false
        split.setHoldingPriority(NSLayoutConstraint.Priority(260), forSubviewAt: 0)

        let restoreButton = NSButton(title: L("history.restore"), target: self, action: #selector(restore(_:)))
        let deleteButton = NSButton(title: L("common.delete"), target: self, action: #selector(deleteEntry(_:)))
        let clearButton = NSButton(title: L("history.deleteAll"), target: self, action: #selector(clearAll(_:)))
        let closeButton = NSButton(title: L("common.close"), target: self, action: #selector(closeWindow(_:)))
        let buttons = NSStackView(views: [restoreButton, deleteButton, clearButton, NSView(), closeButton])
        buttons.orientation = .horizontal
        buttons.spacing = 10
        buttons.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(split)
        contentView.addSubview(buttons)
        NSLayoutConstraint.activate([
            split.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            split.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            split.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            split.bottomAnchor.constraint(equalTo: buttons.topAnchor, constant: -10),
            buttons.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            buttons.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            buttons.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
        ])
        listScroll.translatesAutoresizingMaskIntoConstraints = false
        listScroll.widthAnchor.constraint(greaterThanOrEqualToConstant: 240).isActive = true
    }

    @objc private func reload() {
        entries = history.entries
        tableView.reloadData()
        previewView.string = ""
        if !entries.isEmpty {
            tableView.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        }
    }

    private var selectedEntry: HistoryEntry? {
        let row = tableView.selectedRow
        guard row >= 0 && row < entries.count else { return nil }
        return entries[row]
    }

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return df
    }()

    // MARK: - 表格

    func numberOfRows(in tableView: NSTableView) -> Int {
        return entries.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let entry = entries[row]
        let id = NSUserInterfaceItemIdentifier("HistoryCell")
        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = id
            let title = NSTextField(labelWithString: "")
            title.font = NSFont.systemFont(ofSize: 12)
            title.lineBreakMode = .byTruncatingTail
            let subtitle = NSTextField(labelWithString: "")
            subtitle.font = NSFont.systemFont(ofSize: 10)
            subtitle.textColor = .secondaryLabelColor
            let stack = NSStackView(views: [title, subtitle])
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 1
            stack.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(stack)
            cell.textField = title
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 6),
                stack.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6),
                stack.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
            objc_setAssociatedObject(cell, "subtitle", subtitle, .OBJC_ASSOCIATION_RETAIN)
        }
        cell.textField?.stringValue = HistoryWindowController.dateFormatter.string(
            from: Date(timeIntervalSince1970: entry.addTimeMs / 1000))
        if let subtitle = objc_getAssociatedObject(cell, "subtitle") as? NSTextField {
            subtitle.stringValue = entry.label
        }
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        previewView.string = selectedEntry?.content ?? ""
    }

    // MARK: - 操作

    @objc private func restore(_ sender: Any?) {
        guard let entry = selectedEntry else { return }
        let writer = SystemHostsWriter.shared
        let full = writer.compose(managedText: entry.content)
        writer.write(fullText: full) { [weak self] ok, msg in
            let alert = NSAlert()
            alert.messageText = ok ? L("history.restored") : LF("apply.fail", msg ?? "unknown")
            alert.alertStyle = ok ? .informational : .warning
            alert.addButton(withTitle: L("common.ok"))
            if let w = self?.window { alert.beginSheetModal(for: w, completionHandler: nil) }
            else { alert.runModal() }
        }
    }

    @objc private func deleteEntry(_ sender: Any?) {
        guard let entry = selectedEntry else { return }
        history.remove(entry.id)
    }

    @objc private func clearAll(_ sender: Any?) {
        history.clear()
    }

    @objc private func closeWindow(_ sender: Any?) {
        window?.close()
    }
}
