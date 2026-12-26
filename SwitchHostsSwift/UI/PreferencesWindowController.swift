import AppKit

final class PreferencesWindowController: NSWindowController {
    private let store = HostsStore.shared
    private let choicePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let appearancePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let launchCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let dockCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)

    init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 220),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = L("prefs.title")
        super.init(window: window)
        window.center()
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
        l.widthAnchor.constraint(equalToConstant: 150).isActive = true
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
        let prefs = store.prefs

        choicePopup.addItems(withTitles: [L("prefs.choiceMode.multiple"), L("prefs.choiceMode.single")])
        choicePopup.selectItem(at: prefs.choiceMode == 1 ? 1 : 0)
        choicePopup.target = self
        choicePopup.action = #selector(choiceChanged(_:))

        appearancePopup.addItems(withTitles: [L("prefs.appearance.system"),
                                              L("prefs.appearance.light"),
                                              L("prefs.appearance.dark")])
        switch prefs.appearance {
        case "light": appearancePopup.selectItem(at: 1)
        case "dark": appearancePopup.selectItem(at: 2)
        default: appearancePopup.selectItem(at: 0)
        }
        appearancePopup.target = self
        appearancePopup.action = #selector(appearanceChanged(_:))

        launchCheck.title = L("prefs.launchAtLogin")
        launchCheck.state = prefs.launchAtLogin ? .on : .off
        launchCheck.target = self
        launchCheck.action = #selector(launchChanged(_:))

        dockCheck.title = L("prefs.hideDock")
        dockCheck.state = prefs.hideDockIcon ? .on : .off
        dockCheck.target = self
        dockCheck.action = #selector(dockChanged(_:))

        let stack = NSStackView(views: [
            row([label(L("prefs.choiceMode")), choicePopup]),
            row([label(L("prefs.appearance")), appearancePopup]),
            row([label(""), launchCheck]),
            row([label(""), dockCheck]),
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.edgeInsets = NSEdgeInsets(top: 22, left: 16, bottom: 20, right: 16)
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor),
        ])
    }

    @objc private func choiceChanged(_ sender: NSPopUpButton) {
        store.prefs.choiceMode = sender.indexOfSelectedItem
        store.savePrefs()
    }

    @objc private func appearanceChanged(_ sender: NSPopUpButton) {
        switch sender.indexOfSelectedItem {
        case 1: store.prefs.appearance = "light"
        case 2: store.prefs.appearance = "dark"
        default: store.prefs.appearance = "system"
        }
        store.savePrefs()
    }

    @objc private func launchChanged(_ sender: NSButton) {
        let enabled = sender.state == .on
        sender.isEnabled = false
        LoginItemService.setEnabled(enabled) { [weak self] ok in
            guard let self = self else { return }
            self.launchCheck.isEnabled = true
            if ok {
                self.store.prefs.launchAtLogin = enabled
                self.store.savePrefs()
            } else {
                self.launchCheck.state = enabled ? .off : .on
                let alert = NSAlert()
                alert.messageText = L("prefs.launchFail")
                alert.alertStyle = .warning
                alert.addButton(withTitle: L("common.ok"))
                if let w = self.window { alert.beginSheetModal(for: w, completionHandler: nil) }
                else { alert.runModal() }
            }
        }
    }

    @objc private func dockChanged(_ sender: NSButton) {
        store.prefs.hideDockIcon = sender.state == .on
        store.savePrefs()
        if store.prefs.hideDockIcon {
            // 切到 accessory 后把主窗口带回前台，避免“消失”
            DispatchQueue.main.async {
                AppDelegate.shared.showMainWindow()
            }
        }
    }
}
