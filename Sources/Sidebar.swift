import SwiftUI

struct Sidebar: View {
    @ObservedObject var model: Model
    @FocusState private var searching: Bool
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 36, height: 36)
                Text("MintPort").font(.system(size: 21, weight: .bold, design: .rounded))
                Spacer()
                Button { model.edit = Project() } label: {
                    Image(systemName: "plus").font(.system(size: 15, weight: .semibold))
                        .frame(width: 28, height: 28).background(.primary.opacity(0.08), in: Circle())
                }.buttonStyle(.plain).help("添加项目 (⌘N)").accessibilityLabel("添加项目").keyboardShortcut("n")
            }.padding(.horizontal, 16).padding(.bottom, 20)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("搜索项目或端口", text: $model.query).textFieldStyle(.plain).focused($searching)
                if !model.query.isEmpty {
                    Button { model.query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).accessibilityLabel("清除搜索")
                }
            }.padding(.horizontal, 10).frame(height: 32)
                .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 9))
                .padding(.horizontal, 16)
            HStack {
                Text("本地项目")
                Spacer()
                Text("\(model.filtered.count)").monospacedDigit()
            }.font(.system(size: 12, weight: .medium)).foregroundStyle(Color.muted)
                .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 8)
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(model.filtered) { project in
                        row(project)
                    }
                    if model.filtered.isEmpty {
                        Text(model.query.isEmpty ? "点右上角 ＋ 添加项目" : "没有匹配的项目")
                            .foregroundStyle(.secondary).padding(.vertical, 24)
                    }
                }.padding(.horizontal, 12)
            }
            Divider()
            Button {
                model.discovering = true
                Task { await model.refresh() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                    Text("发现本地服务")
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption)
                }.frame(height: 48).contentShape(Rectangle())
            }.buttonStyle(.plain).padding(.horizontal, 20)
        }.padding(.top, 44).frame(width: 240)
            .background(Color.mintInk.opacity(0.035)).background(SidebarMaterial())
            .background(Button("") { searching = true }.keyboardShortcut("f").hidden())
    }
    func row(_ p: Project) -> some View {
        let status = model.status(p)
        let selected = model.selection == p.id
        return Button { model.select(p.id) } label: {
            HStack(spacing: 12) {
                ProjectMark(project: p, size: 34)
                VStack(alignment: .leading, spacing: 4) {
                    Text(p.name).font(.system(size: 14, weight: .medium)).lineLimit(1)
                    HStack(spacing: 4) {
                        Circle().fill(status.tint).frame(width: 7, height: 7)
                        Text(status.title)
                        if !p.port.isEmpty { Text("·  " + p.port).monospacedDigit() }
                    }.font(.system(size: 11)).foregroundStyle(Color.muted)
                }
                Spacer(minLength: 0)
            }.padding(.horizontal, 12).frame(height: 60).contentShape(Rectangle())
                .background(selected ? Color.mintInk.opacity(0.14) : .clear,
                            in: RoundedRectangle(cornerRadius: 12))
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
            .contextMenu {
                if let url = p.link { Button("打开控制台") { model.open(url) } }
                Button("编辑启动配置") { model.edit = p }.disabled(model.busy[p.id] != nil)
                Divider()
                Button("移除项目", role: .destructive) { model.remove(p) }
                    .disabled(status.managed || model.busy[p.id] != nil)
            }
    }
}
