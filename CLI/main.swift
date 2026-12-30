import Foundation

let usage = """
mintport register --command 'npm run dev' [--name 名称] [--dir 目录] [--port 5173] [--url 地址] [--update]
mintport register --project 项目 --name 名称 [--alias 别名] --script ./start.sh [--type service|task|terminal]
mintport list

仅登记配置，不执行启动命令。默认使用当前目录及其文件夹名。
指定端口时，控制台默认为 http://localhost:端口/，传 --url '' 禁用。
同一目录和名称重复注册会复用原项目。修改已有配置需 --update，省略的端口或链接保留。
"""

struct Summary: Encodable {
    let id: UUID
    let name: String
    let port: String
    let directory: String
    let status: String?
    let project: String
    let alias: String?
    let type: String
    init(_ project: Project, status: String? = nil) {
        id = project.id
        name = project.name
        port = project.port
        directory = project.directory
        self.project = project.groupName
        alias = project.alias
        type = (project.mode ?? .service).rawValue
        self.status = status
    }
}

func register(_ args: ArraySlice<String>, in library: Library) throws -> Summary {
    var options = [String: String]()
    var update = false
    var tokens = args.makeIterator()
    while let key = tokens.next() {
        if key == "--update" { update = true; continue }
        guard ["--name","--dir","--command","--port","--url","--project","--alias","--type","--script"].contains(key),
              options[key] == nil, let value = tokens.next(), !value.hasPrefix("--") else {
            throw Problem("参数未知、重复或缺少值。请查看 mintport --help。")
        }
        options[key] = value
    }
    guard (options["--command"] != nil) != (options["--script"] != nil) else {
        throw Problem("请在 --command 与 --script 中选择一种。")
    }
    guard let mode = RunMode(rawValue: options["--type"] ?? "service") else {
        throw Problem("--type 支持 service、task、terminal。")
    }
    let path = options["--dir"] ?? FileManager.default.currentDirectoryPath
    let directory = URL(fileURLWithPath: (path as NSString).expandingTildeInPath).standardizedFileURL
    var item = Project(name: options["--name"] ?? directory.lastPathComponent, directory: directory.path,
                       command: options["--command"] ?? "", port: options["--port"] ?? "",
                       console: options["--url"] ?? "", group: options["--project"], alias: options["--alias"],
                       mode: mode, script: options["--script"])
    item.trim()
    var result = "registered"
    _ = try library.update { projects in
        if let index = projects.firstIndex(where: { $0.groupName == item.groupName }) {
            item.groupAlias = projects[index].groupAlias
        }
        let matches = projects.indices.filter {
            let p = projects[$0]
            return p.name == item.name && URL(fileURLWithPath: p.path).resolvingSymlinksInPath().path ==
                directory.resolvingSymlinksInPath().path
        }
        guard matches.count <= 1 else { throw Problem("存在同名同目录的多个项目，请先在启动岛中区分名称。") }
        if let index = matches.first {
            let old = projects[index]
            item.id = old.id
            item.directory = old.directory
            if options["--project"] == nil {
                item.group = old.group
                item.groupAlias = old.groupAlias
            }
            if options["--alias"] == nil { item.alias = old.alias }
            if options["--type"] == nil { item.mode = old.mode }
            if old.mode != item.mode {
                throw Problem("已有命令请在应用中停止后切换运行方式。")
            }
            if options["--port"] == nil { item.port = old.port }
            if options["--url"] == nil {
                item.console = old.console
                if old.port != item.port && old.console == "http://localhost:\(old.port)/" {
                    item.console = item.port.isEmpty ? "" : "http://localhost:\(item.port)/"
                }
            }
            try item.validate(in: projects)
            if item == old { result = "unchanged"; return }
            guard update else { throw Problem("已有同名同目录项目且配置不同。确认变更后使用 --update。") }
            projects[index] = item
            result = "updated"
        } else {
            if options["--url"] == nil && !item.port.isEmpty {
                item.console = "http://localhost:\(item.port)/"
            }
            try item.validate(in: projects)
            projects.append(item)
        }
    }
    return Summary(item, status: result)
}

do {
    let args = CommandLine.arguments.dropFirst()
    #if MINTPORT_TEST
    let library = Library(root: URL(fileURLWithPath: ProcessInfo.processInfo.environment["TEST_LIBRARY"]!))
    #else
    let library = Library.local
    #endif
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    switch args.first {
    case "register":
        print(String(decoding: try encoder.encode(register(args.dropFirst(), in: library)), as: UTF8.self))
    case "list" where args.count == 1:
        let rows = try library.read().map { Summary($0) }
        print(String(decoding: try encoder.encode(rows), as: UTF8.self))
    case "--help", "-h", nil: print(usage)
    default: throw Problem(usage)
    }
} catch {
    FileHandle.standardError.write(Data("mintport: \(error.localizedDescription)\n".utf8))
    exit(1)
}
