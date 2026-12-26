import AppKit

/// 程序化构建主菜单（无 xib/storyboard）
func buildMainMenu() -> NSMenu {
    let mainMenu = NSMenu()

    // 应用菜单
    let appMenuItem = NSMenuItem()
    mainMenu.addItem(appMenuItem)
    let appMenu = NSMenu()
    appMenuItem.submenu = appMenu
    appMenu.addItem(withTitle: L("menu.about"), action: #selector(AppDelegate.showAbout(_:)), keyEquivalent: "")
    appMenu.addItem(NSMenuItem.separator())
    let prefsItem = appMenu.addItem(withTitle: L("prefs.title") + "…",
                                    action: #selector(AppDelegate.showPreferences(_:)), keyEquivalent: ",")
    prefsItem.keyEquivalentModifierMask = [.command]
    appMenu.addItem(NSMenuItem.separator())
    appMenu.addItem(withTitle: L("menu.hide"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
    let hideOthers = appMenu.addItem(withTitle: L("menu.hideOthers"),
                                     action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
    hideOthers.keyEquivalentModifierMask = [.command, .option]
    appMenu.addItem(withTitle: L("menu.showAll"), action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
    appMenu.addItem(NSMenuItem.separator())
    appMenu.addItem(withTitle: L("menu.quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

    // 文件
    let fileMenuItem = NSMenuItem()
    mainMenu.addItem(fileMenuItem)
    let fileMenu = NSMenu(title: L("menu.file"))
    fileMenuItem.submenu = fileMenu
    let newMenu = NSMenu(title: L("toolbar.new"))
    let newItem = fileMenu.addItem(withTitle: L("toolbar.new"), action: nil, keyEquivalent: "")
    newItem.submenu = newMenu
    newMenu.addItem(withTitle: L("ctx.newLocal"), action: #selector(MainWindowController.newLocal(_:)), keyEquivalent: "n")
    let newRemote = newMenu.addItem(withTitle: L("ctx.newRemote"), action: #selector(MainWindowController.newRemote(_:)), keyEquivalent: "n")
    newRemote.keyEquivalentModifierMask = [.command, .shift]
    newMenu.addItem(withTitle: L("ctx.newGroup"), action: #selector(MainWindowController.newGroup(_:)), keyEquivalent: "")
    newMenu.addItem(withTitle: L("ctx.newFolder"), action: #selector(MainWindowController.newFolder(_:)), keyEquivalent: "")
    fileMenu.addItem(NSMenuItem.separator())
    fileMenu.addItem(withTitle: L("io.import"), action: #selector(AppDelegate.importBackup(_:)), keyEquivalent: "")
    fileMenu.addItem(withTitle: L("io.export"), action: #selector(AppDelegate.exportBackup(_:)), keyEquivalent: "")
    fileMenu.addItem(NSMenuItem.separator())
    fileMenu.addItem(withTitle: L("io.importHosts"), action: #selector(AppDelegate.importHostsText(_:)), keyEquivalent: "")
    fileMenu.addItem(withTitle: L("io.exportHosts"), action: #selector(AppDelegate.exportHostsText(_:)), keyEquivalent: "")
    fileMenu.addItem(NSMenuItem.separator())
    let closeItem = fileMenu.addItem(withTitle: L("common.close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    closeItem.target = nil

    // 编辑
    let editMenuItem = NSMenuItem()
    mainMenu.addItem(editMenuItem)
    let editMenu = NSMenu(title: L("menu.edit"))
    editMenuItem.submenu = editMenu
    editMenu.addItem(withTitle: L("menu.undo"), action: Selector(("undo:")), keyEquivalent: "z")
    let redo = editMenu.addItem(withTitle: L("menu.redo"), action: Selector(("redo:")), keyEquivalent: "z")
    redo.keyEquivalentModifierMask = [.command, .shift]
    editMenu.addItem(NSMenuItem.separator())
    editMenu.addItem(withTitle: L("menu.cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
    editMenu.addItem(withTitle: L("menu.copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    editMenu.addItem(withTitle: L("menu.paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
    editMenu.addItem(withTitle: L("menu.selectAll"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
    editMenu.addItem(NSMenuItem.separator())
    let findAction = NSSelectorFromString(("performTextFinderAction:"))
    let findItem = editMenu.addItem(withTitle: L("menu.find"), action: findAction, keyEquivalent: "f")
    findItem.tag = 1 // NSTextFinder.Action.showFindInterface
    let findReplaceItem = editMenu.addItem(withTitle: L("menu.findReplace"), action: findAction, keyEquivalent: "f")
    findReplaceItem.tag = 12 // showReplaceInterface
    findReplaceItem.keyEquivalentModifierMask = [.command, .option]
    let findNext = editMenu.addItem(withTitle: L("menu.findNext"), action: findAction, keyEquivalent: "g")
    findNext.tag = 2
    let findPrev = editMenu.addItem(withTitle: L("menu.findPrev"), action: findAction, keyEquivalent: "g")
    findPrev.tag = 3
    findPrev.keyEquivalentModifierMask = [.command, .shift]

    // 方案
    let hostsMenuItem = NSMenuItem()
    mainMenu.addItem(hostsMenuItem)
    let hostsMenu = NSMenu(title: L("menu.hosts"))
    hostsMenuItem.submenu = hostsMenu
    hostsMenu.addItem(withTitle: L("toolbar.refreshAll"), action: #selector(AppDelegate.refreshAllRemote(_:)), keyEquivalent: "r")
    hostsMenu.addItem(NSMenuItem.separator())
    hostsMenu.addItem(withTitle: L("history.title"), action: #selector(AppDelegate.showHistory(_:)), keyEquivalent: "")
    hostsMenu.addItem(withTitle: L("trash.title"), action: #selector(AppDelegate.showTrash(_:)), keyEquivalent: "")

    // 窗口
    let windowMenuItem = NSMenuItem()
    mainMenu.addItem(windowMenuItem)
    let windowMenu = NSMenu(title: L("menu.window"))
    windowMenuItem.submenu = windowMenu
    windowMenu.addItem(withTitle: L("menu.minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
    windowMenu.addItem(withTitle: L("menu.zoom"), action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
    NSApp.windowsMenu = windowMenu

    return mainMenu
}
