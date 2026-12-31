import SwiftUI

struct Sidebar: View {
    @ObservedObject var model: Model
    @FocusState private var searching: Bool
    @State private var rename: Project?
    @State private var alias = ""
    @State private var frames: [SidebarItem: CGRect] = [:]
    @GestureState private var drag: (item: SidebarItem, value: DragGesture.Value)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                            let group = SidebarItem(group: key)
                            VStack(spacing: 3) {
                                draggable(heading(first, count: items.count), group)
                                if !model.collapsed.contains(key) || !model.query.isEmpty {
                                    ForEach(items) { p in
                                        let item = SidebarItem(group: key, command: p.id)
                                        draggable(row(p), item)
                                    }
                                }
                            }.zIndex(drag?.item.group == key ? 1 : 0)
                        }
                    }
                    if model.filtered.isEmpty {
                        Text(model.query.isEmpty ? "点右上角 ＋ 添加命令" : "没有匹配的命令")
                            .foregroundStyle(.secondary).padding(.vertical, 24)
                    }
                }.padding(.horizontal, 12).padding(.bottom, 12)
            }.coordinateSpace(name: "sidebar")
                .onPreferenceChange(RowFrames.self) { frames = $0 }
                .overlay(alignment: .topLeading) { insertionLine }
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

    private func draggable(_ content: some View, _ item: SidebarItem) -> some View {
        let moving = drag?.item == item
        return content.contentShape(Rectangle())
            .background(moving ? Color(nsColor: .windowBackgroundColor) : .clear, in: RoundedRectangle(cornerRadius: 10))
            .shadow(color: .black.opacity(moving ? 0.16 : 0), radius: 6, y: 2)
            .offset(y: moving ? drag?.value.translation.height ?? 0 : 0)
            .zIndex(moving ? 1 : 0)
            .background(GeometryReader { geo in
                Color.clear.preference(key: RowFrames.self, value: [item: geo.frame(in: .named("sidebar"))])
            })
            .highPriorityGesture(DragGesture(minimumDistance: 4, coordinateSpace: .named("sidebar"))
                .updating($drag) { value, state, _ in state = (item, value) }
                .onEnded { value in
                    guard let destination = destination(item, at: value.location) else { return }
                    do {
                        try withAnimation(reduceMotion ? nil : .spring(duration: 0.22)) {
                            try model.reorder(item, relativeTo: destination.item, after: destination.after)
                        }
                    } catch { model.error = error.localizedDescription }
                })
    }

    private func destination(_ source: SidebarItem, at point: CGPoint) -> (item: SidebarItem, after: Bool)? {
        guard let origin = frames[source], (origin.minX...origin.maxX).contains(point.x) else { return nil }
        let hit = frames.first { $0.value.insetBy(dx: 0, dy: -1.5).contains(point) }
        guard let (target, rect) = hit ?? frames.max(by: { $0.value.maxY < $1.value.maxY }),
              target != source, point.y >= rect.minY - 1.5, point.y <= rect.maxY + 32 else { return nil }
        // Near the row centre, use the direction of travel to make adjacent swaps easy.
        let after = abs(point.y - rect.midY) <= 7 ? origin.midY < rect.midY : point.y > rect.midY
        if source.command == nil {
            guard source.group != target.group else { return nil }
            return (SidebarItem(group: target.group), target.command != nil || after)
        }
        guard target.command != nil, source.group == target.group else { return nil }
        return (target, after)
    }

    @ViewBuilder private var insertionLine: some View {
        if let drag, let insertion = destination(drag.item, at: drag.value.location),
           let rect = frames[insertion.item] {
            let group = insertion.item.command == nil
            let bottom = group ? frames.filter { $0.key.group == insertion.item.group }.values.map(\.maxY).max() : nil
            let y = insertion.after ? (bottom ?? rect.maxY) : rect.minY
            Capsule().fill(Color.mintInk).frame(height: 2).padding(.leading, group ? 12 : 22)
                .padding(.trailing, 12).offset(y: y - 1).allowsHitTesting(false)
        }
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
            }.buttonStyle(.plain).help(key + " · 拖动调整项目顺序")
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
            }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : []).help(p.name + " · 拖动调整项目内顺序")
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

private struct RowFrames: PreferenceKey {
    static let defaultValue: [SidebarItem: CGRect] = [:]
    static func reduce(value: inout [SidebarItem: CGRect], nextValue: () -> [SidebarItem: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, next in next })
    }
}
