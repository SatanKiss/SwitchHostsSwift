import Foundation

/// hosts 方案类型，与原版 SwitchHosts 对齐
enum HostsType: String, Codable {
    case local
    case remote
    case group
    case folder
}

/// 文件夹选择模式：0 跟随全局默认；1 单选；2 多选
enum FolderMode {
    static let followDefault = 0
    static let single = 1
    static let multiple = 2
}

/// 远程刷新间隔（秒）
enum RefreshInterval {
    static let never = 0
    static let oneMinute = 60
    static let oneHour = 3600
    static let oneDay = 86400
    static let sevenDays = 604800

    static let allValues: [Int] = [never, oneMinute, oneHour, oneDay, sevenDays]
}

/// 一个 hosts 方案（本地 / 远程 / 分组 / 文件夹）
final class HostsItem: Codable {
    var id: String
    var title: String
    var type: HostsType
    var on: Bool

    // remote
    var url: String?
    var refreshInterval: Int
    var lastRefreshMs: Double?
    var lastRefreshOk: Bool?

    // group
    var include: [String]

    // folder
    var children: [HostsItem]?
    var folderMode: Int
    var folderOpen: Bool

    var isSys: Bool

    init(id: String = UUID().uuidString.lowercased(),
         title: String,
         type: HostsType = .local,
         on: Bool = false) {
        self.id = id
        self.title = title
        self.type = type
        self.on = on
        self.url = nil
        self.refreshInterval = RefreshInterval.never
        self.lastRefreshMs = nil
        self.lastRefreshOk = nil
        self.include = []
        self.children = (type == .folder) ? [] : nil
        self.folderMode = FolderMode.followDefault
        self.folderOpen = true
        self.isSys = false
    }

    enum CodingKeys: String, CodingKey {
        case id, title, type, on, url, include, children
        case refreshInterval = "refresh_interval"
        case lastRefreshMs = "last_refresh_ms"
        case lastRefreshOk = "last_refresh_ok"
        case folderMode = "folder_mode"
        case folderOpen = "folder_open"
        case isSys = "is_sys"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString.lowercased()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        type = try c.decodeIfPresent(HostsType.self, forKey: .type) ?? .local
        on = try c.decodeIfPresent(Bool.self, forKey: .on) ?? false
        url = try c.decodeIfPresent(String.self, forKey: .url)
        refreshInterval = try c.decodeIfPresent(Int.self, forKey: .refreshInterval) ?? RefreshInterval.never
        lastRefreshMs = try c.decodeIfPresent(Double.self, forKey: .lastRefreshMs)
        lastRefreshOk = try c.decodeIfPresent(Bool.self, forKey: .lastRefreshOk)
        include = try c.decodeIfPresent([String].self, forKey: .include) ?? []
        children = try c.decodeIfPresent([HostsItem].self, forKey: .children)
        folderMode = try c.decodeIfPresent(Int.self, forKey: .folderMode) ?? FolderMode.followDefault
        folderOpen = try c.decodeIfPresent(Bool.self, forKey: .folderOpen) ?? true
        isSys = try c.decodeIfPresent(Bool.self, forKey: .isSys) ?? false
        if type == .folder && children == nil { children = [] }
    }

    var isContainer: Bool {
        return type == .folder || type == .group
    }

    var refreshIntervalTitle: String {
        switch refreshInterval {
        case RefreshInterval.oneMinute: return L("refresh.1min")
        case RefreshInterval.oneHour: return L("refresh.1hour")
        case RefreshInterval.oneDay: return L("refresh.1day")
        case RefreshInterval.sevenDays: return L("refresh.7days")
        default: return L("refresh.never")
        }
    }
}

// MARK: - 树操作

enum HostsTree {
    /// 展开为平铺列表（含所有层级）
    static func flatten(_ list: [HostsItem]) -> [HostsItem] {
        var result: [HostsItem] = []
        for item in list {
            result.append(item)
            if let children = item.children {
                result.append(contentsOf: flatten(children))
            }
        }
        return result
    }

    static func find(_ list: [HostsItem], id: String) -> HostsItem? {
        for item in list {
            if item.id == id { return item }
            if let children = item.children, let found = find(children, id: id) {
                return found
            }
        }
        return nil
    }

    /// 找到某节点的父节点；顶层节点返回 nil
    static func parent(_ list: [HostsItem], of id: String) -> HostsItem? {
        for item in list {
            if let children = item.children {
                if children.contains(where: { $0.id == id }) { return item }
                if let found = parent(children, of: id) { return found }
            }
        }
        return nil
    }

    /// 同级兄弟节点（不含自身）
    static func siblings(_ list: [HostsItem], of id: String) -> [HostsItem] {
        if let p = parent(list, of: id) {
            return (p.children ?? []).filter { $0.id != id }
        }
        return list.filter { $0.id != id }
    }

    /// 从树中移除节点，返回被移除的节点
    @discardableResult
    static func remove(_ list: inout [HostsItem], id: String) -> HostsItem? {
        if let idx = list.firstIndex(where: { $0.id == id }) {
            return list.remove(at: idx)
        }
        for item in list {
            if var children = item.children {
                if let removed = remove(&children, id: id) {
                    item.children = children
                    return removed
                }
            }
        }
        return nil
    }

    /// 插入节点到指定父节点（nil 为顶层）末尾
    static func insert(_ list: inout [HostsItem], item: HostsItem, parentId: String?) {
        guard let pid = parentId else {
            list.append(item)
            return
        }
        if let p = find(list, id: pid), p.type == .folder {
            var children = p.children ?? []
            children.append(item)
            p.children = children
        } else {
            list.append(item)
        }
    }

    /// 收集某节点及其全部后代的 id
    static func subtreeIds(_ item: HostsItem) -> [String] {
        var ids = [item.id]
        for child in item.children ?? [] {
            ids.append(contentsOf: subtreeIds(child))
        }
        return ids
    }
}
