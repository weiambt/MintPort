import SwiftUI

struct Root: View {
    @ObservedObject var model: Model
    var live = true
    @Environment(\.accessibilityReduceMotion) var reducedMotion
    var body: some View {
        HStack(spacing: 0) {
            Sidebar(model: model).disabled(model.storageError != nil)
            Divider()
            Group {
                if let failure = model.storageError {
                    ContentUnavailableView("配置读取失败", systemImage: "exclamationmark.triangle",
                                           description: Text(failure))
                    Button("打开配置目录") { model.open(model.library.root) }
                } else if let project = model.selected {
                    Detail(model: model, project: project).id(project.id)
                } else {
                    VStack(spacing: 16) {
                        Image(systemName: "terminal").font(.system(size: 44)).foregroundStyle(Color.mintInk)
                        Text(model.showServices ? "添加本地服务" : "添加快捷指令").font(.title.bold())
                        Text(model.showServices ? "用一行命令或 Shell 脚本启动服务。" : "运行一次性脚本，或在终端中开启对话。").foregroundStyle(.secondary)
                        if !model.showServices {
                            HStack {
                                Button("Codex 新建对话") { model.edit = .preset(terminal: true) }
                                Button("Codex 继续对话") { model.edit = .resumeCodex }
                                Button("打开文本编辑") { model.edit = .preset(terminal: false) }
                            }.controlSize(.large)
                        }
                        Button { model.add() } label: { Label("添加命令", systemImage: "plus") }
                            .buttonStyle(ActionStyle(primary: true))
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.paper)
        }.frame(minWidth: 920, minHeight: 668).ignoresSafeArea()
            .animation(reducedMotion ? nil : .spring(duration: 0.23), value: model.selection)
            .tint(Color.mintInk)
            .sheet(item: $model.edit) { project in Editor(model: model, project: project) }
            .sheet(isPresented: $model.discovering, onDismiss: model.finishDiscovery) { Discover(model: model) }
            .alert("操作未完成", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
                Button("好") { model.error = nil }
            } message: { Text(model.error ?? "") }
            .task {
                guard live else { return }
                while !Task.isCancelled {
                    await model.refresh()
                    try? await Task.sleep(for: .seconds(NSApp.isActive ? 3 : 12))
                }
            }
    }
}
