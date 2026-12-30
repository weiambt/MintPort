import SwiftUI

struct Editor: View {
    @ObservedObject var model: Model
    @State var project: Project
    @Environment(\.dismiss) private var dismiss
    @State private var warning = ""
    @State private var scriptEditor = false
    @State private var shortcut: RunMode = .task
    @State private var creatingGroup = false
    @State private var newGroupName = ""
    @State private var pendingGroup: String?
    private var fileMode: Bool { project.script != nil }
    private var mode: RunMode { project.mode ?? .service }
    private var isNew: Bool { !model.projects.contains { $0.id == project.id } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "添加命令" : "编辑启动配置").font(.title2.bold())
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
                GridRow {
                    Text("运行方式")
                    Picker("运行方式", selection: Binding(get: { project.isService }, set: { service in
                        if !project.isService { shortcut = mode }
                        project.mode = service ? nil : shortcut
                    })) {
                        Text("本地服务").tag(true)
                        Text("快捷指令").tag(false)
                    }.pickerStyle(.segmented).labelsHidden().disabled(model.status(project).managed)
                }
                if !project.isService {
                    GridRow {
                        Text("执行类型")
                        Picker("执行类型", selection: Binding(get: { mode }, set: { project.mode = $0 })) {
                            Text("交互式终端").tag(RunMode.terminal)
                            Text("后台").tag(RunMode.task)
                        }.pickerStyle(.segmented).labelsHidden().disabled(model.status(project).managed)
                    }
                }
                GridRow {
                    Text("所属项目")
                    HStack {
                        Picker("所属项目", selection: Binding(get: { project.groupName }, set: selectGroup)) {
                            if project.groupName.isEmpty { Text("请选择项目").tag("") }
                            ForEach(groups, id: \.self) { key in
                                Text(model.projects.first { $0.groupName == key }?.groupTitle ?? key).tag(key)
                            }
                        }.pickerStyle(.menu).labelsHidden().frame(maxWidth: .infinity)
                        Button("新建项目…") { newGroupName = ""; creatingGroup = true }
                    }
                }
                GridRow {
                    Text("显示别名")
                    TextField("例如后端服务", text: Binding(get: { project.alias ?? project.name }, set: { project.alias = $0 }))
                }
                GridRow {
                    Text("工作目录")
                    HStack {
                        Picker("工作目录", selection: $project.directory) {
                            if project.directory.isEmpty { Text("请选择工作目录").tag("") }
                            ForEach(directories, id: \.self) { path in
                                Text((path as NSString).abbreviatingWithTildeInPath).lineLimit(1).truncationMode(.middle).tag(path)
                            }
                        }.pickerStyle(.menu).labelsHidden().frame(maxWidth: .infinity).help(project.path)
                        Button("浏览目录…") { choose(folder: true) }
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
                        if fileMode && project.script?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false {
                            throw Problem("请选择或新建 Shell 脚本。")
                        }
                        try model.save(project)
                    } catch { warning = error.localizedDescription }
                }.keyboardShortcut(.defaultAction)
            }.controlSize(.large)
        }.padding(24).frame(width: 598)
            .alert("新建项目", isPresented: $creatingGroup) {
                TextField("项目名称", text: $newGroupName)
                Button("取消", role: .cancel) {}
                Button("创建") {
                    guard canCreateGroup else { return }
                    pendingGroup = trimmedName
                    selectGroup(trimmedName)
                }.disabled(!canCreateGroup)
            } message: { Text("保存这条命令后，项目会出现在侧边栏。") }
            .sheet(isPresented: $scriptEditor) { if let url = project.scriptURL { ScriptEditor(file: url) } }
    }

    private var groups: [String] {
        var names = model.groupNames
        for name in [pendingGroup, project.groupName].compactMap({ $0 }) where !name.isEmpty && !names.contains(name) {
            names.append(name)
        }
        return names
    }
    private var trimmedName: String { newGroupName.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canCreateGroup: Bool {
        !trimmedName.isEmpty && !groups.contains(trimmedName) && !model.projects.contains { $0.groupTitle == trimmedName }
    }
    private func selectGroup(_ name: String) {
        project.group = name
        if project.directory.isEmpty, let member = model.projects.first(where: { $0.groupName == name }) {
            project.directory = member.directory
        }
    }
    private var directories: [String] {
        var seen = Set<String>()
        return (model.projects.map(\.directory) + ["~", project.directory]).filter {
            !$0.isEmpty && seen.insert(($0 as NSString).expandingTildeInPath).inserted
        }.map { ($0 as NSString).expandingTildeInPath == project.path ? project.directory : $0 }
    }

    var explanation: String {
        switch mode {
        case .service: "请使用可信的前台命令。修改后，下次启动生效。"
        case .task: "在后台执行一次，完成后可查看日志和退出状态。"
        case .terminal: "在 \(model.terminalName) 中运行，适合 Codex CLI 等需要交互的命令。"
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
        } else { useFile(url) }
    }
    func useFile(_ url: URL) {
        project.script = url.path
        if project.directory.isEmpty { project.directory = url.deletingLastPathComponent().path }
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
            Button { model.openFile(file, with: NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.TextEdit")) } label: {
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
