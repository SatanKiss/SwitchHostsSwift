import Foundation

/// 读写系统 /etc/hosts。
/// 非托管内容原样保留；托管区用 Begin/End 注释标记包裹。
/// 提权通过 osascript 的 administrator privileges（无需安装特权 helper）。
final class SystemHostsWriter {
    static let shared = SystemHostsWriter()

    static let beginMarker = "# >>>> SwitchHostsSwift Begin >>>>"
    static let endMarker = "# <<<< SwitchHostsSwift End <<<<"
    static let hostsPath = "/etc/hosts"

    private let workQueue = DispatchQueue(label: "switchhosts.writer")

    private init() {}

    /// 读取当前系统 hosts 全文
    func readSystemHosts() -> String {
        return (try? String(contentsOfFile: SystemHostsWriter.hostsPath, encoding: .utf8)) ?? ""
    }

    /// 去掉托管区后的基础内容
    func baseContent() -> String {
        return SystemHostsWriter.stripManagedBlock(readSystemHosts())
    }

    static func stripManagedBlock(_ text: String) -> String {
        guard let beginRange = text.range(of: beginMarker),
              let endRange = text.range(of: endMarker),
              beginRange.lowerBound < endRange.upperBound else {
            return text
        }
        var result = text
        result.removeSubrange(beginRange.lowerBound..<endRange.upperBound)
        // 清理残留的多余空行
        while result.contains("\n\n\n") {
            result = result.replacingOccurrences(of: "\n\n\n", with: "\n\n")
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 组合最终文件内容
    func compose(managedText: String) -> String {
        var base = baseContent()
        if !base.isEmpty && !base.hasSuffix("\n") { base += "\n" }
        let managed = managedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !managed.isEmpty else {
            return base.isEmpty ? "" : base + "\n"
        }
        return base + "\n" + SystemHostsWriter.beginMarker + "\n"
            + managed + "\n"
            + SystemHostsWriter.endMarker + "\n"
    }

    /// 写入系统 hosts（异步，弹出系统授权框），完成后在主线程回调
    func write(fullText: String, completion: @escaping (Bool, String?) -> Void) {
        workQueue.async { [weak self] in
            guard let self = self else { return }
            let fm = FileManager.default
            let tmp = HostsStore.shared.dir.appendingPathComponent("hosts_apply.tmp")
            do {
                try fullText.data(using: .utf8)?.write(to: tmp, options: .atomic)
            } catch {
                DispatchQueue.main.async { completion(false, error.localizedDescription) }
                return
            }
            let (ok, message) = self.runPrivilegedCopy(from: tmp.path)
            try? fm.removeItem(at: tmp)
            DispatchQueue.main.async {
                if ok {
                    NotificationCenter.default.post(name: .systemHostsApplied, object: nil)
                }
                completion(ok, message)
            }
        }
    }

    /// 通过 osascript 提权：复制临时文件到 /etc/hosts 并刷新 DNS 缓存
    private func runPrivilegedCopy(from tmpPath: String) -> (Bool, String?) {
        let escapedPath = tmpPath.replacingOccurrences(of: "'", with: "'\\''")
        let shell = "/bin/cp '\(escapedPath)' /etc/hosts"
            + " && /usr/sbin/chown root:wheel /etc/hosts"
            + " && /bin/chmod 644 /etc/hosts"
            + " && /usr/bin/dscacheutil -flushcache"
            + " && /usr/bin/killall -HUP mDNSResponder"
        // AppleScript 字符串转义
        let appleScriptSafe = shell
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(appleScriptSafe)\" with administrator privileges"

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", source]
        let errPipe = Pipe()
        let outPipe = Pipe()
        process.standardError = errPipe
        process.standardOutput = outPipe
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return (false, error.localizedDescription)
        }
        if process.terminationStatus == 0 {
            return (true, nil)
        }
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        let errText = String(data: errData, encoding: .utf8) ?? ""
        if errText.contains("-128") {
            return (false, L("apply.userCancelled"))
        }
        return (false, errText.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
