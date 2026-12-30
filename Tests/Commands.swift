import AppKit

@main struct CommandTests {
    static func check(_ value: Bool, _ label: String) throws {
        if !value { throw Problem(label) }
        print("PASS " + label)
    }
    @MainActor static func main() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Launch Isle's " + UUID().uuidString)
        let library = Library(root: folder)
        try library.prepare()
        defer { try? FileManager.default.removeItem(at: folder) }
        let legacy = """
        [{"name":"API","command":"echo api","id":"64A3F64D-23B0-457E-9A56-F3669059FEDA","directory":"~","port":"8080","console":"http://localhost:8080/home"}]
        """
        try Data(legacy.utf8).write(to: library.file)
        let model = Model(library: library)
        let old = model.selected!
        try check(old.isService && old.link?.path == "/home" && old.groupName == "API", "1.x configuration")
        var api = old
        api.group = "Store"
        api.alias = "后端"
        try model.save(api)
        let script = folder.appendingPathComponent("test ' run.sh")
        try Data("#!/usr/bin/env bash\necho before > result\n".utf8).write(to: script)
        let item = Project(name: "Build", directory: folder.path, group: "Store", alias: "编译", mode: .task, script: script.lastPathComponent)
        try model.save(item)
        try model.renameGroup("Store", alias: "商店")
        let restored = Model(library: library)
        try check(restored.projects.allSatisfy { $0.groupTitle == "商店" } && restored.selected?.id == old.id, "shared alias and original UUID")
        restored.switchCategory(false)
        restored.query = "编译"
        try check(restored.filtered.count == 1 && restored.selected?.id == item.id, "task category and alias")
        restored.switchCategory(true)
        try check(restored.filtered.count == 1 && restored.selected?.title == "后端", "service category")
        let engine = model.services
        func once(_ task: Project, result: Status) async throws {
            try await engine.perform(.start, project: task)
            for _ in 0..<40 {
                try await Task.sleep(for: .milliseconds(150))
                if try await engine.snapshot([task]).status[task.id] == result { return }
            }
            throw Problem("task result: " + library.tail(task))
        }
        let output = folder.appendingPathComponent("result")
        try await once(item, result: .completed)
        try check(try String(contentsOf: output, encoding: .utf8) == "before\n", "run non-executable script with space and quote")
        try FileManager.default.setAttributes([.posixPermissions: 0o750], ofItemAtPath: script.path)
        let document = try ScriptDocument(script)
        try document.save("#!/bin/sh\necho after > result\nexit 17\n")
        try check((try? document.save("stale")) == nil &&
                  FileManager.default.isExecutableFile(atPath: script.path), "edit preserves permissions and rejects stale save")
        try await once(item, result: .failed(17))
        try check(try String(contentsOf: output, encoding: .utf8) == "after\n", "new script content and exit code")
        try await engine.forget(item)
        try check(FileManager.default.fileExists(atPath: script.path), "removal preserves script")
        var app = Project.preset(terminal: false)
        app.directory = folder.path
        app.command = "printf 'once' > result"
        try await once(app, result: .completed)
        try check(try String(contentsOf: output, encoding: .utf8) == "once", "single command once")
        try await engine.forget(app)
        var terminal = Project.preset(terminal: true)
        terminal.command = "printf '%s' \"quoted 'text'\" > result"
        terminal.directory = folder.path
        let launcher = try terminal.terminalLauncher(in: folder)
        let task = Process()
        task.executableURL = launcher
        try task.run()
        task.waitUntilExit()
        try check(try String(contentsOf: output, encoding: .utf8) == "quoted 'text'" &&
                  !FileManager.default.fileExists(atPath: launcher.path), "terminal wrapper quoting, working directory and cleanup")
        try check(NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") != nil &&
                  NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.TextEdit") != nil, "Terminal and TextEdit available")
        let actual = try Library.local.read()
        let live = try await engine.snapshot(actual)
        print("Existing services (read only)", actual.count, live.status.values.filter { $0.managed }.count)
    }
}
