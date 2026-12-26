import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    static var shared: AppDelegate!

    var mainWindowController: MainWindowController!
    var statusItemController: StatusItemController!
    var preferencesWindowController: PreferencesWindowController?
    var historyWindowController: HistoryWindowController?
    var trashWindowController: TrashWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        NSApp.mainMenu = buildMainMenu()
        applyPreferences()

        mainWindowController = MainWindowController()
        mainWindowController.showWindow(nil)

        statusItemController = StatusItemController()
        RemoteRefresher.shared.start()

        NotificationCenter.default.addObserver(
            self, selector: #selector(prefsChanged),
            name: .prefsChanged, object: nil)

        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false // 托盘常驻
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showMainWindow() }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        RemoteRefresher.shared.stop()
    }

    @objc private func prefsChanged() {
        applyPreferences()
    }

    private func applyPreferences() {
        let prefs = HostsStore.shared.prefs
        switch prefs.appearance {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: NSApp.appearance = nil
        }
        NSApp.setActivationPolicy(prefs.hideDockIcon ? .accessory : .regular)
    }

    func showMainWindow() {
        mainWindowController.showWindow(nil)
        mainWindowController.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - 菜单动作

    @objc func showPreferences(_ sender: Any?) {
        if preferencesWindowController == nil {
            preferencesWindowController = PreferencesWindowController()
        }
        preferencesWindowController?.showWindow(nil)
        preferencesWindowController?.window?.makeKeyAndOrderFront(nil)
    }

    @objc func showHistory(_ sender: Any?) {
        if historyWindowController == nil {
            historyWindowController = HistoryWindowController()
        }
        historyWindowController?.showWindow(nil)
        historyWindowController?.window?.makeKeyAndOrderFront(nil)
    }

    @objc func showTrash(_ sender: Any?) {
        if trashWindowController == nil {
            trashWindowController = TrashWindowController()
        }
        trashWindowController?.showWindow(nil)
        trashWindowController?.window?.makeKeyAndOrderFront(nil)
    }

    @objc func exportBackup(_ sender: Any?) {
        ImportExportService.shared.exportBackup(window: mainWindowController.window)
    }

    @objc func importBackup(_ sender: Any?) {
        ImportExportService.shared.importBackup(window: mainWindowController.window)
    }

    @objc func exportHostsText(_ sender: Any?) {
        ImportExportService.shared.exportHostsText(window: mainWindowController.window)
    }

    @objc func importHostsText(_ sender: Any?) {
        ImportExportService.shared.importHostsText(window: mainWindowController.window)
    }

    @objc func refreshAllRemote(_ sender: Any?) {
        RemoteRefresher.shared.refreshAllRemote()
    }

    @objc func showAbout(_ sender: Any?) {
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: L("app.name"),
            .applicationVersion: "1.0",
            .credits: NSAttributedString(string: L("about.desc"),
                                         attributes: [.font: NSFont.systemFont(ofSize: 11)]),
        ])
        NSApp.activate(ignoringOtherApps: true)
    }
}
