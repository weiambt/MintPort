import SwiftUI

@main struct MintPortApp: App {
    @StateObject private var model = Model()
    var body: some Scene {
        Window("启动岛", id: "main") {
            Root(model: model)
        }.windowStyle(.hiddenTitleBar)
            .windowResizability(.contentMinSize)
            .defaultSize(width: 1030, height: 734)
            .commands {
                CommandGroup(replacing: .newItem) {}
            }
    }
}
