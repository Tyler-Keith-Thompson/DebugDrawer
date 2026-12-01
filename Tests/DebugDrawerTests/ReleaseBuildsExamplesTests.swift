// Tests of ReleaseBuilds.md's example (ReleaseBuildsExamples.swift). Views render on the Mac;
// ViewInspector is linked on Apple platforms only.

#if DEBUG && os(macOS)
    import DebugDrawer
    import SwiftUI
    import Testing
    import ViewInspector

    @MainActor
    @Suite("Documentation examples: the app's own drawer triggers")
    struct ReleaseBuildsExamplesTests {
        @Test("Release builds: the root view shows its drawer button when there is a drawer to open, and the button opens it")
        func triggerShown() throws {
            var opened = 0
            let sut = InventoryRootView { opened += 1 }

            try sut.inspect().find(button: "Open Debug Drawer").tap()

            #expect(opened == 1)
        }

        @Test("Release builds: the root view draws no drawer button when there is no drawer to open")
        func triggerHidden() throws {
            let sut = InventoryRootView(openDrawer: nil)

            let actual = try sut.inspect().findAll(ViewType.Button.self)

            #expect(actual.isEmpty)
        }

        @Test("Release builds: a drawer with no plugins has nothing to open, as in every release build")
        func noPluginsNoDrawer() {
            let sut = DebugDrawer()

            let actual = sut.hasPlugins

            #expect(!actual)
        }
    }
#endif
