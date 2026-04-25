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
                /* 搜索高亮 */
                mark.cql-match {
                    background: rgba(255, 220, 0, 0.45);
                    color: inherit;
                    border-radius: 2px;
                    padding: 0;
                }
                mark.cql-match.cql-current {
                    background: #ff9632;
                    color: #000;
                    box-shadow: 0 0 0 1px rgba(0,0,0,0.2);
                }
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

                // ============ 搜索逻辑 ============
                (function() {
                    var matches = [];           // 当前匹配的 <mark> 元素数组
                    var currentIndex = -1;
                    var lastQuery = '';
                    var codeEl = document.getElementById('code');
                    var originalHTML = null;    // 原始高亮后 HTML，便于清除

                    function postResult() {
                        if (window.webkit && webkit.messageHandlers && webkit.messageHandlers.searchResult) {
                            webkit.messageHandlers.searchResult.postMessage({
                                total: matches.length,
                                current: matches.length === 0 ? 0 : (currentIndex + 1)
                            });
                        }
                    }

                    function escapeRegex(s) {
                        return s.replace(/[.*+?^${}()|[\\]\\\\]/g, '\\\\$&');
                    }

                    function clearMarks() {
                        if (originalHTML !== null) {
                            codeEl.innerHTML = originalHTML;
                            originalHTML = null;
                        }
                        matches = [];
                        currentIndex = -1;
                        lastQuery = '';
                    }

                    function rebuildMatches(query) {
                        if (originalHTML === null) {
                            originalHTML = codeEl.innerHTML;
                        } else {
                            codeEl.innerHTML = originalHTML;
                        }
                        matches = [];
                        currentIndex = -1;
                        lastQuery = query;

                        if (!query) return;

                        // 遍历所有文本节点，包 <mark>
                        var re = new RegExp(escapeRegex(query), 'gi');
                        var walker = document.createTreeWalker(codeEl, NodeFilter.SHOW_TEXT, null, false);
                        var textNodes = [];
                        var node;
                        while ((node = walker.nextNode())) {
                            // 跳过行号伪元素影响（行号是 ::before content，不会进 walker）
                            textNodes.push(node);
                        }

                        textNodes.forEach(function(textNode) {
                            var text = textNode.nodeValue;
                            if (!re.test(text)) {
                                re.lastIndex = 0;
                                return;
                            }
                            re.lastIndex = 0;

                            var frag = document.createDocumentFragment();
                            var lastIdx = 0;
                            var m;
                            while ((m = re.exec(text)) !== null) {
                                if (m.index > lastIdx) {
                                    frag.appendChild(document.createTextNode(text.slice(lastIdx, m.index)));
                                }
                                var mark = document.createElement('mark');
                                mark.className = 'cql-match';
                                mark.textContent = m[0];
                                frag.appendChild(mark);
                                matches.push(mark);
                                lastIdx = m.index + m[0].length;
                                if (m[0].length === 0) re.lastIndex++; // 防止零宽匹配死循环
                            }
                            if (lastIdx < text.length) {
                                frag.appendChild(document.createTextNode(text.slice(lastIdx)));
                            }
                            textNode.parentNode.replaceChild(frag, textNode);
                        });
                    }

                    function setCurrent(idx) {
                        if (matches.length === 0) {
                            currentIndex = -1;
                            return;
                        }
                        // 清掉之前的 current
                        matches.forEach(function(m) { m.classList.remove('cql-current'); });

                        // 环绕
                        if (idx < 0) idx = matches.length - 1;
                        if (idx >= matches.length) idx = 0;
                        currentIndex = idx;

                        var el = matches[idx];
                        el.classList.add('cql-current');
                        el.scrollIntoView({ block: 'center', behavior: 'smooth' });
                    }

                    window.__cql_search = function(query, forward, rebuild) {
                        if (rebuild || query !== lastQuery) {
                            rebuildMatches(query);
                            if (matches.length > 0) setCurrent(0);
                        } else if (matches.length > 0) {
                            setCurrent(currentIndex + (forward ? 1 : -1));
                        }
                        postResult();
                    };

                    window.__cql_clear = function() {
                        clearMarks();
                        postResult();
                    };
                })();

                // ============ 键盘快捷键 ============
                // QL 扩展无法收到 Cmd+F：宿主进程 Finder 的 File→Find 菜单会先吞掉它，
                // 跨进程视图桥也不转发 performKeyEquivalent:。但 WebView 内部的 DOM
                // keydown 一旦 WebView 是 firstResponder 就会正常派发，所以我们用
                // `/` 作为打开搜索的快捷键（vim/GitHub 风格），并把 Cmd+F 也绑上以
                // 防 Apple 哪天修复桥的转发；事件最终通过 webkit.messageHandlers
                // 回到 Swift 显示原生 SearchBar。
                (function() {
                    function isTypingTarget(t) {
                        if (!t) return false;
                        var tag = t.tagName;
                        return tag === 'INPUT' || tag === 'TEXTAREA' || t.isContentEditable;
                    }
                    function postAction(name) {
                        if (window.webkit && webkit.messageHandlers && webkit.messageHandlers.cqlAction) {
                            webkit.messageHandlers.cqlAction.postMessage(name);
                        }
                    }
                    document.addEventListener('keydown', function(e) {
                        if (e.key === '/' && !e.metaKey && !e.ctrlKey && !e.altKey) {
                            if (isTypingTarget(e.target)) return;
                            e.preventDefault();
                            postAction('showSearch');
                            return;
                        }
                        if (e.key === 'f' && e.metaKey && !e.ctrlKey && !e.altKey && !e.shiftKey) {
                            e.preventDefault();
                            postAction('showSearch');
                            return;
                        }
                    }, true);
                })();
            </script>
        </body>
        </html>
        """
    }
}
