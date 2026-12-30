import SwiftUI

struct Detail: View {
    @ObservedObject var model: Model
    let project: Project
    @State private var editing: Project?
    @State private var draft = ""
    @FocusState private var commandFocused: Bool
    var status: Status { model.status(project) }
    var busy: Action? { model.busy[project.id] }
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 16) {
                ConsoleMark(project: project, size: 60, model: model)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        Text(project.title).help(project.name).font(.system(size: 26, weight: .bold)).lineLimit(1)
                        HStack(spacing: 6) {
                            Circle().fill(status.tint).frame(width: 7, height: 7)
                            Text(busy.map { $0.rawValue + "中" } ?? (project.mode == .terminal ? "交互式终端" : status.title))
                                .font(.system(size: 12, weight: .medium))
                        }.foregroundStyle(status.tint).padding(.horizontal, 10).padding(.vertical, 5)
                            .background(status.tint.opacity(0.10), in: Capsule()).fixedSize()
                    }
                    if let url = project.link {
                        Button { model.open(url) } label: {
                            HStack(spacing: 4) {
                                Text(project.console).lineLimit(1).truncationMode(.middle)
                                Image(systemName: "arrow.up.right").font(.caption.bold())
                            }.foregroundStyle(Color.mintInk)
                        }.buttonStyle(.plain).help("打开控制台 · " + project.console)
                    } else if !project.isService || project.alias != nil {
                        Text(project.groupTitle).lineLimit(1).foregroundStyle(Color.muted)
                    } else {
                        Button("添加控制台链接") { model.edit = project }
                            .buttonStyle(.plain).foregroundStyle(Color.mintInk)
                    }
                }
                Spacer(minLength: 0)
                if let pid = status.pid {
                    Text("PID \(String(pid))").font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Color.muted).fixedSize()
                }
            }
            HStack(spacing: 10) {
                if project.isService {
                    if status.pid != nil, let url = project.link {
                        Button { model.open(url) } label: { Label("打开控制台", systemImage: "globe") }
                            .buttonStyle(ActionStyle(primary: true))
                    } else if status.pid == nil {
                        Button { model.perform(.start, project) } label: { Label("启动", systemImage: "play.fill") }
                            .buttonStyle(ActionStyle(primary: true)).disabled(status == .conflict || status == .unknown)
                    }
                    Button { model.perform(.restart, project) } label: { Label("重启", systemImage: "arrow.clockwise") }
                        .buttonStyle(ActionStyle()).disabled(status.pid == nil)
                    Button { model.perform(.stop, project) } label: { Label("关闭", systemImage: "stop.fill") }
                        .buttonStyle(ActionStyle(destructive: true)).disabled(status.pid == nil)
                } else if status.managed {
                    Button { model.perform(.stop, project) } label: { Label("中止执行", systemImage: "stop.fill") }
                        .buttonStyle(ActionStyle(destructive: true))
                } else {
                    Button { model.perform(.start, project) } label: {
                        Label(project.mode == .terminal ? "在 \(model.terminalName) 中运行" : "后台运行", systemImage: "play.fill")
                    }.buttonStyle(ActionStyle(primary: true))
                }
                Spacer()
                Button { Task { await model.refresh() } } label: {
                    Image(systemName: "arrow.triangle.2.circlepath").frame(width: 28, height: 28)
                }.buttonStyle(.plain).help("刷新状态 (⌘R)").accessibilityLabel("刷新状态").keyboardShortcut("r")
                Menu {
                    Button("在访达中显示") { model.open(URL(fileURLWithPath: project.path)) }
                    Button("移除命令", role: .destructive) { model.remove(project) }.disabled(status.managed)
                } label: { Image(systemName: "ellipsis.circle").font(.system(size: 16)) }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("更多操作")
            }.disabled(busy != nil)
            if let note = status.note {
                Label(note, systemImage: "info.circle").font(.system(size: 12))
                    .foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 10) {
                HStack {
                    Text("启动配置").font(.system(size: 16, weight: .semibold))
                    Spacer()
                    Button { model.edit = project } label: {
                        Label("编辑配置", systemImage: "slider.horizontal.3").foregroundStyle(Color.mintInk)
                    }.buttonStyle(.plain).keyboardShortcut("e").disabled(busy != nil || editing != nil)
                }.frame(height: 24)
                VStack(spacing: 0) {
                    config("folder", "工作目录", project.directory, open: true)
                    Divider()
                    if let file = project.scriptURL {
                        HStack {
                            config("doc.text", "Shell 脚本", project.script ?? "")
                            ScriptButtons(file: file, model: model)
                        }
                    } else {
                        commandRow
                    }
                    Divider()
                    if project.isService {
                        config("network", "监听端口", project.port.isEmpty ? "仅监测进程" : project.port)
                    } else {
                        config("bolt", "执行类型", project.mode == .terminal ? "交互式终端 · \(model.terminalName)" : "后台")
                    }
                }.padding(.horizontal, 16)
                    .background(Color.primary.opacity(0.028), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.fine, lineWidth: 1))
            }
            if project.mode == .terminal {
                Label("在 \(model.terminalName) 中交互和结束会话。", systemImage: "terminal")
                    .foregroundStyle(Color.muted)
                Spacer()
            } else {
              VStack(spacing: 10) {
                HStack {
                    Text("运行日志").font(.system(size: 16, weight: .semibold))
                    Spacer()
                    Button { model.open(model.library.log(project)) } label: {
                        Label("打开日志", systemImage: "doc.plaintext")
                    }.buttonStyle(.plain).foregroundStyle(Color.mintInk)
                        .disabled(!FileManager.default.fileExists(atPath: model.library.log(project).path))
                }.frame(height: 24)
                logs
              }
            }
        }.padding(.horizontal, 32).padding(.top, 48).padding(.bottom, 28)
    }
    var commandRow: some View {
        HStack(spacing: 8) {
            Button { model.openTerminal(project) } label: {
                Image(systemName: "terminal").font(.system(size: 15, weight: .medium))
                    .frame(width: 28, height: 32).contentShape(Rectangle())
            }.buttonStyle(.plain).foregroundStyle(Color.mintInk).padding(.horizontal, -4)
                .help("用 \(model.terminalName) 打开工作目录，不执行命令").accessibilityLabel("在终端中打开工作目录")
            Text("单行命令").foregroundStyle(Color.muted).frame(width: 78, alignment: .leading)
            if let original = editing {
                TextField("输入一行命令", text: $draft)
                    .textFieldStyle(.roundedBorder).font(.system(size: 13, design: .monospaced))
                    .focused($commandFocused)
                    .task {
                        await Task.yield()
                        commandFocused = true
                    }
                    .onSubmit { saveCommand(original) }
                    .onExitCommand { editing = nil }
                Button("取消") { editing = nil }.keyboardShortcut(.cancelAction)
                Button("保存") { saveCommand(original) }
                    .buttonStyle(.borderedProminent).disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } else {
                Text(project.command).font(.system(size: 13, design: .monospaced))
                    .textSelection(.enabled).lineLimit(1).truncationMode(.middle).help(project.command)
                Spacer(minLength: 0)
                Button("编辑") {
                    draft = project.command
                    editing = project
                }.buttonStyle(.plain).foregroundStyle(Color.mintInk).fixedSize().accessibilityLabel("编辑单行命令")
            }
        }.frame(height: 44)
    }
    private func saveCommand(_ original: Project) {
        do {
            try model.updateCommand(draft, for: original)
            editing = nil
        } catch { model.error = error.localizedDescription }
    }
    func config(_ icon: String, _ title: String, _ value: String, open: Bool = false) -> some View {
        HStack(spacing: 8) {
            if open {
                Button { model.open(URL(fileURLWithPath: project.path)) } label: {
                    Image(systemName: "folder.fill").frame(width: 20, height: 28)
                }.buttonStyle(.plain).foregroundStyle(Color.mintInk).help("在访达中打开工作目录").accessibilityLabel("打开工作目录")
            } else {
                Image(systemName: icon).frame(width: 20).foregroundStyle(Color.muted)
            }
            Text(title).foregroundStyle(Color.muted).frame(width: 78, alignment: .leading)
            Text(value).font(.system(size: 13, design: .monospaced)).textSelection(.enabled)
                .lineLimit(1).truncationMode(.middle).help(value)
            Spacer(minLength: 0)
            if open {
                Button { model.open(URL(fileURLWithPath: project.path)) } label: {
                    Text("在访达中打开")
                }.buttonStyle(.plain).foregroundStyle(Color.mintInk).fixedSize()
            }
        }.frame(height: 44)
    }
    @ViewBuilder var logs: some View {
        let output = model.snapshot.log
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.04))
            if output.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "terminal")
                    Text(status.pid == nil ? "启动后，命令输出会显示在这里。" :
                            status.managed ? "等待命令输出…" : "外部服务的日志保留在原终端。")
                }.foregroundStyle(Color.muted).padding(16)
            } else {
                ScrollViewReader { scroll in
                    ScrollView {
                        Text(output).font(.system(size: 12, design: .monospaced)).lineSpacing(5)
                            .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                        Color.clear.frame(height: 1).id("end")
                    }.clipShape(RoundedRectangle(cornerRadius: 14))
                        .onChange(of: output, initial: true) { scroll.scrollTo("end", anchor: .bottom) }
                }
            }
        }.frame(minHeight: 100)
    }
}
