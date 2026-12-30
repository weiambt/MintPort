import SwiftUI

struct Editor: View {
    @ObservedObject var model: Model
    @State var project: Project
    @Environment(\.dismiss) private var dismiss
    @State private var warning = ""
    @State private var scriptEditor = false
    private var fileMode: Bool { project.script != nil }
    private var mode: RunMode { project.mode ?? .service }
    private var isNew: Bool { !model.projects.contains { $0.id == project.id } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "添加命令" : "编辑启动配置").font(.title2.bold())
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
                GridRow {
                    Text("运行方式")
                    Picker("运行方式", selection: Binding(get: { mode }, set: { project.mode = $0 })) {
                        Text("本地服务").tag(RunMode.service)
                        Text("执行一次").tag(RunMode.task)
                        Text("交互终端").tag(RunMode.terminal)
                    }.pickerStyle(.segmented).labelsHidden().disabled(model.status(project).managed)
                }
                GridRow {
                    Text("所属项目")
                    HStack {
                        TextField("输入新项目名称，或从右侧选择", text: Binding(
                            get: { project.group ?? (isNew ? "" : project.name) }, set: { project.group = $0 }))
                        Menu("现有项目") {
                            ForEach(model.groupNames, id: \.self) { key in
                                Button(model.projects.first { $0.groupName == key }?.groupTitle ?? key) {
                                    project.group = key
                                    if project.directory.isEmpty {
                                        project.directory = model.projects.first { $0.groupName == key }?.directory ?? ""
                                    }
                                }
                            }
                        }.frame(width: 108).disabled(model.projects.isEmpty)
                    }
                }
                GridRow {
                    Text("命令名称")
                    TextField("例如 backend-web", text: $project.name)
                }
                GridRow {
                    Text("显示别名")
                    TextField("可选，例如后端服务", text: Binding(get: { project.alias ?? "" }, set: { project.alias = $0 }))
                }
                GridRow {
                    Text("工作目录")
                    HStack {
                        TextField("~/Projects/my-app", text: $project.directory)
                        Button("选择…") { choose(folder: true) }
                    }
                }
                GridRow {
                    Text("启动内容")
                    Picker("启动内容", selection: Binding(get: { fileMode }, set: { project.script = $0 ? "" : nil })) {
                        Text("单行命令").tag(false)
                        Text("Shell 脚本").tag(true)
                    }.labelsHidden().pickerStyle(.segmented)
                }
                if fileMode {
                    GridRow {
                        Text("脚本文件")
                        HStack {
                            TextField("脚本路径", text: Binding(get: { project.script ?? "" }, set: { project.script = $0 }))
                            Button("选择…") { choose(folder: false) }
                            Button("新建…") { createScript() }
                        }
                    }
                    if let file = project.scriptURL {
                        GridRow {
                            Color.clear.frame(width: 1, height: 1)
                            ScriptButtons(file: file, model: model)
                        }
                    }
                } else {
                    GridRow {
                        Text("命令")
                        TextField("npm run dev", text: $project.command)
                            .font(.system(size: 13, design: .monospaced))
                    }
                }
                if project.isService {
                    GridRow {
                        Text("监听端口")
                        TextField("可选，留空时仅监测进程", text: $project.port)
                    }
                    GridRow {
                        Text("控制台链接")
                        TextField("可选，如 http://localhost:3000/admin", text: $project.console)
                    }
                }
            }.textFieldStyle(.roundedBorder).controlSize(.large)
            Text(explanation).font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            if !warning.isEmpty { Text(warning).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            HStack {
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("保存") {
                    do {
                        var item = project
                        if fileMode && item.script?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false {
                            throw Problem("请选择或新建 Shell 脚本。")
                        }
                        if !item.isService { item.port = ""; item.console = "" }
                        try model.save(item)
                    } catch { warning = error.localizedDescription }
                }.keyboardShortcut(.defaultAction)
            }.controlSize(.large)
        }.padding(24).frame(width: 598)
            .sheet(isPresented: $scriptEditor) { if let url = project.scriptURL { ScriptEditor(file: url) } }
    }

    var explanation: String {
        switch mode {
        case .service: "服务以当前用户权限运行，请使用可信的前台命令。端口仅用于检测。命令修改后在下次启动时生效。"
        case .task: "执行一次并保留输出和退出结果。适合打开应用、构建或其他无需交互的操作。"
        case .terminal: "在系统终端中打开新会话，适合 Codex CLI 等需要键盘输入的命令。输出保留在终端。"
        }
    }

    func choose(folder: Bool) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = !folder
        panel.canChooseDirectories = folder
        panel.showsHiddenFiles = true
        if !project.directory.isEmpty { panel.directoryURL = URL(fileURLWithPath: project.path) }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if folder {
            project.directory = url.path
            if project.name.isEmpty { project.name = url.lastPathComponent }
        } else { useFile(url) }
    }
    func useFile(_ url: URL) {
        project.script = url.path
        if project.directory.isEmpty { project.directory = url.deletingLastPathComponent().path }
        if project.name.isEmpty { project.name = url.deletingPathExtension().lastPathComponent }
    }
    func createScript() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "start.sh"
        if !project.directory.isEmpty { panel.directoryURL = URL(fileURLWithPath: project.path) }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try Data("#!/bin/zsh\n\(project.command)\n".utf8).write(to: url, options: .withoutOverwriting)
            useFile(url)
            scriptEditor = true
        } catch { warning = error.localizedDescription }
    }
}

struct ScriptButtons: View {
    let file: URL
    @ObservedObject var model: Model
    @State private var editing = false
    var body: some View {
        HStack(spacing: 14) {
            Button { model.openFile(file, with: "com.apple.TextEdit") } label: {
                Label("打开", systemImage: "doc.text")
            }.help("使用文本编辑打开，不执行脚本")
            Button { editing = true } label: { Label("编辑", systemImage: "pencil") }
        }.fixedSize().buttonStyle(.plain).foregroundStyle(Color.mintInk)
            .sheet(isPresented: $editing) { ScriptEditor(file: file) }
    }
}

struct ScriptEditor: View {
    let file: URL
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var document: ScriptDocument?
    @State private var warning = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(file.lastPathComponent, systemImage: "terminal").font(.title3.bold())
            Text(file.path).lineLimit(1).truncationMode(.middle).foregroundStyle(.secondary)
            TextEditor(text: $text).font(.system(size: 13, design: .monospaced))
                .autocorrectionDisabled().disabled(document == nil)
                .padding(8).background(Color.paper, in: RoundedRectangle(cornerRadius: 10))
            if !warning.isEmpty { Text(warning).foregroundStyle(.red) }
            HStack {
                Text("保存会直接修改原文件，下次执行时生效。").foregroundStyle(.secondary)
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("保存脚本") {
                    do {
                        try document?.save(text)
                        dismiss()
                    } catch { warning = error.localizedDescription }
                }.keyboardShortcut("s").disabled(document == nil || document?.original == text)
            }.controlSize(.large)
        }.padding(24).frame(width: 630, height: 448)
        .onAppear {
            do {
                let loaded = try ScriptDocument(file)
                text = loaded.original
                document = loaded
            } catch { warning = error.localizedDescription }
        }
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
