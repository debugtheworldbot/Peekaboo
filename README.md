# CodeQuickLook

一个 macOS Quick Look 代码预览增强 extension，支持代码高亮 + Cmd+F 搜索。

## 项目结构

```
CodeQuickLook/
├── CodeQuickLook/                    # 容器 App（空壳，必须存在用于分发 extension）
└── CodePreviewExtension/             # Quick Look Preview Extension
    ├── PreviewViewController.swift   # 入口，QLPreviewingController
    ├── HTMLRenderer.swift            # HTML 模板渲染
    ├── HighlightLanguage.swift       # 扩展名 → highlight.js 语言映射
    ├── SearchBar.swift               # Cmd+F 搜索栏
    ├── Info.plist
    ├── CodePreviewExtension.entitlements
    └── Resources/
        ├── highlight.min.js          # 需手动下载
        ├── github.css                # 需手动下载
        └── github-dark.css           # 需手动下载
```

## 一、Xcode 工程创建步骤

### 1. 创建容器 App

1. Xcode → File → New → Project → macOS → App
2. Product Name: `CodeQuickLook`
3. Interface: **Storyboard**（重要：extension 模板依赖 Storyboard）
4. Language: Swift

### 2. 添加 Quick Look Preview Extension Target

1. File → New → Target → macOS → **Quick Look Preview Extension**
2. Product Name: `CodePreviewExtension`
3. Embed in Application: 选择 `CodeQuickLook`

Xcode 会自动生成一个 `MainInterface.storyboard` 和默认的 `PreviewViewController.swift`，把它们的内容替换为本仓库提供的版本。

### 3. 替换源文件

把 `CodePreviewExtension/` 目录下的 4 个 .swift 文件全部拖进 Extension target，替换 Xcode 默认生成的 `PreviewViewController.swift`。

把 `Info.plist` 内容合并到 Xcode 自动生成的 Info.plist 中（关键是 `QLSupportedContentTypes` 和 `UTImportedTypeDeclarations`）。

### 4. 配置 Storyboard

打开 `MainInterface.storyboard`：
- 选中 View Controller
- Identity Inspector 中确认 Class 是 `PreviewViewController`，Module 是 `CodePreviewExtension`
- Storyboard ID 留空即可（系统通过 NSExtensionMainStoryboard 加载初始 VC）
- View Controller 的 View 不需要在 Storyboard 里设计任何东西，代码里 `loadView()` 会全部接管

### 5. 下载 highlight.js 资源

```bash
cd CodePreviewExtension/Resources

# highlight.js 核心库（含常见语言）
curl -L -o highlight.min.js https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/highlight.min.js

# 主题
curl -L -o github.css https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/styles/github.min.css
curl -L -o github-dark.css https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/styles/github-dark.min.css
```

把这 3 个文件加入 Extension target 的 **Copy Bundle Resources** build phase。

如果想要更多语言（默认 highlight.min.js 包含约 35 种常用语言），可以用 highlight.js 官网的 [download builder](https://highlightjs.org/download) 自定义打包。

### 6. Build Settings

Extension target 的 Build Settings 里：
- **Hardened Runtime**: Yes
- **Code Signing Entitlements**: 指向 `CodePreviewExtension.entitlements`
- **Deployment Target**: macOS 11.0+（用了 `WKFindConfiguration`）

### 7. 签名

开发阶段用 Personal Team 自动签名即可。分发需要 Developer ID，并对容器 App 做公证（notarization）。

## 二、调试

1. Run 容器 App 一次（让系统注册 extension）
2. Finder 选中一个代码文件 → 空格键预览
3. 第一次可能需要去 **系统设置 → 通用 → 登录项与扩展 → Quick Look** 启用本扩展
4. 调试 extension：Xcode 菜单 Debug → Attach to Process → `QuickLookUIService`，触发预览即可命中断点

## 三、Cmd+F 工作原理

Quick Look 宿主进程（QuickLookUIService）**不会**把菜单事件通过 responder chain 转发给 extension，所以 `performFindPanelAction(_:)` 和重写 `keyDown` 都不可靠。本项目用 **`NSEvent.addLocalMonitorForEvents`** 在事件分发到 responder chain 之前直接拦截：

- 在 `viewDidAppear()` 时安装本地事件监听器
- 监听器只处理属于本 view 所在窗口的事件，避免误吞其他窗口的按键
- 拦截到 Cmd+F / Cmd+G / Cmd+Shift+G / Esc 后返回 `nil` 吞掉事件
- `viewWillDisappear()` 时移除监听器

**搜索本身**没用 `WKFindConfiguration`——它只能返回 bool，拿不到匹配总数和当前位置。改为在页面内注入 JS：遍历文本节点，包 `<mark>` 标签，自己维护 `matches[]` 和 `currentIndex`，通过 `WKScriptMessageHandler` 把 `1/12` 这样的状态回传给 Swift 显示。

**快捷键映射**：
- `Cmd+F` 显示搜索栏并聚焦输入框
- 输入文字 → 实时重建匹配（防抖在用户体验上不需要，几千行代码包一遍 mark 也就几毫秒）
- `Enter` 下一项 / `Shift+Enter` 或 `Cmd+Shift+G` 上一项 / `Cmd+G` 下一项
- `Esc` 关闭搜索栏并清除高亮

## 四、已知限制 & 注意事项

- **大文件**：>2MB 自动截断（已在代码里实现），避免 highlight.js 卡住和 Quick Look 响应超时
- **UTI 冲突**：系统对 .swift / .py 等已有内置预览，启用本扩展后要在系统设置里手动选择优先用哪个
- **沙盒**：extension 只能读系统传给它的那一个文件；Resources 目录下的 JS/CSS 通过 baseURL 加载没问题
- **Quick Look 弹出窗 vs 独立预览窗口**：空格键的临时预览面板和 `Cmd+Y` 打开的预览窗口都走同一套 extension，事件监听对两者都生效

## 五、后续可加

- 主题切换（设置面板存到 UserDefaults）
- 行号点击高亮、Minimap
- Markdown 渲染模式（用 marked.js）
- 二进制/图片文件的友好提示
- 复制按钮、字体大小快捷键
