import AppKit
import SwiftUI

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
    private var imported: Project?
    let library: Library
    let services: Services
    var selected: Project? { projects.first { $0.id == selection } }
    var filtered: [Project] {
        query.isEmpty ? projects : projects.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.port.contains(query)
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
                if selected == nil { selection = latest.first?.id }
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
        selection = id
        snapshot.log = ""
        Task { await refresh() }
    }
    func save(_ project: Project) throws {
        guard storageError == nil else { throw Problem("请先恢复配置文件。") }
        var item = project
        item.trim()
        let original = edit?.id == item.id ? edit : projects.first { $0.id == item.id }
        projects = try library.update { latest in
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
    func remove(_ p: Project) {
        guard confirm("移除“\(p.name)”？", "将移除启动配置和运行日志。保留项目目录及其中的文件，外部进程会继续运行。", "移除") else { return }
        Task {
            do {
                try await services.forget(p)
                projects = try library.update { latest in
                    latest.removeAll { $0.id == p.id }
                }
                select(projects.first?.id)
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
        var external: Listener?
        if case .external(let item) = status(p) {
            let warning = "端口 \(item.port) 由 \(item.process)（PID \(item.pid)）监听。确认这是你的项目后再继续。MintPort 会核对工作目录并请求这个进程退出。"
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
