import SwiftUI

extension Color {
    static let mintInk = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.27, green: 0.88, blue: 0.75, alpha: 1)
            : NSColor(red: 0, green: 0.44, blue: 0.38, alpha: 1)
    })
    static let muted = Color.primary.opacity(0.63)
    static let fine = Color.primary.opacity(0.10)
    static let paper = Color(nsColor: .textBackgroundColor)
}

extension Status {
    var tint: Color {
        switch self {
        case .running, .completed: .mintInk
        case .external: .blue
        case .failed, .conflict: .red
        case .pending: .orange
        default: .secondary
        }
    }
    var note: String? {
        switch self {
        case .external(let service): "由 \(service.process) 在外部启动。关闭或重启前会再次确认，原有输出请在启动终端查看。"
        case .pending: "进程已启动，尚未监听配置的端口。请核对命令和日志。"
        case .failed(let code): "进程异常退出，退出码 \(code)。请检查下方日志或编辑启动配置。"
        case .conflict: "多个进程同时监听此端口，请先在原终端确认。"
        default: nil
        }
    }
}

struct ProjectMark: View {
    let project: Project
    var size: CGFloat = 36
    var design: (String, Color) {
        let name = project.name.lowercased()
        let command = project.command.lowercased()
        if project.mode == .terminal { return ("terminal.fill", .mintInk) }
        if project.script != nil { return ("doc.text", .orange) }
        if !project.isService { return ("bolt.fill", .indigo) }
        if name.contains("websocket") { return ("wave.3.right", .indigo) }
        if name.contains("scheduler") { return ("clock", .pink) }
        if name.contains("mysql") { return ("cylinder", .blue) }
        if name.contains("codex") { return ("chevron.left.forwardslash.chevron.right", .mintInk) }
        if command.contains("python") || name.contains("api") { return ("server.rack", .indigo) }
        if command.contains("redis") || name.contains("db") { return ("cylinder.split.1x2", .orange) }
        if name.contains("doc") { return ("doc.text", .pink) }
        if command.contains("npm") || command.contains("yarn") { return ("safari", .blue) }
        return ("terminal", .mintInk)
    }
    var body: some View {
        Image(systemName: design.0)
            .font(.system(size: size * 0.46, weight: .semibold)).foregroundStyle(design.1)
            .frame(width: size, height: size)
            .background(design.1.opacity(0.115).gradient, in: RoundedRectangle(cornerRadius: size * 0.27))
            .accessibilityHidden(true)
    }
}

struct ActionStyle: ButtonStyle {
    var primary = false
    var destructive = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 16).frame(height: 36)
            .foregroundStyle(primary ? Color.white : destructive ? Color.red : Color.primary)
            .background(primary ? Color(red: 0, green: 0.45, blue: 0.38) : Color.primary.opacity(0.055),
                        in: RoundedRectangle(cornerRadius: 10))
            .opacity(enabled ? (configuration.isPressed ? 0.72 : 1) : 0.38)
            .scaleEffect(configuration.isPressed && !reduce ? 0.97 : 1)
            .animation(reduce ? nil : .spring(duration: 0.2), value: configuration.isPressed)
    }
}
struct SidebarMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

struct ConsoleMark: View {
    let project: Project
    let size: CGFloat
    @ObservedObject var model: Model
    @State private var hover = false
    var body: some View {
        Button {
            if let url = project.link { model.open(url) }
            else { model.select(project.id) }
        } label: {
            ProjectMark(project: project, size: size)
                .overlay(alignment: .bottomTrailing) {
                    if project.link != nil {
                        Image(systemName: "globe").font(.system(size: size * 0.28, weight: .medium))
                            .foregroundStyle(.white).padding(3)
                            .background(Color(red: 0, green: 0.43, blue: 0.36), in: Circle())
                            .offset(x: 3, y: 3)
                    }
                }.overlay(RoundedRectangle(cornerRadius: size * 0.27).stroke(Color.mintInk.opacity(hover ? 0.65 : 0)))
        }.buttonStyle(.plain).onHover { hover = $0 }
            .accessibilityLabel(project.link == nil ? "选择" + project.title : "打开控制台 · " + project.title)
            .help(project.link == nil ? project.title : "打开控制台 · " + project.console)
    }
}
