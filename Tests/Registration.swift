import Foundation

@main struct RegistrationTests {
    @MainActor static func main() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("MintPort CLI " + UUID().uuidString)
        let lib = Library(root: root)
        defer { try? FileManager.default.removeItem(at: root) }
        try lib.save([])
        let model = Model(library: lib)
        let cli = URL(fileURLWithPath: ".build/mintport-test")
        func command(_ args: [String]) throws -> Process {
            let p = Process()
            p.executableURL = cli
            p.arguments = args
            p.environment = ["TEST_LIBRARY": root.path]
            p.currentDirectoryURL = root
            p.standardOutput = Pipe()
            p.standardError = Pipe()
            try p.run()
            return p
        }
        @discardableResult func run(_ args: [String], fail: Bool = false) throws -> String {
            let task = try command(args)
            task.waitUntilExit()
            let out = (task.standardOutput as! Pipe).fileHandleForReading.readDataToEndOfFile()
            let err = (task.standardError as! Pipe).fileHandleForReading.readDataToEndOfFile()
            guard (task.terminationStatus != 0) == fail else {
                throw Problem("unexpected command result " + String(decoding: out + err, as: UTF8.self))
            }
            return String(decoding: out, as: UTF8.self)
        }
        let web = ["register", "--name", "Web 服务", "--command", "touch SHOULD_NOT_RUN", "--port", "5173"]
        let first = try run(web)
        await model.refresh()
        guard let item = model.selected, item.console == "http://localhost:5173/",
              first.contains("registered"), !FileManager.default.fileExists(atPath: root.path + "/SHOULD_NOT_RUN")
        else { throw Problem("registration or hot refresh") }
        let before = try Data(contentsOf: lib.file)
        let same = try run(web + ["--dir", "."])
        try run(["register", "--name", "worker", "--command", "true", "--port", "5173"], fail: true)
        try run(web + ["--url", "file:///tmp", "--update"], fail: true)
        try run(["register", "--command", "bad", "--port", "65536"], fail: true)
        try run(web + ["--url", "https://localhost:8443/admin"], fail: true)
        guard same.contains("unchanged"), try Data(contentsOf: lib.file) == before else { throw Problem("unexpected write") }
        print("PASS registration, hot refresh, no execution, idempotence, port and URL protection")
        model.edit = item
        let url = "https://localhost:8443/admin?tab=preview#start"
        let updated = try run(web + ["--url", url, "--update"])
        await model.refresh()
        guard updated.contains("updated"), model.selected?.id == item.id, model.selected?.console == url,
              (try? model.save(item)) == nil else { throw Problem("stale edit or lost ID") }
        model.edit = nil
        print("PASS explicit update, stable ID and stale editor protection")
        let peers = try (0..<16).map { try command(["register", "--name", "Job-\($0)", "--command", "true"]) }
        try model.save(Project(name: "From UI", directory: root.path, command: "true"))
        for peer in peers {
            peer.waitUntilExit()
            if peer.terminationStatus != 0 { throw Problem("concurrent registration") }
        }
        await model.refresh()
        let summary = try run(["list"])
        guard model.projects.count == 18, model.selected?.name == "From UI",
              !summary.contains(url), !summary.contains("SHOULD_NOT_RUN") else { throw Problem("concurrent data loss or leak") }
        print("PASS 16 concurrent CLI writes, one UI write, selection and summary privacy")
        try Data("#!/bin/sh\necho hi\n".utf8).write(to: root.appendingPathComponent("run me.sh"))
        let script = ["register", "--type", "task", "--project", "Toolbox", "--alias", "Build project", "--name", "Build", "--script", "run me.sh"]
        try run(script)
        try run(script + ["--command", "true"], fail: true)
        try run(script + ["--port", "8181"], fail: true)
        let again = try run(["register", "--name", "Build", "--script", "run me.sh"])
        guard again.contains("unchanged"), again.contains("Toolbox"), again.contains("Build project"), again.contains("task") else {
            throw Problem("CLI metadata lost")
        }
        print("PASS CLI scripts, project, alias, type and registration compatibility")
        let invalid = Data("broken".utf8)
        try invalid.write(to: lib.file)
        try run(web, fail: true)
        guard try Data(contentsOf: lib.file) == invalid else { throw Problem("corrupt data overwritten") }
        print("PASS invalid project store preserved")
    }
}
