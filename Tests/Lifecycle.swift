import Foundation
import Darwin

@main struct Lifecycle {
    static func require(_ ok: Bool, _ message: String) throws {
        guard ok else { throw Problem("FAIL " + message) }
        print("PASS " + message)
    }
    static func main() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("MintPort Test " + UUID().uuidString)
        let lib = Library(root: root)
        let engine = Services(lib)
        let port = Int.random(in: 31000...49000)
        let url = "http://127.0.0.1:\(port)/admin?test=1#console"
        var project = Project(name: "Temporary web", directory: root.path,
                              command: "/usr/bin/python3 -u -m http.server \(port) --bind 127.0.0.1", port: String(port), console: url)
        let itemID = project.id
        func state(_ p: Project) async throws -> Status {
            try await engine.snapshot([p]).status[p.id]!
        }
        func wait(_ p: Project, _ matches: (Status) -> Bool) async throws -> Status {
            for _ in 0..<60 {
                let value = try await state(p)
                if matches(value) { return value }
                try await Task.sleep(nanoseconds: 150_000_000)
            }
            throw Problem("timeout \(try await state(p)) " + lib.tail(p))
        }
        defer {
            let clean = Process()
            clean.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            clean.arguments = ["bootout", "gui/\(getuid())/io.github.weiambt.MintPort.\(itemID)"]
            clean.standardError = FileHandle.nullDevice
            if (try? clean.run()) != nil { clean.waitUntilExit() }
            try? FileManager.default.removeItem(at: root)
        }
        try lib.save([project])
        try project.validate(in: [])
        try require(try lib.read() == [project] && project.link?.absoluteString == url, "configuration and console deep link")
        for bad in ["javascript:alert(1)", "file:///etc/hosts","http://", "http://user:pass@localhost", "https://localhost:89999"] {
            var test = project
            test.console = bad
            try require((try? test.validate(in: [])) == nil, "reject " + bad.components(separatedBy: ":")[0])
        }
        var duplicate = project
        duplicate.id = UUID()
        try require((try? duplicate.validate(in: [project])) == nil, "detect duplicate port")
        try require(try await state(project) == .stopped, "initial state")
        try await engine.perform(.start, project: project)
        let first = try await wait(project) { if case .running = $0 { return true }; return false }
        let (_, response) = try await URLSession.shared.data(from: URL(string: "http://127.0.0.1:\(port)/")!)
        try require((response as? HTTPURLResponse)?.statusCode == 200, "real server ready")
        let reopened = try await Services(lib).snapshot(lib.read(), selected: project)
        try require(reopened.status[project.id] == first && reopened.log.contains("Serving HTTP"), "reconnect and read stdout")
        try require((try? await engine.perform(.start, project: project)) == nil, "block duplicate start")
        guard case .external(let listener) = try await state(duplicate) else { throw Problem("missing external listener") }
        try require((try? await engine.perform(.stop, project: duplicate)) == nil, "no unconfirmed external stop")
        duplicate.directory = "/"
        try require((try? await engine.perform(.stop, project: duplicate, confirmed: listener)) == nil, "no mismatched external stop")
        try require(try await state(project) == first, "original listener intact")
        project.command = "echo updated; " + project.command
        try lib.save([project])
        try await engine.perform(.restart, project: project)
        let second = try await wait(project) { if case .running = $0 { return true }; return false }
        try require(second.pid != first.pid && lib.tail(project).contains("updated"), "new PID and edited command on restart")
        try await engine.perform(.stop, project: project)
        try require(try await state(project) == .stopped, "stop and release port")
        project.command = "echo oops >&2; exit 42"
        try await engine.perform(.start, project: project)
        _ = try await wait(project) { $0 == .failed(42) }
        try require(lib.tail(project).contains("oops"), "exit and stderr")
        project.command = "sleep 60"
        project.port = ""
        try await engine.perform(.start, project: project)
        _ = try await wait(project) { $0.managed }
        try require((try? await engine.forget(project)) == nil, "no removing a running job")
        try await engine.perform(.stop, project: project)
        try await engine.forget(project)
        try lib.save([])
        try require(try lib.read().isEmpty && !FileManager.default.fileExists(atPath: lib.log(project).path), "remove and persist empty library")
    }
}
