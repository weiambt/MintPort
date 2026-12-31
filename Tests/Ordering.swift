import Foundation

@main struct OrderingTests {
    @MainActor static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let library = Library(root: root)
        func entry(_ name: String, _ mode: RunMode? = nil) -> Project {
            Project(name: name, directory: "~", command: "echo \(name)",
                    group: String(name.prefix(1)), alias: "别名 \(name)", mode: mode)
        }
        func item(_ p: Project) -> SidebarItem { SidebarItem(group: p.groupName, command: p.id) }
        let one = entry("A1"), two = entry("A2"), three = entry("A3")
        let task = entry("A4", .task), shell = entry("A5", .terminal)
        let other = entry("B1"), last = entry("C1")
        let initial = [one, other, task, two, last, shell, three]
        try library.save(initial)
        let model = Model(library: library)
        let a = SidebarItem(group: "A"), b = SidebarItem(group: "B"), c = SidebarItem(group: "C")
        model.collapsed.insert("C")
        try model.reorder(c, relativeTo: a, after: false)
        let reopened = Model(library: library)
        guard reopened.groupNames == ["C","A","B"], reopened.projects == [last, one, task, two, shell, three, other],
              model.selection == one.id, model.collapsed == ["C"] else { throw Problem("group before") }
        try model.reorder(c, relativeTo: b, after: true)
        guard try library.read() == [one, task, two, shell, three, other, last] else { throw Problem("group after") }
        print("PASS groups C/A/B -> A/B/C, persisted members, selection and collapse")

        try library.save(initial)
        try model.reorder(item(three), relativeTo: item(one), after: false)
        guard try library.read() == [three, other, task, one, last, shell, two] else { throw Problem("service before") }
        try model.reorder(item(three), relativeTo: item(two), after: true)
        guard try library.read() == initial else { throw Problem("service after") }
        model.showServices = false
        try model.reorder(item(task), relativeTo: item(shell), after: true)
        let saved = Model(library: library)
        guard saved.projects == [one, other, shell, two, last, task, three],
              saved.groupNames == ["A","B","C"] else { throw Problem("shortcut after") }
        try model.reorder(item(task), relativeTo: item(shell), after: false)
        guard try library.read() == initial else { throw Problem("shortcut before") }
        print("PASS services A3/A1/A2 -> A1/A2/A3, shortcuts A5/A4 -> A4/A5, hidden slots intact")

        model.showServices = true
        let original = try Data(contentsOf: library.file)
        try model.reorder(a, relativeTo: b, after: false)
        try model.reorder(item(one), relativeTo: item(one), after: true)
        for invalid in [item(other), item(task), item(entry("A0")), a] {
            guard (try? model.reorder(item(one), relativeTo: invalid, after: false)) == nil else {
                throw Problem("accepted invalid destination")
            }
        }
        guard try Data(contentsOf: library.file) == original else { throw Problem("unexpected write") }
        let extra = entry("B2")
        var changed = one
        changed.command = "echo updated"
        _ = try library.update { $0[0] = changed; $0.append(extra) }
        try model.reorder(item(two), relativeTo: item(one), after: false)
        guard try library.read() == [two, other, task, changed, last, shell, three, extra] else {
            throw Problem("concurrent update lost")
        }
        print("PASS invalid drops and no-ops preserve bytes, current edits and appended B2 survive reorder")
    }
}
