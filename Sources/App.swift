import SwiftUI

@main struct MintPortApp: App {
    @StateObject private var model = Model()
    var body: some Scene {
        Window("MintPort", id: "main") {
            Root(model: model)
        }.windowStyle(.hiddenTitleBar)
            .windowResizability(.contentMinSize)
            .defaultSize(width: 984, height: 692)
            .commands {
                CommandGroup(replacing: .newItem) {}
            }
    }
}
