import Cocoa
import Quartz
import WebKit

class PreviewViewController: NSViewController, QLPreviewingController {

    private var webView: WKWebView!
    private var searchBar: SearchBar!
    private var eventMonitor: Any?
    private var lastQuery: String = ""

    // MARK: - View

    override func loadView() {
        let container = ContainerView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        container.autoresizingMask = [.width, .height]
        preferredContentSize = NSSize(width: 800, height: 600)

        // WebView
        let config = WKWebViewConfiguration()
        config.preferences.javaScriptEnabled = true
        let userContent = WKUserContentController()
        let scriptHandler = ScriptHandler(owner: self)
        userContent.add(scriptHandler, name: "searchResult")
        userContent.add(scriptHandler, name: "cqlAction")
        config.userContentController = userContent

        let webView = ShortcutHandlingWebView(frame: container.bounds, configuration: config)
        webView.autoresizingMask = [.width, .height]
        webView.setValue(false, forKey: "drawsBackground")
        webView.onKeyDown = { [weak self] event in
            self?.handleKey(event) ?? false
        }
        self.webView = webView
        container.addSubview(webView)

        // SearchBar
        searchBar = SearchBar(frame: .zero)
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        searchBar.isHidden = true
        searchBar.onSearch = { [weak self] query, forward in
            self?.performSearch(query: query, forward: forward, isNewQuery: false)
        }
        searchBar.onQueryChanged = { [weak self] query in
            self?.performSearch(query: query, forward: true, isNewQuery: true)
        }
        searchBar.onClose = { [weak self] in
            self?.hideSearchBar()
        }
        container.addSubview(searchBar)

        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: container.topAnchor, constant: 8),
            searchBar.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -8),
            searchBar.widthAnchor.constraint(equalToConstant: 340),
            searchBar.heightAnchor.constraint(equalToConstant: 32),
        ])

        container.onKeyDown = { [weak self] event in
            self?.handleKey(event) ?? false
        }

        self.view = container
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        installEventMonitor()
        // 让 WebView 拿到 first responder：QL 主菜单（Finder）会吞掉 Cmd+F，
        // 所以我们走 WebView 内的 DOM keydown 来接 `/` 触发搜索；DOM 要收到
        // 键盘事件，WebView 就必须先是 firstResponder，否则用户得先点一下预览。
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let window = self.view.window else { return }
            window.makeFirstResponder(self.webView)
        }
    }

    override func viewWillDisappear() {
        super.viewWillDisappear()
        removeEventMonitor()
    }

    deinit {
        removeEventMonitor()
    }

    // MARK: - QLPreviewingController

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        _ = self.view  // force loadView() if Quick Look hasn't requested the view yet

        let language = HighlightLanguage.detect(from: url)
        var code: String

        do {
            code = try String(contentsOf: url, encoding: .utf8)
        } catch {
            if let data = try? Data(contentsOf: url),
               let fallback = String(data: data, encoding: .isoLatin1) {
                code = fallback
            } else {
                handler(error)
                return
            }
        }

        // 大文件截断保护
        let maxBytes = 2_000_000
        if code.utf8.count > maxBytes {
            code = String(code.prefix(maxBytes / 2)) + "\n\n// ⚠️ File truncated for preview\n"
        }

        let html = HTMLRenderer.render(code: code, language: language, fileName: url.lastPathComponent)
        webView.loadHTMLString(html, baseURL: Bundle.main.resourceURL)
        handler(nil)
    }

    // MARK: - 事件监听（核心）

    /// 兜底：极少数宿主配置下，事件可能在 QuickLookUIService 进程内派发；
    /// 主要拦截路径是 ContainerView.performKeyEquivalent(with:)。
    private func installEventMonitor() {
        guard eventMonitor == nil else { return }
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self = self else { return event }
            // 只处理属于本 view 所在窗口的事件
            guard event.window === self.view.window else { return event }
            if self.handleKey(event) {
                return nil // 吞掉事件
            }
            return event
        }
    }

    private func removeEventMonitor() {
        if let m = eventMonitor {
            NSEvent.removeMonitor(m)
            eventMonitor = nil
        }
    }

    /// 返回 true 表示事件已被消费
    @discardableResult
    private func handleKey(_ event: NSEvent) -> Bool {
        switch PreviewKeyboardShortcut(event: event).action(searchIsVisible: !searchBar.isHidden) {
        case .showFind:
            showSearchBar()
            return true

        case .findNext:
            if searchBar.isHidden {
                showSearchBar()
            } else {
                searchBar.triggerSearch(forward: true)
            }
            return true

        case .findPrevious:
            if searchBar.isHidden {
                showSearchBar()
            } else {
                searchBar.triggerSearch(forward: false)
            }
            return true

        case .closeFind:
            hideSearchBar()
            return true

        case nil:
            return false
        }
    }

    // MARK: - Search

    private func showSearchBar() {
        searchBar.isHidden = false
        // 延迟一帧再设 first responder，避免刚显示的 view 还没进 responder chain
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let window = self.view.window else { return }
            window.makeFirstResponder(self.searchBar.textField)
        }
    }

    private func hideSearchBar() {
        searchBar.isHidden = true
        searchBar.textField.stringValue = ""
        lastQuery = ""
        clearHighlights()
    }

    private func performSearch(query: String, forward: Bool, isNewQuery: Bool) {
        if query.isEmpty {
            clearHighlights()
            searchBar.setStatus(matchCount: 0, currentIndex: 0)
            return
        }

        let needsRehighlight = isNewQuery || query != lastQuery
        lastQuery = query

        let escaped = jsEscape(query)
        let direction = forward ? "true" : "false"
        let rebuild = needsRehighlight ? "true" : "false"

        let js = "window.__cql_search && window.__cql_search('\(escaped)', \(direction), \(rebuild));"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    private func clearHighlights() {
        webView.evaluateJavaScript("window.__cql_clear && window.__cql_clear();", completionHandler: nil)
    }

    private func jsEscape(_ s: String) -> String {
        return s
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")
    }

    // MARK: - JS → Swift 回调

    fileprivate func didReceiveSearchResult(total: Int, current: Int) {
        searchBar.setStatus(matchCount: total, currentIndex: current)
    }

    fileprivate func didReceiveAction(_ action: String) {
        switch action {
        case "showSearch":
            showSearchBar()
        case "hideSearch":
            hideSearchBar()
        default:
            break
        }
    }
}

