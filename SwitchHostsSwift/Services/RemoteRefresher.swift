import Foundation

/// 远程方案下载与定时刷新
final class RemoteRefresher {
    static let shared = RemoteRefresher()

    private var timer: Timer?
    private var refreshing = Set<String>()
    private let lock = NSLock()

    private init() {}

    /// 启动定时检查（每 30 秒扫描一次到期方案）
    func start() {
        stop()
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.refreshDue()
        }
        // 启动后延迟 3 秒做一轮到期检查
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.refreshDue()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// 刷新所有到期的远程方案
    func refreshDue() {
        let store = HostsStore.shared
        let now = Date().timeIntervalSince1970 * 1000
        for item in HostsTree.flatten(store.list) {
            guard item.type == .remote, item.refreshInterval > 0 else { continue }
            let last = item.lastRefreshMs ?? 0
            if now - last >= Double(item.refreshInterval) * 1000 {
                refresh(item.id, manual: false, completion: nil)
            }
        }
    }

    /// 刷新全部远程方案（工具栏按钮）
    func refreshAllRemote() {
        for item in HostsTree.flatten(HostsStore.shared.list) where item.type == .remote {
            refresh(item.id, manual: true, completion: nil)
        }
    }

    /// 刷新单个远程方案
    func refresh(_ id: String, manual: Bool, completion: ((Bool, String?) -> Void)?) {
        let store = HostsStore.shared
        guard let item = store.find(id), item.type == .remote,
              let urlStr = item.url, let url = URL(string: urlStr) else {
            completion?(false, "invalid remote item")
            return
        }
        lock.lock()
        if refreshing.contains(id) {
            lock.unlock()
            completion?(false, "already refreshing")
            return
        }
        refreshing.insert(id)
        lock.unlock()

        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let task = URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            self.lock.lock()
            self.refreshing.remove(id)
            self.lock.unlock()

            DispatchQueue.main.async {
                let now = Date().timeIntervalSince1970 * 1000
                item.lastRefreshMs = now
                if let error = error {
                    item.lastRefreshOk = false
                    store.saveList()
                    let msg = LF("remote.fetchFail", item.title, error.localizedDescription)
                    if manual { completion?(false, msg) } else { NSLog("%@", msg) }
                    return
                }
                let status = (response as? HTTPURLResponse)?.statusCode ?? 200
                guard (200..<300).contains(status), let data = data,
                      var text = String(data: data, encoding: .utf8) else {
                    item.lastRefreshOk = false
                    store.saveList()
                    let msg = LF("remote.fetchFail", item.title, "HTTP \(status)")
                    if manual { completion?(false, msg) } else { NSLog("%@", msg) }
                    return
                }
                text = text.replacingOccurrences(of: "\r\n", with: "\n")
                    .replacingOccurrences(of: "\r", with: "\n")
                let old = store.content(of: id)
                item.lastRefreshOk = true
                if text != old {
                    store.setContent(id, content: text)
                }
                store.saveList()
                // 启用中（或被启用分组引用）且内容变化 → 自动重新应用
                let referenced = HostsRenderer.isReferencedByEnabledGroup(id, list: store.list, store: store)
                if text != old && (item.on || referenced) {
                    AppController.shared.applyToSystem(completion: nil)
                }
                completion?(true, nil)
            }
        }
        task.resume()
    }
}
