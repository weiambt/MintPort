import Foundation

struct Project: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = ""
    var directory = ""
    var command = ""
    var port = ""
    var console = ""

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
    }
    func validate(in projects: [Project]) throws {
        guard !name.isEmpty else { throw Problem("请填写项目名称。") }
        guard !command.isEmpty else { throw Problem("请填写启动命令。") }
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