// MARK: - Container View（让 view 能成为 first responder + 转发按键）

private final class ContainerView: NSView {
    var onKeyDown: ((NSEvent) -> Bool)?

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if onKeyDown?(event) == true { return }
        super.keyDown(with: event)
    }

    // 关键：QL 面板由 Finder 持有，Cmd+F 会先被 Finder 主菜单的 File→Find 通过
    // performKeyEquivalent: 拦截，根本到不了 keyDown 或 NSEvent local monitor。
    // NSWindow 在调用主菜单的 performKeyEquivalent: 之前会先沿内容视图树调用
    // 子视图的 performKeyEquivalent:，并且这个调用会通过远程视图桥跨进程派发到
    // 扩展，所以这里是唯一能在菜单之前抢到 Cmd+F 的入口。
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if onKeyDown?(event) == true { return true }
        return super.performKeyEquivalent(with: event)
    }
}

private final class ShortcutHandlingWebView: WKWebView {
    var onKeyDown: ((NSEvent) -> Bool)?

    override func keyDown(with event: NSEvent) {
        if onKeyDown?(event) == true { return }
        super.keyDown(with: event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if onKeyDown?(event) == true { return true }
        return super.performKeyEquivalent(with: event)
    }
}

// MARK: - WKScriptMessageHandler

private final class ScriptHandler: NSObject, WKScriptMessageHandler {
    weak var owner: PreviewViewController?
    init(owner: PreviewViewController) { self.owner = owner }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        switch message.name {
        case "searchResult":
            guard let body = message.body as? [String: Any],
                  let total = body["total"] as? Int,
                  let current = body["current"] as? Int else { return }
            owner?.didReceiveSearchResult(total: total, current: current)
        case "cqlAction":
            guard let action = message.body as? String else { return }
            owner?.didReceiveAction(action)
        default:
            break
        }
    }
}
