import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SidebarItem: Hashable {
    let group: String
    var command: UUID? = nil
}

@MainActor final class Model: ObservableObject {
    @Published var projects: [Project] = []
    @Published var selection: UUID?
    @Published var snapshot = Snapshot()
    @Published var edit: Project?
    @Published var discovering = false
    @Published var busy: [UUID: Action] = [:]
    @Published var error: String?
    @Published var storageError: String?
    @Published var query = ""
    @Published var showServices = true
    @Published var collapsed = Set<String>()
    private var lastSelection: [Bool: UUID] = [:]
    private var imported: Project?
    let library: Library
    let services: Services
    // Ask Launch Services on each use. A script editor may own .sh without running executables.
    static func defaultTerminal(
        executableApps: [URL] = NSWorkspace.shared.urlsForApplications(toOpen: .unixExecutable),
        handler: (UTType) -> URL? = { NSWorkspace.shared.urlForApplication(toOpen: $0) }
    ) -> URL? {
        if let app = handler(.shellScript), executableApps.contains(app) { return app }
        guard let command = UTType(filenameExtension: "command"),
              let app = handler(command), executableApps.contains(app) else { return nil }
        return app
    }
    var terminalName: String {
        guard let app = Self.defaultTerminal() else { return "默认终端" }
        return FileManager.default.displayName(atPath: app.path)
    }
    var selected: Project? { projects.first { $0.id == selection && $0.isService == showServices } }
    var groupNames: [String] { Self.groupNames(in: projects) }
    private static func groupNames(in items: [Project]) -> [String] {
        var seen = Set<String>()
        return items.map(\.groupName).filter { seen.insert($0).inserted }
    }
    var filtered: [Project] {
        projects.filter { p in
            p.isService == showServices && (query.isEmpty ||
                [p.groupTitle, p.groupName, p.title, p.name, p.port].contains { $0.localizedCaseInsensitiveContains(query) })
        }
    }
    var available: [Listener] {
        let used = Set(projects.map(\.port))
        return snapshot.listeners.filter { !used.contains($0.port) }
    }

    init(library: Library = .local) {
        self.library = library
        services = Services(library)
        do {
            projects = try library.read()
            showServices = projects.first?.isService ?? true
            selection = projects.first?.id
        } catch {
            storageError = "无法读取项目列表，原配置已保留。\n" + error.localizedDescription
        }
    }

    func status(_ project: Project) -> Status { snapshot.status[project.id] ?? .unknown }
    func refresh() async {
        do {
            let latest = try library.read()
            if latest != projects {
                projects = latest
                if selected == nil { selection = latest.first { $0.isService == showServices }?.id }
            }
            if storageError != nil { storageError = nil }
            let id = selection
            let next = try await services.snapshot(latest, selected: selected)
            if selection == id && projects == latest { snapshot = next }
        } catch {
            if self.error == nil { self.error = error.localizedDescription }
        }
    }
    func select(_ id: UUID?) {
        if let p = projects.first(where: { $0.id == id }) {
            showServices = p.isService
            lastSelection[showServices] = p.id
            collapsed.remove(p.groupName)
        }
        selection = id
        snapshot.log = ""
        Task { await refresh() }
    }
    func switchCategory(_ services: Bool) {
        if let selection { lastSelection[showServices] = selection }
        showServices = services
        query = ""
        select(filtered.first { $0.id == lastSelection[services] }?.id ?? filtered.first?.id)
    }

    func add(to p: Project? = nil) {
        edit = Project(directory: p?.directory ?? "", group: p?.groupName,
                       groupAlias: p?.groupAlias, mode: showServices ? nil : .task)
    }

    func renameGroup(_ key: String, alias: String) throws {
        let value = alias.trimmingCharacters(in: .whitespacesAndNewlines)
        projects = try library.update { latest in
            for index in latest.indices where latest[index].groupName == key {
                latest[index].groupAlias = value.isEmpty ? nil : value
            }
        }
    }

    func reorder(_ source: SidebarItem, relativeTo target: SidebarItem, after: Bool) throws {
        guard source != target else { return }
        projects = try library.update { latest in
            let stale = Problem("项目列表已变化，请重新拖动。")
            if let id = source.command {
                // Only replace the slots for this group and category. Other groups may be interleaved.
                let slots = latest.indices.filter {
                    latest[$0].groupName == source.group && latest[$0].isService == showServices
                }
                var rows = slots.map { latest[$0] }
                guard source.group == target.group, let destination = target.command,
                      let from = rows.firstIndex(where: { $0.id == id }),
                      let to = rows.firstIndex(where: { $0.id == destination }) else { throw stale }
                rows.move(fromOffsets: IndexSet(integer: from), toOffset: after ? to + 1 : to)
                for (index, row) in zip(slots, rows) { latest[index] = row }
            } else {
                var order = Self.groupNames(in: latest)
                guard target.command == nil, let from = order.firstIndex(of: source.group),
                      let to = order.firstIndex(of: target.group) else { throw stale }
                let offset = after ? to + 1 : to
                guard offset != from && offset != from + 1 else { return }
                order.move(fromOffsets: IndexSet(integer: from), toOffset: offset)
                let groups = Dictionary(grouping: latest, by: \.groupName)
                latest = order.flatMap { groups[$0] ?? [] }
            }
        }
    }

