import Foundation
import Darwin

struct Listener: Identifiable, Equatable {
    var pid: pid_t
    var process: String
    var port: String
    var id: String { "\(pid):\(port)" }
}

enum Status: Equatable {
    case stopped, pending(pid_t), running(pid_t), external(Listener), failed(Int), conflict, unknown, ready, completed
    var title: String {
        switch self {
        case .ready: "可执行"
        case .completed: "已完成"
        case .stopped: "已停止"
        case .pending: "等待端口"
        case .running: "运行中"
        case .external: "外部运行"
        case .failed: "启动异常"
        case .conflict: "端口冲突"
        case .unknown: "检测中"
        }
    }
    var pid: pid_t? {
        switch self {
        case .running(let pid), .pending(let pid): pid
        case .external(let service): service.pid
        default: nil
        }
    }
    var managed: Bool {
        switch self {
        case .running, .pending: true
        default: false
        }
    }
}

enum Action: String {
    case start = "启动", restart = "重启", stop = "关闭"
}

struct Snapshot {
    var status: [UUID: Status] = [:]
    var listeners: [Listener] = []
    var log = ""
}

actor Services {
    private let library: Library
    private let domain = "gui/\(getuid())"
    init(_ library: Library) { self.library = library }

    private func run(_ file: String, _ args: [String], allowEmpty: Bool = false) throws -> String {
        let task = Process(), pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: file)
        task.arguments = args
        task.standardOutput = pipe
        task.standardError = pipe
        task.standardInput = FileHandle.nullDevice
        try task.run()
        let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        task.waitUntilExit()
        if task.terminationStatus != 0 && !(allowEmpty && task.terminationStatus == 1 && text.isEmpty) {
            throw Problem(text.isEmpty ? "系统命令执行失败，退出码 \(task.terminationStatus)" : text)
        }
        return text
    }

    private func jobs() throws -> [String: (pid_t?, Int)] {
        let list = try run("/bin/launchctl", ["list"])
        var result: [String: (pid_t?, Int)] = [:]
        for line in list.split(separator: "\n") where line.contains("io.github.weiambt.MintPort.") {
            let row = line.split(separator: "\t")
            if row.count == 3 { result[String(row[2])] = (pid_t(row[0]), Int(row[1]) ?? 0) }
        }
        return result
    }

    private func listening() throws -> [Listener] {
        let raw = try run("/usr/sbin/lsof", ["-nP", "-a", "-u", String(getuid()), "-iTCP",
                                              "-sTCP:LISTEN", "-Fpcn"], allowEmpty: true)
        var pid: pid_t = 0, name = ""
        var unique: [String: Listener] = [:]
        for line in raw.split(separator: "\n") {
            let value = line.dropFirst()
            switch line.first {
            case "p": pid = pid_t(value) ?? 0
            case "c": name = String(value)
            case "n":
                guard pid > 1, let part = value.split(separator: ":").last,
                      let port = UInt16(part) else { continue }
                let item = Listener(pid: pid, process: name, port: String(port))
                unique[item.id] = item
            default: continue
            }
        }
        return unique.values.sorted { (Int($0.port) ?? 0) < (Int($1.port) ?? 0) }
    }

    func directory(_ listener: Listener) throws -> String {
        let lines = try run("/usr/sbin/lsof", ["-a", "-p", String(listener.pid), "-d", "cwd", "-Fn"])
        guard let path = lines.split(separator: "\n").first(where: { $0.hasPrefix("n/") }) else {
            throw Problem("无法获取进程目录，请手动选择。")
        }
        return String(path.dropFirst())
    }

    func snapshot(_ projects: [Project], selected: Project? = nil) throws -> Snapshot {
        let entries = try jobs()
        let ports = try listening()
        var snapshot = Snapshot(listeners: ports)
        for project in projects {
            let job = entries[project.label]
            let matches = ports.filter { $0.port == project.port }
            let status: Status
            if let pid = job?.0 {
                // launchd creates a separate process group for each project, including npm children.
                let ready = project.port.isEmpty || matches.contains { getpgid($0.pid) == pid }
                status = ready ? .running(pid) : .pending(pid)
            } else if matches.count > 1 { status = .conflict }
            else if let listener = matches.first { status = .external(listener) }
            else if let exit = job?.1, exit != 0 { status = .failed(exit) }
            else if !project.isService { status = job == nil ? .ready : .completed }
            else { status = .stopped }
            snapshot.status[project.id] = status
        }
        if let selected { snapshot.log = library.tail(selected) }
        return snapshot
    }

    private func unload(_ p: Project) throws {
        if try jobs()[p.label] != nil {
            _ = try run("/bin/launchctl", ["bootout", "\(domain)/\(p.label)"])
        }
        try? FileManager.default.removeItem(at: library.spec(p))
    }

    private func launch(_ p: Project) throws {
        try p.validate(in: [])
        try library.prepare()
        let log = library.log(p)
        let spec: [String: Any] = [
            "Label": p.label, "WorkingDirectory": p.path,
            "ProgramArguments": try p.arguments(),
            "EnvironmentVariables": ["PATH": Project.binPath, "LANG": "en_US.UTF-8", "NO_COLOR": "1"],
            "RunAtLoad": true, "KeepAlive": false, "ExitTimeOut": 5,
            "StandardOutPath": log.path, "StandardErrorPath": log.path
        ]
        try PropertyListSerialization.data(fromPropertyList: spec, format: .xml, options: 0)
            .write(to: library.spec(p), options: .atomic)
        try Data().write(to: log, options: .atomic)
        _ = try run("/bin/launchctl", ["bootstrap", domain, library.spec(p).path])
    }

    func perform(_ action: Action, project p: Project, confirmed: Listener? = nil) throws {
        guard p.mode != .terminal || action == .stop else { throw Problem("交互命令需要在终端中运行。") }
        if action != .stop { try p.validate(in: []) }
        let current = try snapshot([p]).status[p.id]!
        if let confirmed {
            guard action != .start, current == .external(confirmed),
                  confirmed.pid > 1, confirmed.pid != getpid(),
                  try URL(fileURLWithPath: directory(confirmed)).resolvingSymlinksInPath().path ==
                    URL(fileURLWithPath: p.path).resolvingSymlinksInPath().path
            else { throw Problem("外部进程或目录不匹配，未发送停止信号。请在原终端关闭服务。") }
            guard kill(confirmed.pid, SIGTERM) == 0 else { throw Problem("无法请求外部服务退出。") }
        } else if action == .start {
            guard current.pid == nil && current != .conflict else { throw Problem("项目已运行或端口被占用。") }
        } else {
            guard current.managed else { throw Problem("进程状态已变化，请刷新后重试。") }
        }
        try unload(p)
        if action != .start {
            for _ in 0..<40 {
                let groupPresent = current.managed && current.pid.map { kill(-$0, 0) == 0 } == true
                let portPresent = try !p.port.isEmpty && listening().contains { $0.port == p.port }
                if !groupPresent && !portPresent { break }
                usleep(100_000)
            }
            if current.managed, let pid = current.pid, kill(-pid, 0) == 0 {
                throw Problem("旧进程组仍在退出，请稍后重试。")
            }
        }
        if !p.port.isEmpty, try listening().contains(where: { $0.port == p.port }) {
            throw Problem("端口 \(p.port) 仍在使用，未启动新进程。")
        }
        if action != .stop { try launch(p) }
    }

    func forget(_ p: Project) throws {
        guard try snapshot([p]).status[p.id]?.managed != true else {
            throw Problem("请先关闭由 MintPort 启动的项目。")
        }
        try unload(p)
        try? FileManager.default.removeItem(at: library.log(p))
    }
}
