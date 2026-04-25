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

### No in-preview keyboard input — by design

The extension intentionally has no search bar, no key handling, and no `WKScriptMessageHandler`. A Quick Look extension cannot reliably receive *any* keyboard input from the host (Finder): the QL panel runs in Finder's process, Finder's main window remains the keyboard target, the main menu eats every `Cmd`-modified key, and the remote-view bridge into QuickLookUIService does not forward `performKeyEquivalent:` or plain `keyDown:` to the extension's view tree. Even an `<input>` inside a focused `WKWebView` doesn't get keystrokes — there is nothing the extension can override (extension `keyDown`, `performKeyEquivalent` on the container view or a `WKWebView` subclass, `NSEvent.addLocalMonitorForEvents` in QuickLookUIService) that catches the events. The third-party Peek extension works around this with a separate Accessibility-entitled helper app that taps `Cmd`-shortcuts system-wide; we don't ship one. Don't try to add keyboard-driven UI here without that helper — it'll appear to work in tests and silently fail in the actual host.

Mouse events do bridge across, so clickable controls (buttons, scroll, selection) work fine. The standard WebKit right-click context menu inside selected text also works (Cut / Copy / Paste / Select All).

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
