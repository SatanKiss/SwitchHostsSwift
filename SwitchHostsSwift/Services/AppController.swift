import AppKit
import Foundation

/// 应用协调器：统一负责“渲染 → 写入系统 hosts → 记录历史”
final class AppController {
    static let shared = AppController()

    let store = HostsStore.shared
    let writer = SystemHostsWriter.shared

    private var applying = false
    private var pendingApply = false

    private init() {}

    /// 把当前启用方案应用到系统 hosts。completion 为 nil 时失败自动弹错误提示。
    func applyToSystem(completion: ((Bool, String?) -> Void)?) {
        if applying {
            // 合并短时间内的多次触发
            pendingApply = true
            completion?(true, nil)
            return
        }
        applying = true
        let managed = HostsRenderer.render(list: store.list, store: store)
        let full = writer.compose(managedText: managed)
        writer.write(fullText: full) { [weak self] ok, message in
            guard let self = self else { return }
            self.applying = false
            if ok {
                HistoryService.shared.add(content: managed,
                                          label: HostsRenderer.enabledTitles(list: self.store.list))
            } else if completion == nil {
                self.showApplyError(message)
            }
            completion?(ok, message)
            if self.pendingApply {
                self.pendingApply = false
                self.applyToSystem(completion: nil)
            }
        }
    }

    private func showApplyError(_ message: String?) {
        let alert = NSAlert()
        let cancelled = (message == L("apply.userCancelled"))
        alert.messageText = cancelled ? L("apply.userCancelled") : L("common.error")
        if !cancelled {
            alert.informativeText = LF("apply.fail", message ?? "unknown")
        }
        alert.alertStyle = cancelled ? .informational : .warning
        alert.addButton(withTitle: L("common.ok"))
        if let w = NSApp.keyWindow ?? NSApp.mainWindow {
            alert.beginSheetModal(for: w, completionHandler: nil)
        } else {
            alert.runModal()
        }
    }
}
