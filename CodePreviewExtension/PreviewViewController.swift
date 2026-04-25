import Cocoa
import Quartz
import WebKit

class PreviewViewController: NSViewController, QLPreviewingController {

    private var webView: WKWebView!

    override func loadView() {
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        container.autoresizingMask = [.width, .height]
        preferredContentSize = NSSize(width: 800, height: 600)

        webView = WKWebView(frame: container.bounds)
        webView.autoresizingMask = [.width, .height]
        webView.setValue(false, forKey: "drawsBackground")
        container.addSubview(webView)

        self.view = container
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        // 让 WebView 立刻拿到焦点：搜索 UI 全在 WebView 里，需要 DOM 收得到键事件。
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let window = self.view.window else { return }
            window.makeFirstResponder(self.webView)
        }
    }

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
}
