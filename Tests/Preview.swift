import SwiftUI

// Capture only this test window. Fixture data never enters the shipping application.
@main struct Preview {
    @MainActor static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.applicationIconImage = NSImage(contentsOfFile: ".build/AppIcon.iconset/icon_128x128@2x.png")
        let library = Library(root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { try? FileManager.default.removeItem(at: library.root) }
        var lens = Project.codex
        lens.group = "开发工具"
        let api = Project(name: "Store API", directory: "~/Code/store", command: "python3 server.py", port: "8000", console: "http://localhost:8000/docs", group: "在线商店", alias: "后端 API")
        let web = Project(name: "Studio Web", directory: "~/Code/studio", command: "pnpm dev", port: "5173", console: "http://localhost:5173", group: "在线商店", alias: "前端站点")
        let docs = Project(name: "Docs", directory: "~/Code/docs", command: "npm run docs", port: "4321", console: "http://localhost:4321", group: "开发工具", alias: "文档站")
        let db = Project(name: "Redis", directory: "/tmp", command: "redis-server", port: "6379", group: "在线商店")
        let script = Project(name: "Build", directory: "~/Code/studio", group: "在线商店", alias: "构建前端", mode: .task, script: "./scripts/build.sh")
        try library.save([lens, api, web, docs, db, .preset(terminal: true), .preset(terminal: false), script])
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
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1030, height: 734),
                              styleMask: [.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],
                              backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.contentView = NSHostingView(rootView: Root(model: model, live: false).background(Color(nsColor: .windowBackgroundColor)))
        window.center()
        window.makeKeyAndOrderFront(nil)
        app.activate(ignoringOtherApps: true)
        for mode in ["light","dark","task","editor","service","terminal"] {
            if mode == "task" {
                model.showServices = false
                model.selection = script.id
                model.snapshot.status[script.id] = .completed
                for p in model.projects where !p.isService && p.id != script.id { model.snapshot.status[p.id] = .ready }
                model.snapshot.log = "Building for production…\n✓ 96 modules transformed.\n✓ Built in 1.28s"
            }
            if mode == "editor" { model.edit = script }
            if mode == "service" || mode == "terminal" {
                model.edit = nil
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.5))
                model.edit = mode == "service" ? web : model.projects.first { $0.mode == .terminal }
            }
            window.appearance = NSAppearance(named: mode == "light" || mode == "editor" ? .aqua : .darkAqua)
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.8))
            let target = window.attachedSheet ?? window
            let view = target.contentView!.superview!
            view.layoutSubtreeIfNeeded()
            view.displayIfNeeded()
            guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { throw Problem("window render failed") }
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let path = ["editor","service","terminal"].contains(mode) ? ".build/\(mode).png" : "docs/\(mode).png"
            try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
        }
    }
}
