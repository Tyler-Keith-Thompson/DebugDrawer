// ReleaseBuilds.md's example of an app hiding its own drawer triggers, verbatim. Unlike the other
// articles' examples it sits outside #if DEBUG: it is written against the API both builds share,
// so a release build of this test target compiles it against the stand-in too. Its tests are in
// ReleaseBuildsExamplesTests.swift. CommandMenu and keyboard shortcuts are the Mac's and iOS's.

#if os(macOS) || os(iOS)
    import DebugDrawer
    import SwiftUI

    // ReleaseBuilds.md
    struct InventoryApp: App {
        @ObservedObject private var drawer = DebugDrawer.shared

        /// Opens the drawer; nil when there is no drawer to open, as in every release build.
        private var openDrawer: (() -> Void)? {
            drawer.hasPlugins ? { DebugDrawer.shared.toggle() } : nil
        }

        var body: some Scene {
            WindowGroup {
                InventoryRootView(openDrawer: openDrawer)
                    .debugDrawer()
            }
            .commands {
                if let openDrawer {
                    CommandMenu("Debug") {
                        Button("Toggle Debug Drawer", action: openDrawer)
                            .keyboardShortcut("d", modifiers: .control)
                    }
                }
            }
        }
    }

    // ReleaseBuilds.md
    struct InventoryRootView: View {
        let openDrawer: (() -> Void)?

        var body: some View {
            NavigationStack {
                Text("Inventory")
                    .toolbar {
                        if let openDrawer {
                            Button("Open Debug Drawer", systemImage: "ladybug", action: openDrawer)
                        }
                    }
            }
        }
    }
#endif
