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

                /* ============ 搜索栏（HTML，不用 NSTextField） ============
                 * 搜索 UI 必须在 WebView 内，因为 QL 扩展里 NSTextField 拿到焦点后
                 * Cmd+A / Cmd+C / Cmd+W 等仍然会被 Finder 主菜单抢走，根本不到达
                 * 文本编辑器；而 <input> 内的所有按键都被 WebKit 在自己的进程里
                 * 消化掉，不会回到 AppKit 的菜单匹配。
                 */
                #cql-trigger, #cql-searchbar {
                    position: fixed;
                    top: 8px;
                    right: 12px;
                    z-index: 10;
                    user-select: none; -webkit-user-select: none;
                }
                #cql-trigger {
                    width: 28px; height: 28px;
                    padding: 0;
                    border-radius: 14px;
                    border: 0.5px solid rgba(0,0,0,0.18);
                    background: rgba(255,255,255,0.7);
                    backdrop-filter: blur(8px);
                    color: rgba(0,0,0,0.55);
                    cursor: pointer;
                    font: 600 14px ui-monospace, monospace;
                    line-height: 1;
                    transition: background 0.12s, color 0.12s;
                }
                #cql-trigger:hover {
                    background: rgba(255,255,255,0.95);
                    color: rgba(0,0,0,0.85);
                }
                @media (prefers-color-scheme: dark) {
                    #cql-trigger {
                        background: rgba(60,60,60,0.7);
                        border-color: rgba(255,255,255,0.18);
                        color: rgba(255,255,255,0.65);
                    }
                    #cql-trigger:hover {
                        background: rgba(90,90,90,0.95);
                        color: rgba(255,255,255,0.95);
                    }
                }

                #cql-searchbar {
                    width: 340px; height: 32px;
                    padding: 0 6px;
                    display: flex; align-items: center; gap: 2px;
                    background: rgba(255,255,255,0.96);
                    backdrop-filter: blur(12px);
                    border: 0.5px solid rgba(0,0,0,0.18);
                    border-radius: 6px;
                    box-shadow: 0 2px 12px rgba(0,0,0,0.08);
                }
                @media (prefers-color-scheme: dark) {
                    #cql-searchbar {
                        background: rgba(45,45,45,0.96);
                        border-color: rgba(255,255,255,0.16);
                        box-shadow: 0 2px 12px rgba(0,0,0,0.4);
                    }
                }
                #cql-input {
                    flex: 1; min-width: 0;
                    border: none; outline: none; background: transparent;
                    font: 12px ui-monospace, SFMono-Regular, monospace;
                    color: inherit;
                    padding: 0 6px;
                }
                #cql-count {
                    font-size: 10px;
                    color: rgba(0,0,0,0.45);
                    min-width: 44px; text-align: right;
                    padding-right: 4px;
                }
                @media (prefers-color-scheme: dark) {
                    #cql-count { color: rgba(255,255,255,0.45); }
                }
                #cql-count.cql-empty { color: #d44; }
                #cql-searchbar button {
                    width: 22px; height: 22px;
                    padding: 0;
                    border: none; background: transparent;
                    color: rgba(0,0,0,0.5);
                    border-radius: 4px;
                    cursor: pointer;
                    font: 11px/1 -apple-system, "Helvetica Neue", sans-serif;
                }
                #cql-searchbar button:hover {
                    background: rgba(0,0,0,0.08);
                    color: rgba(0,0,0,0.9);
                }
                @media (prefers-color-scheme: dark) {
                    #cql-searchbar button { color: rgba(255,255,255,0.55); }
                    #cql-searchbar button:hover {
                        background: rgba(255,255,255,0.12);
                        color: rgba(255,255,255,0.95);
                    }
                }
                [hidden] { display: none !important; }
            </style>
        </head>
        <body>
            <div class="header">\(escapedName) · \(language)</div>
            <div class="wrap">
                <pre><code id="code" class="hljs language-\(language)">\(escapedCode)</code></pre>
            </div>

            <button id="cql-trigger" type="button" title="Find in file (/)">⌕</button>
            <div id="cql-searchbar" hidden>
                <input id="cql-input" type="text" placeholder="Find" autocomplete="off"
                       autocapitalize="off" spellcheck="false">
                <span id="cql-count"></span>
                <button id="cql-prev" type="button" title="Previous (Shift+Enter)">▲</button>
                <button id="cql-next" type="button" title="Next (Enter)">▼</button>
                <button id="cql-close" type="button" title="Close (Esc)">✕</button>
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

                // ============ 搜索逻辑（高亮） ============
                (function() {
                    var matches = [];
                    var currentIndex = -1;
                    var lastQuery = '';
                    var codeEl = document.getElementById('code');
                    var originalHTML = null;

                    function reportCount() {
                        if (window.__cql_set_count) {
                            window.__cql_set_count(
                                matches.length,
                                matches.length === 0 ? 0 : (currentIndex + 1)
                            );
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

                        var re = new RegExp(escapeRegex(query), 'gi');
                        var walker = document.createTreeWalker(codeEl, NodeFilter.SHOW_TEXT, null, false);
                        var textNodes = [];
                        var node;
                        while ((node = walker.nextNode())) {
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
                                if (m[0].length === 0) re.lastIndex++;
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
                        matches.forEach(function(m) { m.classList.remove('cql-current'); });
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
                        reportCount();
                    };

                    window.__cql_clear = function() {
                        clearMarks();
                        reportCount();
                    };
                })();

                // ============ 搜索栏（UI + 快捷键） ============
                (function() {
                    var trigger = document.getElementById('cql-trigger');
                    var bar = document.getElementById('cql-searchbar');
                    var input = document.getElementById('cql-input');
                    var count = document.getElementById('cql-count');
                    var prev = document.getElementById('cql-prev');
                    var next = document.getElementById('cql-next');
                    var closeBtn = document.getElementById('cql-close');

                    function show() {
                        bar.hidden = false;
                        trigger.hidden = true;
                        input.focus();
                        input.select();
                    }

                    function hide() {
                        bar.hidden = true;
                        trigger.hidden = false;
                        if (input.value) {
                            input.value = '';
                        }
                        if (window.__cql_clear) window.__cql_clear();
                    }

                    function search(forward) {
                        if (window.__cql_search) {
                            window.__cql_search(input.value, forward, false);
                        }
                    }

                    trigger.addEventListener('click', show);
                    closeBtn.addEventListener('click', hide);
                    prev.addEventListener('click', function() { search(false); });
                    next.addEventListener('click', function() { search(true); });

                    // 实时搜索：输入即重建索引
                    input.addEventListener('input', function() {
                        if (window.__cql_search) {
                            window.__cql_search(input.value, true, true);
                        }
                    });

                    // 输入框内的键：Enter / Shift+Enter / Esc
                    // Cmd+A、Cmd+C、Cmd+V、Cmd+Z 等编辑快捷键由 WebKit 自己消化，
                    // 不会回到 Finder 的菜单匹配——这就是把 UI 放进 WebView 的关键。
                    input.addEventListener('keydown', function(e) {
                        if (e.key === 'Enter') {
                            e.preventDefault();
                            search(!e.shiftKey);
                            return;
                        }
                        if (e.key === 'Escape') {
                            e.preventDefault();
                            hide();
                            return;
                        }
                    });

                    // 全局快捷键：`/` 打开搜索，Cmd+F 也尝试一下（Finder 通常会抢走）
                    document.addEventListener('keydown', function(e) {
                        var t = e.target;
                        var typing = t && (t.tagName === 'INPUT' || t.tagName === 'TEXTAREA' || t.isContentEditable);
                        if (e.key === '/' && !e.metaKey && !e.ctrlKey && !e.altKey && !typing) {
                            e.preventDefault();
                            show();
                            return;
                        }
                        if (e.key === 'f' && e.metaKey && !e.ctrlKey && !e.altKey && !e.shiftKey) {
                            e.preventDefault();
                            show();
                            return;
                        }
                    }, true);

                    window.__cql_set_count = function(total, current) {
                        if (total === 0) {
                            if (input.value) {
                                count.textContent = '0 results';
                                count.classList.add('cql-empty');
                            } else {
                                count.textContent = '';
                                count.classList.remove('cql-empty');
                            }
                        } else {
                            count.textContent = current + '/' + total;
                            count.classList.remove('cql-empty');
                        }
                    };
                })();
            </script>
        </body>
        </html>
        """
    }
}
