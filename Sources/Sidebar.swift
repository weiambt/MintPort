import SwiftUI

struct Sidebar: View {
    @ObservedObject var model: Model
    @FocusState private var searching: Bool
    @State private var rename: Project?
    @State private var alias = ""
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("启动岛").font(.system(size: 20, weight: .bold))
                    Text("本地服务与脚本控制台").font(.system(size: 11)).foregroundStyle(Color.muted)
                }
                Spacer()
                Button { model.add() } label: {
                    Image(systemName: "plus").font(.system(size: 15, weight: .semibold))
                        .frame(width: 28, height: 28).background(.primary.opacity(0.08), in: Circle())
                }.buttonStyle(.plain).help("添加命令 (⌘N)").accessibilityLabel("添加命令").keyboardShortcut("n")
            }.padding(.horizontal, 16).padding(.bottom, 16)
            HStack(spacing: 4) {
                category(true, "本地服务", "server.rack")
                category(false, "快捷指令", "bolt.fill")
            }.padding(3).background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 11))
                .padding(.horizontal, 16).padding(.bottom, 12)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("搜索项目、别名或端口", text: $model.query).textFieldStyle(.plain).focused($searching)
                if !model.query.isEmpty {
                    Button { model.query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).accessibilityLabel("清除搜索")
                }
            }.padding(.horizontal, 10).frame(height: 32)
                .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 9))
                .padding(.horizontal, 16).padding(.bottom, 8)
            ScrollView {
                LazyVStack(spacing: 3) {
                    ForEach(model.groupNames, id: \.self) { key in
                        let items = model.filtered.filter { $0.groupName == key }
                        if let first = items.first {
                            heading(first, count: items.count)
                            if !model.collapsed.contains(key) || !model.query.isEmpty {
                                ForEach(items) { p in row(p) }
                            }
                        }
                    }
                    if model.filtered.isEmpty {
                        Text(model.query.isEmpty ? "点右上角 ＋ 添加命令" : "没有匹配的命令")
                            .foregroundStyle(.secondary).padding(.vertical, 24)
                    }
                }.padding(.horizontal, 12).padding(.bottom, 12)
            }
            Divider()
            HStack {
                if model.showServices {
                    Button {
                        model.discovering = true
                        Task { await model.refresh() }
                    } label: {
                        Label("发现本地服务", systemImage: "antenna.radiowaves.left.and.right")
                    }.buttonStyle(.plain)
                } else {
                    Menu {
                        Button("Codex 新建对话") { model.edit = .preset(terminal: true) }
                        Button("Codex 继续对话") { model.edit = .resumeCodex }
                        Button("打开文本编辑") { model.edit = .preset(terminal: false) }
                    } label: { Label("从模板添加", systemImage: "wand.and.stars") }
                        .menuStyle(.borderlessButton).fixedSize()
                }
                Spacer()
                Text("\(model.filtered.count) 条命令").font(.caption).foregroundStyle(Color.muted)
            }.frame(height: 46).padding(.horizontal, 20)
        }.padding(.top, 38).frame(width: 268)
            .background(Color.mintInk.opacity(0.035)).background(SidebarMaterial())
            .background(Button("") { searching = true }.keyboardShortcut("f").hidden())
            .alert("编辑项目别名", isPresented: Binding(get: { rename != nil }, set: { if !$0 { rename = nil } }), presenting: rename) { item in
                TextField("留空恢复原名", text: $alias)
                Button("取消", role: .cancel) {}
                Button("保存") {
                    do { try model.renameGroup(item.groupName, alias: alias) }
                    catch { model.error = error.localizedDescription }
                }
            } message: { item in Text("将同步修改「\(item.groupName)」在两个分类中的显示名称。") }
    }

    func category(_ services: Bool, _ name: String, _ icon: String) -> some View {
        let active = services == model.showServices
        return Button { model.switchCategory(services) } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(name)
            }.font(.system(size: 13, weight: .medium))
                .foregroundStyle(active ? Color.white : Color.primary)
                .frame(maxWidth: .infinity).frame(height: 31)
                .background(active ? Color(red: 0, green: 0.44, blue: 0.37) : .clear, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
    }

    func heading(_ p: Project, count: Int) -> some View {
        let key = p.groupName
        let folded = model.collapsed.contains(key)
        return HStack(spacing: 8) {
            Button {
                if folded { model.collapsed.remove(key) } else { model.collapsed.insert(key) }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: folded && model.query.isEmpty ? "chevron.right" : "chevron.down")
                        .font(.system(size: 10, weight: .semibold)).frame(width: 12)
                    Text(p.groupTitle).lineLimit(1)
                    Text(String(count)).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).help(key)
            Menu {
                Button("添加命令到此项目") { model.add(to: p) }
                Button("编辑项目别名") { alias = p.groupAlias ?? ""; rename = p }
            } label: { Image(systemName: "ellipsis") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("项目菜单")
        }.font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.muted)
            .padding(.horizontal, 8).frame(height: 28).padding(.top, 8)
    }

    func row(_ p: Project) -> some View {
        let status = model.status(p)
        let selected = model.selection == p.id
        return HStack(spacing: 10) {
            ConsoleMark(project: p, size: 34, model: model)
            Button { model.select(p.id) } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(p.title).font(.system(size: 14, weight: .medium)).lineLimit(1)
                        HStack(spacing: 5) {
                            Circle().fill(status.tint).frame(width: 7, height: 7)
                            Text(p.mode == .terminal ? "交互式终端" : status.title)
                            if !p.port.isEmpty { Text("·  " + p.port).monospacedDigit() }
                        }.font(.system(size: 11)).foregroundStyle(Color.muted)
                    }
                    Spacer(minLength: 0)
                }.frame(height: 54).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : []).help(p.name)
        }.padding(.horizontal, 10)
            .background(selected ? Color.mintInk.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 12))
            .contextMenu {
                if let url = p.link { Button("打开控制台") { model.open(url) } }
                Button("编辑配置与别名") { model.edit = p }.disabled(model.busy[p.id] != nil)
                Divider()
                Button("移除命令", role: .destructive) { model.remove(p) }
                    .disabled(status.managed || model.busy[p.id] != nil)
            }
    }
}
