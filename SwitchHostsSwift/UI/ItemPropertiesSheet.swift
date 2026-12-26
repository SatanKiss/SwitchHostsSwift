import AppKit

/// 新建/编辑方案属性表单（远程 URL、刷新间隔、分组包含项、文件夹选择模式）
final class ItemPropertiesSheet: NSWindowController {
    private static var active: ItemPropertiesSheet?

    private let item: HostsItem
    private let isNew: Bool
    private let completion: (Bool) -> Void

    private let titleField = NSTextField()
    private var urlField: NSTextField?
    private var intervalPopup: NSPopUpButton?
    private var modePopup: NSPopUpButton?
    private var includeChecks: [(id: String, button: NSButton)] = []

    static func present(item: HostsItem, isNew: Bool, parentWindow: NSWindow?,
                        completion: @escaping (Bool) -> Void) {
        let sheet = ItemPropertiesSheet(item: item, isNew: isNew, completion: completion)
        active = sheet
        guard let sheetWindow = sheet.window else { active = nil; completion(false); return }
        if let parent = parentWindow {
            parent.beginSheet(sheetWindow) { _ in
                active = nil
            }
        } else {
            sheetWindow.center()
            sheetWindow.makeKeyAndOrderFront(nil)
        }
    }

    private init(item: HostsItem, isNew: Bool, completion: @escaping (Bool) -> Void) {
        self.item = item
        self.isNew = isNew
        self.completion = completion
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 300),
                              styleMask: [.titled], backing: .buffered, defer: false)
        super.init(window: window)
        if isNew {
            switch item.type {
            case .local: window.title = L("dlg.newLocal")
            case .remote: window.title = L("dlg.newRemote")
            case .group: window.title = L("dlg.newGroup")
            case .folder: window.title = L("dlg.newFolder")
            }
        } else {
            window.title = L("dlg.editProps")
        }
        buildForm()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func label(_ text: String) -> NSTextField {
        let l = NSTextField(labelWithString: text)
        l.font = NSFont.systemFont(ofSize: 12)
        l.alignment = .right
        l.translatesAutoresizingMaskIntoConstraints = false
        l.widthAnchor.constraint(equalToConstant: 90).isActive = true
        return l
    }

    private func row(_ views: [NSView]) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.spacing = 8
        stack.alignment = .centerY
        return stack
    }

    private func buildForm() {
        guard let contentView = window?.contentView else { return }

        titleField.stringValue = isNew ? "" : item.title
        titleField.placeholderString = L("new.defaultTitle")

        var rows: [NSView] = [row([label(L("dlg.title")), titleField])]

        if item.type == .remote {
            let url = NSTextField()
            url.stringValue = item.url ?? ""
            url.placeholderString = "https://example.com/hosts"
            urlField = url

            let popup = NSPopUpButton(frame: .zero, pullsDown: false)
            for value in RefreshInterval.allValues {
                let probe = HostsItem(title: "")
                probe.refreshInterval = value
                popup.addItem(withTitle: probe.refreshIntervalTitle)
            }
            if let idx = RefreshInterval.allValues.firstIndex(of: item.refreshInterval) {
                popup.selectItem(at: idx)
            }
            intervalPopup = popup

            rows.append(row([label(L("dlg.url")), url]))
            rows.append(row([label(L("dlg.refreshInterval")), popup]))
        }

        if item.type == .folder {
            let popup = NSPopUpButton(frame: .zero, pullsDown: false)
            popup.addItems(withTitles: [L("dlg.mode.default"), L("dlg.mode.single"), L("dlg.mode.multiple")])
            popup.selectItem(at: max(0, min(2, item.folderMode)))
            modePopup = popup
            rows.append(row([label(L("dlg.folderMode")), popup]))
        }

        if item.type == .group {
            let hint = NSTextField(labelWithString: L("dlg.include"))
            hint.font = NSFont.systemFont(ofSize: 12)
            rows.append(hint)

            let checkStack = NSStackView()
            checkStack.orientation = .vertical
            checkStack.alignment = .leading
            checkStack.spacing = 4
            checkStack.edgeInsets = NSEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
            for candidate in HostsTree.flatten(HostsStore.shared.list) {
                guard candidate.id != item.id, candidate.type != .folder else { continue }
                let check = NSButton(checkboxWithTitle: candidate.title, target: nil, action: nil)
                check.state = item.include.contains(candidate.id) ? .on : .off
                checkStack.addArrangedSubview(check)
                includeChecks.append((candidate.id, check))
            }
            let scroll = NSScrollView()
            scroll.documentView = checkStack
            scroll.hasVerticalScroller = true
            scroll.borderType = .bezelBorder
            scroll.translatesAutoresizingMaskIntoConstraints = false
            scroll.heightAnchor.constraint(equalToConstant: 160).isActive = true
            checkStack.translatesAutoresizingMaskIntoConstraints = false
            if let doc = scroll.documentView {
                doc.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor).isActive = true
                doc.trailingAnchor.constraint(equalTo: scroll.contentView.trailingAnchor).isActive = true
                doc.topAnchor.constraint(equalTo: scroll.contentView.topAnchor).isActive = true
            }
            rows.append(scroll)
        }

        let okButton = NSButton(title: L("common.ok"), target: self, action: #selector(ok(_:)))
        okButton.keyEquivalent = "\r"
        let cancelButton = NSButton(title: L("common.cancel"), target: self, action: #selector(cancel(_:)))
        cancelButton.keyEquivalent = "\u{1b}"
        let buttons = NSStackView(views: [NSView(), cancelButton, okButton])
        buttons.orientation = .horizontal
        buttons.spacing = 10

        let stack = NSStackView(views: rows + [buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 16, bottom: 16, right: 16)
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
        // 输入控件拉伸占满
        titleField.translatesAutoresizingMaskIntoConstraints = false
        titleField.widthAnchor.constraint(greaterThanOrEqualToConstant: 280).isActive = true
        if let url = urlField {
            url.translatesAutoresizingMaskIntoConstraints = false
            url.widthAnchor.constraint(greaterThanOrEqualToConstant: 280).isActive = true
        }
        for case let scroll as NSScrollView in rows {
            scroll.widthAnchor.constraint(equalToConstant: 400).isActive = true
        }
        buttons.translatesAutoresizingMaskIntoConstraints = false
        buttons.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32).isActive = true

        window?.initialFirstResponder = titleField
        window?.layoutIfNeeded()
    }

    private func endSheet() {
        if let w = window, let parent = w.sheetParent {
            parent.endSheet(w)
        } else {
            window?.orderOut(nil)
            ItemPropertiesSheet.active = nil
        }
    }

    @objc private func ok(_ sender: Any?) {
        if item.type == .remote {
            let url = urlField?.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard url.hasPrefix("http://") || url.hasPrefix("https://") else {
                let alert = NSAlert()
                alert.messageText = L("dlg.urlInvalid")
                alert.alertStyle = .warning
                alert.addButton(withTitle: L("common.ok"))
                if let w = window { alert.beginSheetModal(for: w, completionHandler: nil) }
                else { alert.runModal() }
                return
            }
            item.url = url
            if let popup = intervalPopup {
                item.refreshInterval = RefreshInterval.allValues[popup.indexOfSelectedItem]
            }
        }
        if item.type == .folder, let popup = modePopup {
            item.folderMode = popup.indexOfSelectedItem
        }
        if item.type == .group {
            item.include = includeChecks.filter { $0.button.state == .on }.map { $0.id }
        }
        let title = titleField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        item.title = title.isEmpty ? L("new.defaultTitle") : title
        endSheet()
        completion(true)
    }

    @objc private func cancel(_ sender: Any?) {
        endSheet()
        completion(false)
    }
}
