import Foundation

enum HTMLRenderer {
    static func render(code: String, language: String, fileName: String) -> String {
        let escapedCode = code
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")

        let escapedName = fileName
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")

        return """
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset="utf-8">
            <link rel="stylesheet" href="github-dark.css" id="theme-dark" media="(prefers-color-scheme: dark)">
            <link rel="stylesheet" href="github.css" id="theme-light" media="(prefers-color-scheme: light)">
            <script src="highlight.min.js"></script>
            <style>
                * { box-sizing: border-box; }
                html, body {
                    margin: 0; padding: 0;
                    font-family: ui-monospace, SFMono-Regular, "SF Mono", Menlo, Monaco, Consolas, monospace;
                    font-size: 12.5px;
                    line-height: 1.5;
                    background: transparent;
                    tab-size: 4;
                    -moz-tab-size: 4;
                }
                .wrap { padding: 16px 20px; padding-top: 50px; }
                .header {
                    position: fixed; top: 0; left: 0; right: 0;
                    padding: 8px 20px;
                    font-size: 11px; color: #888;
                    background: rgba(0,0,0,0.02);
                    backdrop-filter: blur(10px);
                    user-select: none; -webkit-user-select: none;
                    z-index: 1;
                }
                @media (prefers-color-scheme: dark) {
                    .header { background: rgba(255,255,255,0.04); }
                }
                pre { margin: 0; padding: 0; background: transparent !important; }
                pre code.hljs {
                    padding: 0 !important;
                    background: transparent !important;
                    display: block;
                    overflow-x: auto;
                    white-space: pre;
                    -webkit-user-select: text; user-select: text;
                }
                /* 行号 */
                .line-numbered { counter-reset: line; display: table; width: 100%; }
                .line-numbered .line { display: table-row; counter-increment: line; }
                .line-numbered .line::before {
                    content: counter(line);
                    display: table-cell;
                    text-align: right;
                    padding-right: 14px;
                    color: #888;
                    user-select: none; -webkit-user-select: none;
                    min-width: 2em;
                    opacity: 0.5;
                }
                .line-numbered .line .content { display: table-cell; white-space: pre; }
            </style>
        </head>
        <body>
            <div class="header">\(escapedName) · \(language)</div>
            <div class="wrap">
                <pre><code id="code" class="hljs language-\(language)">\(escapedCode)</code></pre>
            </div>

            <script>
                (function() {
                    var el = document.getElementById('code');
                    if (window.hljs) {
                        try { hljs.highlightElement(el); } catch (e) {}
                    }
                    // Split highlighted HTML on newlines while preserving span
                    // boundaries — multi-line spans (e.g. JSX wrapped as
                    // language-xml inside language-typescript) would otherwise
                    // break into invalid HTML and the browser's auto-recovery
                    // misaligns the line-number table layout.
                    var html = el.innerHTML;
                    var stack = [];
                    var lines = [''];
                    var i = 0;
                    while (i < html.length) {
                        var ch = html.charAt(i);
                        if (ch === '<') {
                            var end = html.indexOf('>', i);
                            if (end < 0) { lines[lines.length - 1] += html.substring(i); break; }
                            var tag = html.substring(i, end + 1);
                            lines[lines.length - 1] += tag;
                            if (tag.charAt(1) === '/') {
                                stack.pop();
                            } else if (tag.charAt(tag.length - 2) !== '/') {
                                stack.push(tag);
                            }
                            i = end + 1;
                        } else if (ch === '\\n') {
                            for (var j = stack.length - 1; j >= 0; j--) {
                                lines[lines.length - 1] += '</span>';
                            }
                            lines.push(stack.join(''));
                            i++;
                        } else {
                            lines[lines.length - 1] += ch;
                            i++;
                        }
                    }
                    var wrapped = lines.map(function(l) {
                        return '<span class="line"><span class="content">' + (l || ' ') + '</span></span>';
                    }).join('');
                    el.innerHTML = wrapped;
                    el.classList.add('line-numbered');
                })();
            </script>
        </body>
        </html>
        """
    }
}
