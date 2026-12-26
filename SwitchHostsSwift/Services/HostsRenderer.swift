import Foundation

/// 把启用的方案渲染为最终写入系统 hosts 的托管文本
enum HostsRenderer {

    /// 渲染托管区内容（不含 Begin/End 标记）
    static func render(list: [HostsItem], store: HostsStore) -> String {
        var parts: [String] = []
        var visited = Set<String>()
        for item in list where item.on {
            let text = renderNode(item, store: store, visited: &visited)
            if !text.isEmpty {
                parts.append(text)
            }
        }
        return parts.joined(separator: "\n")
    }

    private static func renderNode(_ item: HostsItem, store: HostsStore, visited: inout Set<String>) -> String {
        guard !visited.contains(item.id) else { return "" } // 防止分组循环引用
        visited.insert(item.id)

        switch item.type {
        case .local, .remote:
            let content = store.content(of: item.id).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !content.isEmpty else { return "" }
            return "# [\(nodeTitle(item))]\n\(content)\n"
        case .group:
            var parts: [String] = []
            for includedId in item.include {
                if let target = store.find(includedId) {
                    let text = renderNode(target, store: store, visited: &visited)
                    if !text.isEmpty { parts.append(text) }
                }
            }
            guard !parts.isEmpty else { return "" }
            return "# {\(nodeTitle(item))}\n" + parts.joined(separator: "\n")
        case .folder:
            var parts: [String] = []
            for child in item.children ?? [] where child.on {
                let text = renderNode(child, store: store, visited: &visited)
                if !text.isEmpty { parts.append(text) }
            }
            guard !parts.isEmpty else { return "" }
            return parts.joined(separator: "\n")
        }
    }

    private static func nodeTitle(_ item: HostsItem) -> String {
        return item.title.isEmpty ? L("new.defaultTitle") : item.title
    }

    /// 组合预览：分组（包含项全部内容）或文件夹（启用子项）
    static func preview(of item: HostsItem, store: HostsStore) -> String {
        var visited = Set<String>()
        switch item.type {
        case .group:
            var parts: [String] = []
            for includedId in item.include {
                if let target = store.find(includedId) {
                    let text = renderNode(target, store: store, visited: &visited)
                    if !text.isEmpty { parts.append(text) }
                }
            }
            return parts.joined(separator: "\n")
        case .folder:
            var parts: [String] = []
            for child in item.children ?? [] where child.on {
                let text = renderNode(child, store: store, visited: &visited)
                if !text.isEmpty { parts.append(text) }
            }
            return parts.joined(separator: "\n")
        default:
            return store.content(of: item.id)
        }
    }

    /// 当前启用方案的标题摘要（用于历史记录标签）
    static func enabledTitles(list: [HostsItem]) -> String {
        let titles = HostsTree.flatten(list).filter { $0.on }.map { $0.title }
        return titles.isEmpty ? "-" : titles.joined(separator: ", ")
    }

    /// 某方案是否被任一启用的分组引用
    static func isReferencedByEnabledGroup(_ id: String, list: [HostsItem], store: HostsStore) -> Bool {
        for item in HostsTree.flatten(list) where item.type == .group && item.on {
            if item.include.contains(id) { return true }
        }
        return false
    }
}
