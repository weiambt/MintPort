import AppKit

@main struct ModelTest {
    @MainActor static func main() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("MintPort-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let lib = Library(root: root)
        try lib.save([])
        let model = Model(library: lib)
        let server = Process()
        server.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        let port = String(Int.random(in: 32000...48000))
        server.arguments = ["-m", "http.server", port, "--bind", "127.0.0.1"]
        server.currentDirectoryURL = root
        server.standardOutput = FileHandle.nullDevice
        try server.run()
        defer { if server.isRunning { server.terminate() } }
        for _ in 0..<20 {
            await model.refresh()
            if model.available.contains(where: { $0.pid == server.processIdentifier && $0.port == port }) { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        guard let service = model.available.first(where: { $0.pid == server.processIdentifier && $0.port == port }) else {
            throw Problem("test service not found")
        }
        await model.importService(service)
        model.finishDiscovery()
        guard var imported = model.edit, imported.link?.absoluteString == "http://localhost:\(port)/" else {
            throw Problem("failed to import")
        }
        imported.command = "sleep 60"
        imported.name = "  Project test  "
        imported.console = "https://localhost:8443/admin?tab=logs#api"
        try model.save(imported)
        await model.refresh()
        model.query = "PROJ"
        guard model.status(imported) == .external(service), model.filtered.first?.name == "Project test",
              !model.available.contains(service), model.selected?.link?.absoluteString == imported.console else {
            throw Problem("filtered configuration failed")
        }
        print("PASS detect, import, edit, separate console port, search and save")
        try await model.services.perform(.stop, project: imported, confirmed: service)
        await model.refresh()
        guard model.status(imported) == .stopped else { throw Problem("external stop failed") }
        print("PASS explicitly confirmed stop of test listener")
        imported.port = ""
        try model.save(imported)
        model.perform(.start, imported)
        while !model.busy.isEmpty { try await Task.sleep(for: .milliseconds(100)) }
        await model.refresh()
        let restored = Model(library: lib)
        await restored.refresh()
        let running = restored.status(imported).managed
        restored.perform(.stop, imported)
        while !restored.busy.isEmpty { try await Task.sleep(for: .milliseconds(100)) }
        await restored.refresh()
        guard running && restored.status(imported) == .stopped else { throw Problem("model relaunch failed") }
        print("PASS model start, reconnect, stop")
        if FileManager.default.fileExists(atPath: Project.codex.path + "/.codex-lens-version") {
            let example = try await model.services.snapshot([.codex])
            print("Codex Lens read-only check:", example.status[Project.codex.id]!.title)
        }
    }
}
