import Foundation

/// 应用偏好设置
struct Preferences: Codable {
    /// 顶层方案选择模式：0 多选；1 单选
    var choiceMode: Int = 0
    /// 外观：system / light / dark
    var appearance: String = "system"
    var launchAtLogin: Bool = false
    var hideDockIcon: Bool = false

    enum CodingKeys: String, CodingKey {
        case choiceMode = "choice_mode"
        case appearance
        case launchAtLogin = "launch_at_login"
        case hideDockIcon = "hide_dock_icon"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        choiceMode = try c.decodeIfPresent(Int.self, forKey: .choiceMode) ?? 0
        appearance = try c.decodeIfPresent(String.self, forKey: .appearance) ?? "system"
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
        hideDockIcon = try c.decodeIfPresent(Bool.self, forKey: .hideDockIcon) ?? false
    }
}

/// 回收站条目
struct TrashEntry: Codable {
    var item: HostsItem
    var contents: [String: String]
    var addTimeMs: Double
    var parentId: String?

    enum CodingKeys: String, CodingKey {
        case item, contents
        case addTimeMs = "add_time_ms"
        case parentId = "parent_id"
    }
}

/// 历史记录条目：一次成功应用后的托管区快照
struct HistoryEntry: Codable {
    var id: String
    var content: String
    var addTimeMs: Double
    var label: String

    enum CodingKeys: String, CodingKey {
        case id, content, label
        case addTimeMs = "add_time_ms"
    }

    init(content: String, label: String) {
        self.id = UUID().uuidString.lowercased()
        self.content = content
        self.addTimeMs = Date().timeIntervalSince1970 * 1000
        self.label = label
    }
}
