import SwiftUI

@main
struct CodeQuickLookApp: App {
    var body: some Scene {
        WindowGroup("CodeQuickLook") {
            ContentView()
                .frame(minWidth: 480, minHeight: 360)
        }
    }
}

struct ContentView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 56, weight: .light))
                .foregroundColor(.accentColor)

            Text("CodeQuickLook")
                .font(.title)
                .fontWeight(.semibold)

            Text("代码文件 Quick Look 预览扩展已安装。")
                .font(.callout)
                .foregroundColor(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                Label("在 Finder 中选中代码文件，按空格键预览。", systemImage: "1.circle")
                Label("如未生效，请到 系统设置 → 通用 → 登录项与扩展 → Quick Look 启用。", systemImage: "2.circle")
                Label("预览窗口中按 ⌘F 进行查找。", systemImage: "3.circle")
            }
            .font(.callout)
            .padding(.top, 8)
        }
        .padding(40)
    }
}
