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
                        Text("添加第一个本地项目").font(.title.bold())
                        Text("选好工作目录，填入平时在终端执行的命令。").foregroundStyle(.secondary)
                        Button { model.edit = Project() } label: { Label("添加项目", systemImage: "plus") }
                            .buttonStyle(ActionStyle(primary: true))
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.paper)
        }.frame(minWidth: 860, minHeight: 646).ignoresSafeArea()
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
