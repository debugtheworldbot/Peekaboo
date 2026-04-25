# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

macOS Quick Look extension that adds syntax-highlighted code previews with in-page Cmd+F search. Two Xcode targets:

- `CodeQuickLook/` — container app (an empty SwiftUI shell whose only purpose is to host and distribute the extension; macOS will not load an extension that isn't embedded in an app).
- `CodePreviewExtension/` — the actual `QLPreviewingController` that runs in `QuickLookUIService` when the user presses space on a file in Finder.

## Build / project generation

The Xcode project is generated from `project.yml` via [XcodeGen](https://github.com/yonaskolb/XcodeGen). After editing `project.yml` (or adding/removing source files), regenerate:

```bash
xcodegen generate
```

Then either open `CodeQuickLook.xcodeproj` in Xcode, or build from the command line:

```bash
xcodebuild -project CodeQuickLook.xcodeproj -scheme CodeQuickLook -configuration Debug build
```

### Required resources (not in repo)

`CodePreviewExtension/Resources/` must contain `highlight.min.js`, `github.css`, and `github-dark.css` before building — these are referenced by `project.yml` as bundle resources and the build will fail without them. Re-download with:

```bash
cd CodePreviewExtension/Resources
curl -L -o highlight.min.js https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/highlight.min.js
curl -L -o github.css      https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/styles/github.min.css
curl -L -o github-dark.css https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/styles/github-dark.min.css
```

To support more languages than the ~35 in the default `highlight.min.js` build, use the highlight.js [download builder](https://highlightjs.org/download) and replace the file.

### Debugging the extension

The container app must be run once so the system registers the extension. Then in Finder, press space on a code file. To hit breakpoints in extension code: Xcode → Debug → Attach to Process → `QuickLookUIService`, then trigger a preview. The extension may need to be enabled manually under System Settings → General → Login Items & Extensions → Quick Look.

There are no unit tests in this project.

## Architecture — what's non-obvious

### The entire search UI lives in the WKWebView's DOM, not in AppKit

The hard constraint: a Quick Look extension cannot intercept *any* keyboard shortcut from the host (Finder), and worse, **a focused `NSTextField` inside the extension still loses every `Cmd`-modified keystroke to Finder's main menu** — `Cmd+A` selects files in Finder, `Cmd+W` closes a Finder window, `Cmd+C` copies the selected file, etc. `NSApp.sendEvent:` runs in Finder, key equivalents are checked before `keyDown` dispatch, and the remote-view bridge into QuickLookUIService does not forward `performKeyEquivalent:`. None of these intercept `Cmd+F`/`Cmd+A`/etc.: extension `keyDown` overrides, `performKeyEquivalent` overrides on the container view or a `WKWebView` subclass, or `NSEvent.addLocalMonitorForEvents` (it only sees events in QuickLookUIService; the keystrokes are in Finder). Apps like the third-party Peek work around this with an Accessibility-entitled helper app that taps shortcuts system-wide; we don't ship one.

So the search UI — trigger button, input field, count, prev/next, close — is built entirely in HTML/CSS inside `HTMLRenderer.swift`, and every key it cares about (`Enter`, `Shift+Enter`, `Esc`, `/`, `Cmd+F` as a no-op fallback) is handled by JavaScript `keydown` listeners on `<input>` and `document`. Inside an `<input>` element, WebKit's WebContent process consumes editing shortcuts (`Cmd+A`, `Cmd+C`, `Cmd+V`, `Cmd+X`, `Cmd+Z`) before AppKit ever sees them — that is the whole reason the UI must be in the WebView. `Cmd+F` is also bound in JS but only fires if a future macOS changes the bridge.

Swift in `PreviewViewController.swift` is intentionally minimal: load the HTML, then in `viewDidAppear` call `window.makeFirstResponder(self.webView)` so the WebView is immediately first responder and DOM `keydown` flows without a click. There is no `WKScriptMessageHandler`, no `NSEvent` monitor, no key handling on `NSView` subclasses — adding any of those for keyboard work is a trap because it'll appear to work in unit tests but never fire in the actual host.

New search-related shortcuts go in the second IIFE of the `<script>` block in `HTMLRenderer.swift` (the one that wires `#cql-trigger` / `#cql-input` / `#cql-close`). The first IIFE owns the highlight DOM walk; expose new commands as `window.__cql_*` functions so future Swift→JS calls (via `evaluateJavaScript`) can drive them if needed.

### Search is implemented in JavaScript, not WKFindConfiguration

`WKFindConfiguration` only returns a `Bool` — no match count, no current index — so it can't drive a `1/12`-style status. The search runs entirely in `HTMLRenderer.swift`'s injected JS:

- `window.__cql_search(query, forward, rebuild)` walks text nodes, wraps matches in `<mark class="cql-match">`, and tracks `matches[]` + `currentIndex`.
- The current match also gets `cql-current` and is scrolled into view.
- Match count is reported in-page by calling `window.__cql_set_count(total, current)` (defined by the search-bar IIFE) — no Swift round trip.
- `originalHTML` is cached on first search so `__cql_clear` can restore the unhighlighted DOM cheaply.

### HTML template (`HTMLRenderer.swift`)

The template renders code, then a small bootstrap script:
1. calls `hljs.highlightElement` on the `<code>` block,
2. splits the resulting HTML on `\n` and re-wraps each line in `<span class="line"><span class="content">…</span></span>` so a CSS counter can render gutter line numbers (`.line-numbered .line::before { content: counter(line); }`).

Light/dark theming is handled by two `<link>` tags using `media="(prefers-color-scheme: …)"` — no Swift code switches themes.

`baseURL` for `loadHTMLString` is `Bundle.main.resourceURL`, which is how the bundled JS/CSS load under the sandbox.

### Big-file guard

`preparePreviewOfFile` truncates input to 1 MB (half of `maxBytes = 2_000_000`) before rendering, otherwise highlight.js can hang and Quick Look will time the extension out. Anything that increases work per byte (new tokenizer, post-processing) needs to either stay under that budget or lower it.

### File type detection

`HighlightLanguage.detect(from:)` maps extension first, then full filename (for things like `Dockerfile`, `Makefile`, `Podfile` that have no extension), falling back to `plaintext`. The set of file types the extension is *invoked for* is separately controlled by `QLSupportedContentTypes` in `CodePreviewExtension/Info.plist` — adding a new language to `extensionMap` does nothing unless the corresponding UTI is also in that list.

### Sandbox

The extension runs sandboxed (`com.apple.security.app-sandbox = true`) with only `files.user-selected.read-only`. It can read the one file Quick Look hands it, plus its own bundle resources via `baseURL`. No network, no other filesystem access.

## Conventions

- Comments and user-facing strings in the container app are partly Chinese; match the surrounding language when editing nearby text.
- `project.yml` is the source of truth — edit it, then run `xcodegen generate`. Do not hand-edit `CodeQuickLook.xcodeproj/project.pbxproj`.
- The `MainInterface.storyboard` that Xcode auto-generates for Quick Look extensions is intentionally deleted from this repo — `loadView()` builds the entire view hierarchy in code. The storyboard reference may still appear in `git status` from the initial Xcode template.
