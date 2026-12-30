import Foundation

enum RunMode: String, Codable { case service, task, terminal }

struct Project: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = ""
    var directory = ""
    var command = ""
    var port = ""
    var console = ""
    // Optional fields keep existing configurations and launchd job IDs intact.
    var group: String?
    var groupAlias: String?
    var alias: String?
    var mode: RunMode?
    var script: String?

    var isService: Bool { mode == nil || mode == .service }
    var groupName: String { group ?? name }
    var groupTitle: String { groupAlias ?? groupName }
    var title: String { alias ?? name }
    var scriptURL: URL? {
        guard let script, !script.isEmpty else { return nil }
        return URL(fileURLWithPath: (script as NSString).expandingTildeInPath,
                   relativeTo: URL(fileURLWithPath: path, isDirectory: true)).standardizedFileURL
    }

    static func preset(terminal: Bool) -> Project {
        Project(name: terminal ? "Codex 新建对话" : "打开文本编辑", directory: "~",
                command: terminal ? "codex" : "open -a TextEdit",
                group: "常用工具", mode: terminal ? .terminal : .task)
    }

    static var resumeCodex: Project {
        Project(name: "Codex 继续对话", directory: "~", command: "codex resume --all",
                group: "常用工具", mode: .terminal)
    }

    static let codex = Project(name: "Codex Lens", directory: "~/.codex-lens",
                               command: "npx codex-lens-dashboard", port: "3000",
                               console: "http://localhost:3000/")
    var label: String { "io.github.weiambt.MintPort." + id.uuidString }
    var path: String { (directory as NSString).expandingTildeInPath }
    var link: URL? {
        guard let url = URL(string: console, encodingInvalidCharacters: true),
              ["http","https"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
              !host.contains("%"), !host.contains(" "), url.port.map({ (1...65535).contains($0) }) ?? true
        else { return nil }
        return url
    }

    mutating func trim() {
        for key in [\Self.name, \.directory, \.command, \.port, \.console] {
            self[keyPath: key] = self[keyPath: key].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        for key in [\Self.group, \.groupAlias, \.alias, \.script] {
            let text = self[keyPath: key]?.trimmingCharacters(in: .whitespacesAndNewlines)
            self[keyPath: key] = text == "" ? nil : text
        }
        if mode == .service { mode = nil }
        if script != nil { command = "" }
    }
    func hasNameConflict(in projects: [Project]) -> Bool {
        projects.contains {
            $0.id != id && $0.name == name && URL(fileURLWithPath: $0.path).resolvingSymlinksInPath().path ==
                URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        }
    }
    func validate(in projects: [Project]) throws {
        guard !name.isEmpty else { throw Problem("请填写名称。") }
        guard !hasNameConflict(in: projects) else { throw Problem("这个目录已有同名命令，请选择其他目录。") }
        if let file = scriptURL {
            guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
                  FileManager.default.isReadableFile(atPath: file.path) else { throw Problem("脚本不存在或不可读。") }
            _ = try arguments()
        } else if command.isEmpty || command.contains(where: { $0.isNewline }) {
            throw Problem("请填写一行命令，多行内容请使用 Shell 脚本。")
        }
        if !isService && !port.isEmpty { throw Problem("一次性命令无需监听端口。") }
        var folder: ObjCBool = false
        guard path.hasPrefix("/"), FileManager.default.fileExists(atPath: path, isDirectory: &folder),
              folder.boolValue else { throw Problem("请选择存在的工作目录。") }
        if !port.isEmpty {
            guard let n = Int(port), (1...65535).contains(n), String(n) == port
            else { throw Problem("监听端口须为 1 至 65535 的整数。") }
            guard !projects.contains(where: { $0.id != id && $0.port == port })
            else { throw Problem("这个端口已经配置给其他项目。") }
        }
        if !console.isEmpty && link == nil {
            throw Problem("请输入完整的 http:// 或 https:// 地址，不要在链接中包含用户名或密码。")
        }
    }

    // Pass the file as an argument, never as interpolated shell source.
    func arguments() throws -> [String] {
        guard let url = scriptURL else { return ["/bin/zsh", "-lc", command] }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let first = String(decoding: try file.read(upToCount: 512) ?? Data(), as: UTF8.self)
            .prefix { !$0.isNewline }
        var flags = [String]()
        var shell = url.pathExtension == "bash" ? "bash" : "zsh"
        if first.hasPrefix("#!") {
            var words = first.dropFirst(2).split(whereSeparator: { $0.isWhitespace })
            if words.first == "/usr/bin/env" { words.removeFirst() }
            guard let path = words.first, let name = path.split(separator: "/").last,
                  ["sh","bash","zsh"].contains(name) else { throw Problem("仅支持 sh、bash 或 zsh 脚本。") }
            shell = String(name)
            flags = words.dropFirst().map(String.init)
            guard flags.allSatisfy({ $0.first == "-" && $0.dropFirst().allSatisfy("euxf".contains) }) else {
                throw Problem("不支持此脚本头的 Shell 参数，请在单行命令中指定解释器和参数。")
            }
        }
        return ["/bin/" + shell] + flags + [url.path]
    }

    static var binPath: String { NSHomeDirectory() + "/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin" }

    func terminalLauncher(in folder: URL) throws -> URL {
        try validate(in: [])
        func quote(_ text: String) -> String {
            "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
        }
        let url = folder.appendingPathComponent(UUID().uuidString + ".command")
        let content = """
        #!/bin/zsh
        /bin/rm -f -- "$0"
        export PATH=\(quote(Self.binPath)):"$PATH"
        cd -- \(quote(path)) || exit 1
        exec \(try arguments().map(quote).joined(separator: " "))

        """
        try Data(content.utf8).write(to: url, options: .withoutOverwriting)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        return url
    }
}

struct ScriptDocument {
    let file: URL
    let original: String

    init(_ url: URL) throws {
        file = url.resolvingSymlinksInPath()
        let info = try file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard info.isRegularFile == true, (info.fileSize ?? 0) < 2_000_000 else {
            throw Problem("请使用外部编辑器打开此文件。")
        }
        original = try String(contentsOf: file, encoding: .utf8)
    }

    func save(_ text: String) throws {
        guard try String(contentsOf: file, encoding: .utf8) == original else {
            throw Problem("脚本已在其他地方修改，请重新打开后再编辑。")
        }
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        try text.write(to: file, atomically: true, encoding: .utf8)
        if let permissions = attributes[.posixPermissions] as? Int {
            try FileManager.default.setAttributes([.posixPermissions: permissions & 0o777], ofItemAtPath: file.path)
        }
    }
}

struct Problem: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

struct Library {
    static let local = Library(root: FileManager.default.urls(for: .applicationSupportDirectory,
                                                             in: .userDomainMask)[0].appendingPathComponent("MintPort"))
    let root: URL
    var file: URL { root.appendingPathComponent("projects.json") }
    func log(_ p: Project) -> URL { root.appendingPathComponent("\(p.id).log") }
    func spec(_ p: Project) -> URL { root.appendingPathComponent("\(p.label).plist") }

    func prepare() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
    }
    func read() throws -> [Project] {
        if !FileManager.default.fileExists(atPath: file.path) { return try update { _ in } }
        return try JSONDecoder().decode([Project].self, from: Data(contentsOf: file))
    }

    // A separate lock survives atomic replacement of projects.json by either client.
    func update(_ change: (inout [Project]) throws -> Void) throws -> [Project] {
        try prepare()
        let lock = open(root.appendingPathComponent("projects.lock").path,
                        O_CREAT | O_RDWR | O_EXLOCK | O_CLOEXEC, 0o600)
        guard lock >= 0 else { throw Problem("无法锁定项目配置。") }
        defer { close(lock) }
        let exists = FileManager.default.fileExists(atPath: file.path)
        let previous: [Project] = exists ? try JSONDecoder().decode([Project].self, from: Data(contentsOf: file)) :
            (FileManager.default.fileExists(atPath: Project.codex.path + "/.codex-lens-version") ? [Project.codex] : [])
        var next = previous
        try change(&next)
        if !exists || next != previous { try save(next) }
        return next
    }
    func save(_ projects: [Project]) throws {
        try prepare()
        try JSONEncoder().encode(projects).write(to: file, options: .atomic)
    }
    func tail(_ p: Project) -> String {
        guard let handle = try? FileHandle(forReadingFrom: log(p)) else { return "" }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        try? handle.seek(toOffset: size > 16384 ? size - 16384 : 0)
        let data = (try? handle.read(upToCount: 16384)) ?? Data()
        return String(decoding: data, as: UTF8.self)
            .replacingOccurrences(of: "\u{1B}\\[[0-?]*[ -/]*[@-~]", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