    func save(_ project: Project) throws {
        guard storageError == nil else { throw Problem("请先恢复配置文件。") }
        var item = project
        item.trim()
        if !item.isService { item.port = ""; item.console = "" }
        let original = edit?.id == item.id ? edit : projects.first { $0.id == item.id }
        if let original, original.mode != item.mode && status(item).managed {
            throw Problem("请先停止运行中的命令，再切换执行方式。")
        }
        projects = try library.update { latest in
            if item.name.isEmpty {
                guard let group = item.group else { throw Problem("请选择或新建所属项目。") }
                let base = item.alias ?? item.scriptURL?.deletingPathExtension().lastPathComponent ?? group
                item.name = base
                var number = 2
                while item.hasNameConflict(in: latest) {
                    item.name = "\(base) \(number)"
                    number += 1
                }
            }
            item.groupAlias = latest.first { $0.groupName == item.groupName }?.groupAlias
            try item.validate(in: latest)
            if let index = latest.firstIndex(where: { $0.id == item.id }) {
                guard latest[index] == original else { throw Problem("项目配置已变更，请重新打开编辑窗口。") }
                latest[index] = item
            } else { latest.append(item) }
        }
        edit = nil
        query = ""
        select(item.id)
    }
    func updateCommand(_ command: String, for original: Project) throws {
        projects = try library.update { latest in
            guard original.script == nil, let index = latest.firstIndex(of: original) else {
                throw Problem("配置已变更，请取消后重新编辑。")
            }
            latest[index].command = command.trimmingCharacters(in: .whitespacesAndNewlines)
            try latest[index].validate(in: latest)
        }
    }
    func remove(_ p: Project) {
        guard confirm("移除“\(p.title)”？", "仅移除此命令和日志。保留脚本文件、项目目录和其他命令，外部进程会继续运行。", "移除") else { return }
        Task {
            do {
                try await services.forget(p)
                projects = try library.update { latest in
                    latest.removeAll { $0.id == p.id }
                }
                if selection == p.id { select(filtered.first?.id) }
            } catch { self.error = error.localizedDescription }
        }
    }
    private func confirm(_ title: String, _ message: String, _ verb: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "取消")
        alert.addButton(withTitle: verb).hasDestructiveAction = true
        return alert.runModal() == .alertSecondButtonReturn
    }
    func perform(_ action: Action, _ p: Project) {
        guard busy[p.id] == nil else { return }
        if p.mode == .terminal && action == .start {
            openTerminal(p, runCommand: true)
            return
        }
        var external: Listener?
        if case .external(let item) = status(p) {
            let warning = "端口 \(item.port) 由 \(item.process)（PID \(item.pid)）监听。确认这是你的项目后再继续。启动岛会核对工作目录并请求这个进程退出。"
                + (action == .restart ? "随后使用保存的启动命令重新运行。" : "")
            guard confirm("确定要\(action.rawValue)外部服务？", warning, action.rawValue) else { return }
            external = item
        }
        busy[p.id] = action
        Task {
            defer { busy[p.id] = nil }
            do {
                try await services.perform(action, project: p, confirmed: external)
            } catch { self.error = error.localizedDescription }
            await refresh()
        }
    }
    func open(_ url: URL) {
        if !NSWorkspace.shared.open(url) { error = "未找到可以打开这个地址的应用。" }
    }
    func openTerminal(_ project: Project, runCommand: Bool = false) {
        do {
            let directory = URL(fileURLWithPath: project.path, isDirectory: true)
            guard (try? directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
                throw Problem("工作目录不存在，请先编辑配置。")
            }
            guard let terminal = Self.defaultTerminal() else {
                throw Problem("未找到可执行脚本的默认终端。请在访达的「显示简介」中为 .sh 或 .command 文件选择终端应用，并点「全部更改」。")
            }
            guard runCommand else {
                openFile(directory, with: terminal)
                return
            }
            if Bundle(url: terminal)?.bundleIdentifier == "com.mitchellh.ghostty" {
                try project.validate(in: [])
                // Ghostty only consumes -e arguments when launching a new instance.
                let config = NSWorkspace.OpenConfiguration()
                config.createsNewApplicationInstance = true
                let path = Project.binPath + ":" + (ProcessInfo.processInfo.environment["PATH"] ?? "")
                config.arguments = ["--working-directory=" + project.path, "--window-save-state=never",
                                    "--quit-after-last-window-closed=true", "-e", "/usr/bin/env", "PATH=" + path]
                    + (try project.arguments())
                NSWorkspace.shared.openApplication(at: terminal, configuration: config) { _, error in
                    if let error { Task { @MainActor in self.error = error.localizedDescription } }
                }
            } else {
                let launcher = try project.terminalLauncher(in: library.root)
                openFile(launcher, with: terminal) { try? FileManager.default.removeItem(at: launcher) }
            }
        } catch { self.error = error.localizedDescription }
    }
    func openFile(_ file: URL, with app: URL?, onFailure: @escaping () -> Void = {}) {
        guard let app else {
            onFailure()
            error = "找不到所需的系统应用。"
            return
        }
        NSWorkspace.shared.open([file], withApplicationAt: app, configuration: .init()) { _, error in
            if let error {
                Task { @MainActor in onFailure(); self.error = error.localizedDescription }
            }
        }
    }
    func importService(_ item: Listener) async {
        let folder = try? await services.directory(item)
        let title = folder.map { URL(fileURLWithPath: $0).lastPathComponent } ?? item.process
        imported = Project(name: title, directory: folder ?? "", port: item.port, console: "http://localhost:\(item.port)/")
        discovering = false
    }
    func finishDiscovery() {
        if let imported {
            edit = imported
            self.imported = nil
        }
    }
}
