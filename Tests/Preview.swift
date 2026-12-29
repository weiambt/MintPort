import SwiftUI

// Capture only this test window. Fixture data never enters the shipping application.
@main struct Preview {
    @MainActor static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.applicationIconImage = NSImage(contentsOfFile: ".build/AppIcon.iconset/icon_128x128@2x.png")
        let library = Library(root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { try? FileManager.default.removeItem(at: library.root) }
        let lens = Project.codex
        let api = Project(name: "Atlas API", directory: "~/Code/atlas", command: "python3 server.py", port: "8000", console: "http://localhost:8000/docs")
        let web = Project(name: "Studio Web", directory: "~/Code/studio", command: "pnpm dev", port: "5173", console: "http://localhost:5173")
        let docs = Project(name: "Docs", directory: "~/Code/docs", command: "npm run docs", port: "4321", console: "http://localhost:4321")
        let db = Project(name: "Redis", directory: "/tmp", command: "redis-server", port: "6379")
        try library.save([lens, api, web, docs, db])
        let model = Model(library: library)
        let log = """
        $ npx codex-lens-dashboard

          ▲ Next.js
          - Local:    http://localhost:3000

        ✓ Ready in 846ms
          GET / 200 in 182ms
          GET /api/stats 200 in 64ms
        """
        model.snapshot = Snapshot(status: [lens.id: .running(12468), api.id: .running(8540),
                                           web.id: .stopped, docs.id: .stopped, db.id: .running(5542)], log: log)
        try Data(log.utf8).write(to: library.log(lens))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 984, height: 692),
                              styleMask: [.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],
                              backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.contentView = NSHostingView(rootView: Root(model: model, live: false))
        window.center()
        window.makeKeyAndOrderFront(nil)
        app.activate(ignoringOtherApps: true)
        for mode in ["light","dark"] {
            window.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.8))
            let capture = Process()
            capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            capture.arguments = ["-xo", "-l", String(window.windowNumber), "docs/\(mode).png"]
            try capture.run()
            capture.waitUntilExit()
            guard capture.terminationStatus == 0 else { throw Problem("window capture failed") }
        }
    }
}
