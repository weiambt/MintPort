import SwiftUI

struct Editor: View {
    @ObservedObject var model: Model
    @State var project: Project
    @Environment(\.dismiss) private var dismiss
    @State private var warning = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(model.projects.contains(where: { $0.id == project.id }) ? "编辑启动配置" : "添加项目")
                .font(.title2.bold())
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 14) {
                GridRow {
                    Text("项目名称")
                    TextField("例如 Codex Lens", text: $project.name)
                }
                GridRow {
                    Text("工作目录")
                    HStack {
                        TextField("~/Projects/my-app", text: $project.directory)
                        Button("选择…") {
                            let panel = NSOpenPanel()
                            panel.canChooseFiles = false
                            panel.canChooseDirectories = true
                            panel.allowsMultipleSelection = false
                            panel.showsHiddenFiles = true
                            if panel.runModal() == .OK, let url = panel.url {
                                project.directory = url.path
                                if project.name.isEmpty { project.name = url.lastPathComponent }
                            }
                        }
                    }
                }
                GridRow {
                    Text("启动命令")
                    TextField("npm run dev", text: $project.command, axis: .vertical)
                        .lineLimit(2...4).font(.system(size: 13, design: .monospaced))
                }
                GridRow {
                    Text("监听端口")
                    TextField("可选，如 3000。留空时只监测进程", text: $project.port)
                }
                GridRow {
                    Text("控制台链接")
                    TextField("可选，如 http://localhost:3000/admin", text: $project.console)
                }
            }.textFieldStyle(.roundedBorder).controlSize(.large)
            Text("命令通过 zsh 登录 Shell 运行。请使用前台命令，只运行可信内容，勿在配置里保存密钥。端口仅用于检测，请在命令中指定服务端口。")
                .font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            if model.status(project).managed {
                Text("启动命令和工作目录将在下次启动时生效。").foregroundStyle(Color.mintInk)
            }
            if !warning.isEmpty {
                Text(warning).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("保存") {
                    do {
                        try model.save(project)
                        dismiss()
                    } catch { warning = error.localizedDescription }
                }.keyboardShortcut(.defaultAction)
            }.controlSize(.large)
        }.padding(24).frame(width: 536)
    }
}

struct Discover: View {
    @ObservedObject var model: Model
    @State private var filter = ""
    @Environment(\.dismiss) private var dismiss
    var results: [Listener] {
        model.available.filter { filter.isEmpty || $0.process.localizedCaseInsensitiveContains(filter) || $0.port.contains(filter) }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("发现本地服务").font(.title2.bold())
                Spacer()
                Button("完成") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            Text("显示当前用户正在监听的 TCP 端口，可能包括系统组件。选择熟悉的项目，补全启动命令后保存。")
                .font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            TextField("搜索进程或端口", text: $filter).textFieldStyle(.roundedBorder).controlSize(.large)
            List(results) { service in
                HStack(spacing: 12) {
                    Image(systemName: "network").foregroundStyle(Color.mintInk)
                    Text(service.process).lineLimit(1)
                    Text("PID \(String(service.pid))").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text(":" + service.port).monospaced()
                    Button("添加") { Task { await model.importService(service) } }.buttonStyle(.bordered)
                }.frame(height: 38)
            }.listStyle(.inset).overlay { if results.isEmpty { Text("暂无匹配的服务").foregroundStyle(.secondary) } }
        }.padding(24).frame(width: 500, height: 468)
    }
}
