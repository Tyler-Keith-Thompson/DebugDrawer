#if DEBUG && !os(visionOS)
    // ViewInspector isn't linked on visionOS (APPLE_ONLY_PACKAGE_EXCLUDED_PLATFORMS in
    // scripts/modules.py), so these run on every other platform the core's tests run on.
    @testable import DebugDrawer
    import SwiftUI
    import Testing
    import ViewInspector

    @MainActor
    @Suite("Confirmation button", .timeLimit(.minutes(1)))
    struct ConfirmationButtonTests {
        @Test("The confirm step's Cancel cancels and runs nothing else")
        func stepCancel() throws {
            var actual: [String] = []
            let expected = ["cancel"]
            let sut = DrawerConfirmationStep(title: "Delete All", question: "Delete all 12 cookies?") {
                actual.append("cancel")
            } confirm: {
                actual.append("confirm")
            }

            try sut.inspect().find(button: "Cancel").tap()

            #expect(actual == expected)
        }

        @Test("The confirm step's destructive button confirms")
        func stepConfirm() throws {
            var actual: [String] = []
            let expected = ["confirm"]
            let sut = DrawerConfirmationStep(title: "Delete All", question: "Delete all 12 cookies?") {
                actual.append("cancel")
            } confirm: {
                actual.append("confirm")
            }

            try sut.inspect().find(button: "Delete All").tap()

            #expect(actual == expected)
        }

        @Test("The confirm step shows its question and labels both buttons")
        func stepLabels() throws {
            let expectedQuestion = "Delete all 12 cookies?"
            let expectedLabels = ["Cancel Delete All", "Delete All"]
            let sut = DrawerConfirmationStep(title: "Delete All", question: expectedQuestion) {} confirm: {}

            let inspected = try sut.inspect()
            let question = try inspected.find(ViewType.Text.self).string()
            let actual = try inspected.findAll(ViewType.Button.self).map { try $0.accessibilityLabel().string() }

            #expect(question == expectedQuestion)
            #expect(actual == expectedLabels)
        }

        // ViewInspector calls onExitCommand on the Mac only; tvOS's Menu button reaches the same
        // modifier.
        #if os(macOS)
            @Test("Escape (the Mac's exit command, tvOS's Menu button) cancels the confirm step")
            func stepMenuCancels() throws {
                var actual: [String] = []
                let expected = ["cancel"]
                let sut = DrawerConfirmationStep(title: "Delete All", question: "Delete all 12 cookies?") {
                    actual.append("cancel")
                } confirm: {
                    actual.append("confirm")
                }

                try sut.inspect().find(ViewType.VStack.self).callOnExitCommand()

                #expect(actual == expected)
            }
        #endif

        @Test("An accessibility label names what the action acts on, on the button and both of the step's buttons")
        func customLabel() throws {
            let expectedButton = "Delete Key apiBaseURL"
            let expectedStep = ["Cancel Delete Key apiBaseURL", "Delete Key apiBaseURL"]
            let sut = DebugDrawerConfirmationButton("Delete Key", question: "Delete apiBaseURL?", accessibilityLabel: expectedButton) {}
            let step = DrawerConfirmationStep(title: "Delete Key", question: "Delete apiBaseURL?", accessibilityLabel: expectedButton) {} confirm: {}

            let actualButton = try sut.inspect().find(ViewType.Button.self).accessibilityLabel().string()
            let actualStep = try step.inspect().findAll(ViewType.Button.self).map { try $0.accessibilityLabel().string() }

            #expect(actualButton == expectedButton)
            #expect(actualStep == expectedStep)
        }

        @Test("Before it is pressed the button is labelled with its title and says it asks first")
        func buttonLabel() throws {
            let expectedLabel = "Reset"
            let expectedHint = "Asks before it runs"
            let sut = DebugDrawerConfirmationButton("Reset", question: "Reset the app's state?") {}

            let button = try sut.inspect().find(ViewType.Button.self)

            #expect(try button.accessibilityLabel().string() == expectedLabel)
            #expect(try button.accessibilityHint().string() == expectedHint)
        }

        #if os(macOS)
            // The button's own state changes, so it is hosted and inspected through its
            // Inspection hook, which the test target conforms on the Mac (InspectionEmissary.swift).
            @Test("Pressing the button asks the question and runs nothing until it is confirmed")
            func pressAsksFirst() async throws {
                var runs = 0
                let expectedQuestion = "Delete all 12 cookies?"
                let sut = DebugDrawerConfirmationButton("Delete All", question: expectedQuestion) { runs += 1 }

                try await ViewHosting.host(sut) {
                    try await sut.inspection.inspect { view in
                        try view.find(button: "Delete All").tap()
                    }
                    try await sut.inspection.inspect { view in
                        let question = try view.find(ViewType.Text.self).string()
                        #expect(question == expectedQuestion)
                        #expect(runs == 0)
                        try view.find(ViewType.Button.self) { try $0.accessibilityLabel().string() == "Delete All" }.tap()
                    }
                    try await sut.inspection.inspect { view in
                        let titles = try view.findAll(ViewType.Text.self).map { try $0.string() }
                        #expect(titles == ["Delete All"])
                    }
                }

                #expect(runs == 1)
            }

            @Test("Cancelling the question runs nothing and puts the button back")
            func cancelRunsNothing() async throws {
                var runs = 0
                let sut = DebugDrawerConfirmationButton("Delete All", question: "Delete all 12 cookies?") { runs += 1 }

                try await ViewHosting.host(sut) {
                    try await sut.inspection.inspect { view in
                        try view.find(button: "Delete All").tap()
                    }
                    try await sut.inspection.inspect { view in
                        try view.find(button: "Cancel").tap()
                    }
                    try await sut.inspection.inspect { view in
                        let titles = try view.findAll(ViewType.Text.self).map { try $0.string() }
                        #expect(titles == ["Delete All"])
                    }
                }

                #expect(runs == 0)
            }

            @Test("In BuildingPluginViews.md's example, Clear Cache clears only once confirmed")
            func documentedExample() async throws {
                var clears = 0
                let expectedQuestion = "Delete every cached image? They download again when next shown."
                let example = ImageCacheView { clears += 1 }
                let sut = try example.inspect().find(DebugDrawerConfirmationButton.self).actualView()

                try await ViewHosting.host(sut) {
                    try await sut.inspection.inspect { view in
                        try view.find(button: "Clear Cache").tap()
                    }
                    try await sut.inspection.inspect { view in
                        let question = try view.find(ViewType.Text.self).string()
                        #expect(question == expectedQuestion)
                        #expect(clears == 0)
                        try view.find(ViewType.Button.self) { try $0.accessibilityLabel().string() == "Clear Cache" }.tap()
                    }
                }

                #expect(clears == 1)
            }
        #endif
    }
#endif
