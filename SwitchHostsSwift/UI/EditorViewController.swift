import AppKit

/// 右侧 hosts 编辑器：语法高亮 + 查找替换 + 自动保存
final class EditorViewController: NSViewController, NSTextViewDelegate {
    private let textView = NSTextView()
    private let scrollView = NSScrollView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let hintLabel = NSTextField(labelWithString: "")
    private let store = HostsStore.shared

    private var current: HostsItem?
    private var saveWork: DispatchWorkItem?
    private var isLoadingText = false

    private let monoFont = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 600, height: 500))

        titleLabel.font = NSFont.boldSystemFont(ofSize: 13)
        titleLabel.lineBreakMode = .byTruncatingTail
        hintLabel.font = NSFont.systemFont(ofSize: 11)
        hintLabel.textColor = .secondaryLabelColor
        hintLabel.lineBreakMode = .byTruncatingTail

        let header = NSStackView(views: [titleLabel, hintLabel])
        header.orientation = .vertical
        header.alignment = .leading
        header.spacing = 2
        header.edgeInsets = NSEdgeInsets(top: 8, left: 12, bottom: 6, right: 12)
        header.translatesAutoresizingMaskIntoConstraints = false

        textView.isRichText = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.allowsUndo = true
        textView.font = monoFont
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.delegate = self
        textView.isEditable = false
        textView.string = ""

        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(header)
        view.addSubview(scrollView)
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            header.topAnchor.constraint(equalTo: view.topAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: header.trailingAnchor, constant: -12),
            hintLabel.trailingAnchor.constraint(lessThanOrEqualTo: header.trailingAnchor, constant: -12),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: header.bottomAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        titleLabel.stringValue = L("editor.placeholder")
        hintLabel.stringValue = ""
        NotificationCenter.default.addObserver(self, selector: #selector(contentChanged(_:)),
                                               name: .hostsContentChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(listChanged),
                                               name: .hostsListChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(systemApplied),
                                               name: .systemHostsApplied, object: nil)
    }

    // MARK: - 加载

    func load(item: HostsItem?) {
        flushPendingSave()
        current = item
        guard let item = item else {
            isLoadingText = true
            textView.string = ""
            textView.isEditable = false
            titleLabel.stringValue = L("editor.placeholder")
            hintLabel.stringValue = ""
            isLoadingText = false
            return
        }

        isLoadingText = true
        if item.isSys {
            titleLabel.stringValue = L("sidebar.system")
            hintLabel.stringValue = L("editor.readonly.system")
            textView.string = SystemHostsWriter.shared.readSystemHosts()
            textView.isEditable = false
        } else {
            let typeTitle: String
            switch item.type {
            case .local: typeTitle = L("type.local")
            case .remote: typeTitle = L("type.remote")
            case .group: typeTitle = L("type.group")
            case .folder: typeTitle = L("type.folder")
            }
            titleLabel.stringValue = "\(item.title)  ·  \(typeTitle)"
            switch item.type {
            case .local:
                hintLabel.stringValue = ""
                textView.string = store.content(of: item.id)
                textView.isEditable = true
            case .remote:
                var hint = item.url ?? ""
                if let ms = item.lastRefreshMs {
                    let df = DateFormatter()
                    df.dateFormat = "yyyy-MM-dd HH:mm:ss"
                    hint += "   ⟳ " + df.string(from: Date(timeIntervalSince1970: ms / 1000))
                }
                hint += "   " + L("editor.readonly.remote")
                hintLabel.stringValue = hint
                textView.string = store.content(of: item.id)
                textView.isEditable = false
            case .group:
                hintLabel.stringValue = L("editor.readonly.group")
                textView.string = HostsRenderer.preview(of: item, store: store)
                textView.isEditable = false
            case .folder:
                hintLabel.stringValue = L("editor.readonly.folder")
                textView.string = HostsRenderer.preview(of: item, store: store)
                textView.isEditable = false
            }
        }
        highlight()
        isLoadingText = false
    }

    // MARK: - 通知

    @objc private func contentChanged(_ note: Notification) {
        guard let id = note.object as? String, let item = current, item.id == id else { return }
        // 外部更新（如远程刷新）时重新加载；本人正在输入则跳过
        if item.type == .remote {
            load(item: item)
        }
    }

    @objc private func listChanged() {
        guard let item = current else { return }
        if item.isSys { return }
        if item.type == .group || item.type == .folder {
            load(item: item)
        } else if store.find(item.id) == nil {
            load(item: nil) // 当前方案被删除
        } else {
            // 标题可能变化
            let title = titleLabel.stringValue
            if title.hasPrefix(item.title) == false && item.type == .local {
                load(item: item)
            }
        }
    }

    @objc private func systemApplied() {
        if let item = current, item.isSys {
            load(item: item)
        }
    }

    // MARK: - 编辑与保存

    func textDidChange(_ notification: Notification) {
        guard !isLoadingText, let item = current, item.type == .local, !item.isSys else { return }
        highlight()
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, let cur = self.current, cur.id == item.id else { return }
            self.store.setContent(item.id, content: self.textView.string)
            if item.on {
                AppController.shared.applyToSystem(completion: nil)
            }
        }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    private func flushPendingSave() {
        guard let work = saveWork, !work.isCancelled else { return }
        work.cancel()
        if let item = current, item.type == .local, !item.isSys {
            store.setContent(item.id, content: textView.string)
        }
        saveWork = nil
    }

    // MARK: - 语法高亮

    private func highlight() {
        guard let storage = textView.textStorage else { return }
        let text = storage.string
        let fullRange = NSRange(location: 0, length: (text as NSString).length)
        storage.beginEditing()
        storage.addAttribute(.font, value: monoFont, range: fullRange)
        storage.addAttribute(.foregroundColor, value: NSColor.textColor, range: fullRange)

        let nsText = text as NSString
        var lineStart = 0
        while lineStart < nsText.length {
            var lineEnd = 0
            var contentEnd = 0
            nsText.getLineStart(nil, end: &lineEnd, contentsEnd: &contentEnd,
                                for: NSRange(location: lineStart, length: 0))
            let lineRange = NSRange(location: lineStart, length: contentEnd - lineStart)
            let line = nsText.substring(with: lineRange)

            if let commentIdx = line.firstIndex(of: "#") {
                let offset = line.distance(from: line.startIndex, to: commentIdx)
                let commentRange = NSRange(location: lineStart + offset, length: lineRange.length - offset)
                storage.addAttribute(.foregroundColor, value: NSColor.systemGreen, range: commentRange)
            }
            // 行首 IP（跳过注释部分）
            let codePart: String
            if let idx = line.firstIndex(of: "#") {
                codePart = String(line[line.startIndex..<idx])
            } else {
                codePart = line
            }
            let trimmed = codePart.trimmingCharacters(in: .whitespaces)
            if let firstToken = trimmed.split(whereSeparator: { $0 == " " || $0 == "\t" }).first {
                let token = String(firstToken)
                if EditorViewController.looksLikeIP(token) {
                    if let r = codePart.range(of: token) {
                        let startOffset = codePart.distance(from: codePart.startIndex, to: r.lowerBound)
                        let tokenRange = NSRange(location: lineStart + startOffset, length: token.count)
                        storage.addAttribute(.foregroundColor, value: NSColor.systemBlue, range: tokenRange)
                        // 紧随其后的第一个域名加粗
                        let rest = codePart[r.upperBound...]
                        let restTrimmed = rest.trimmingCharacters(in: .whitespaces)
                        if let domain = restTrimmed.split(whereSeparator: { $0 == " " || $0 == "\t" }).first {
                            let d = String(domain)
                            if let dr = rest.range(of: d) {
                                let dOffset = codePart.distance(from: codePart.startIndex, to: dr.lowerBound)
                                storage.addAttribute(.foregroundColor, value: NSColor.labelColor,
                                                     range: NSRange(location: lineStart + dOffset, length: d.count))
                            }
                        }
                    }
                }
            }
            lineStart = lineEnd
            if lineEnd == nsText.length { break }
        }
        storage.endEditing()
    }

    private static func looksLikeIP(_ token: String) -> Bool {
        // IPv4
        let v4 = token.split(separator: ".")
        if v4.count == 4, v4.allSatisfy({ part in
            !part.isEmpty && part.count <= 3 && part.allSatisfy { $0.isNumber } && (Int(part) ?? 256) <= 255
        }) {
            return true
        }
        // IPv6（粗判：含冒号且仅由十六进制字符/冒号/点组成）
        if token.contains(":") {
            let allowed = CharacterSet(charactersIn: "0123456789abcdefABCDEF:.")
            return token.unicodeScalars.allSatisfy { allowed.contains($0) }
        }
        return false
    }
}
