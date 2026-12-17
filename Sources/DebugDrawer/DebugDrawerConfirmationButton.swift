import SwiftUI

/// A destructive button that asks before it runs: pressed, it gives way to its question, with
/// Cancel and the button's title again to confirm, in place where the button was.
///
/// Put it where a destructive button goes, at the trailing edge of a ``DebugDrawerActionRow``:
///
/// ```swift
/// DebugDrawerActionRow {
///     Button("Refresh", action: refresh)
/// } trailing: {
///     DebugDrawerConfirmationButton("Delete All", question: "Delete all 12 cookies? They can't be brought back.") {
///         deleteAll()
///     }
/// }
/// ```
///
/// The question is drawn in the plugin's own view, so it works wherever the drawer draws a
/// plugin. With focus in it, Escape on the Mac cancels; on tvOS focus moves to Cancel when the
/// question shows, and the remote's Menu button cancels. On watchOS, and at accessibility text
/// sizes, the two buttons stack.
///
/// The type exists in every build so a plugin's body compiles unchanged in release, where it
/// draws nothing.
public struct DebugDrawerConfirmationButton: View {
    let title: String
    let question: String
    let accessibilityLabel: String
    let action: @MainActor () -> Void
    #if DEBUG
        @State private var isConfirming = false
        let inspection = Inspection<Self>() // from/for ViewInspector.
    #endif

    /// A destructive button that runs `action` only once the question it asks is confirmed.
    ///
    /// - Parameters:
    ///   - title: The button's title, which names the action ("Delete All"); the confirming
    ///     button takes it too.
    ///   - question: What the step asks, saying what the action will remove ("Delete all 12
    ///     cookies?").
    ///   - accessibilityLabel: What VoiceOver reads for the button and the confirming button,
    ///     naming what the action acts on when the title alone doesn't ("Delete Key apiBaseURL");
    ///     Cancel reads "Cancel" before it. `nil` reads the title.
    ///   - action: The destructive action, run once when confirmed and never on Cancel.
    public init(
        _ title: String,
        question: String,
        accessibilityLabel: String? = nil,
        action: @escaping @MainActor () -> Void
    ) {
        self.title = title
        self.question = question
        self.accessibilityLabel = accessibilityLabel ?? title
        self.action = action
    }

    public var body: some View {
        #if DEBUG
            content
        #else
            EmptyView()
        #endif
    }
}

#if DEBUG
    extension DebugDrawerConfirmationButton {
        private var content: some View {
            Group {
                if isConfirming {
                    DrawerConfirmationStep(title: title, question: question, accessibilityLabel: accessibilityLabel) {
                        isConfirming = false
                    } confirm: {
                        isConfirming = false
                        action()
                    }
                } else {
                    Button(title, role: .destructive) { isConfirming = true }
                        .debugDrawerButtonStyle(.destructive)
                        .accessibilityLabel(accessibilityLabel)
                        .accessibilityHint("Asks before it runs")
                }
            }
            .onReceive(inspection.notice) { inspection.visit(self, $0) }
        }
    }

    /// The question a ``DebugDrawerConfirmationButton`` asks, with Cancel and the destructive
    /// button that confirms it.
    struct DrawerConfirmationStep: View {
        let title: String
        let question: String
        var accessibilityLabel: String?
        let cancel: () -> Void
        let confirm: () -> Void
        @ScaledMetric(relativeTo: .body) private var gap = DrawerSpacing.actionGap
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize
        #if os(tvOS)
            @FocusState private var isCancelFocused: Bool
        #endif

        var body: some View {
            VStack(alignment: .leading, spacing: gap) {
                Text(question)
                    .debugDrawerFont(.body)
                    .fixedSize(horizontal: false, vertical: true)
                buttons
            }
            #if os(macOS) || os(tvOS)
                // Escape on the Mac and Menu on tvOS cancel the question before they reach the
                // overlay's own handler, which would close the drawer with the question open.
                .onExitCommand(perform: cancel)
            #endif
            #if os(tvOS)
                // Focus starts on the safe choice.
                .focusSection()
                .defaultFocus($isCancelFocused, true)
                .onAppear { isCancelFocused = true }
            #endif
        }

        @ViewBuilder private var buttons: some View {
            // watchOS's column is too narrow for two buttons side by side, and so is the drawer's
            // at accessibility text sizes, where side by side they would break their titles.
            #if os(watchOS)
                VStack(alignment: .leading, spacing: gap) { cancelButton; confirmButton }
            #else
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: gap) { cancelButton; confirmButton }
                } else {
                    HStack(spacing: gap) { cancelButton; confirmButton }
                }
            #endif
        }

        private var cancelButton: some View {
            Button("Cancel", action: cancel)
                .debugDrawerButtonStyle(.secondary)
                .accessibilityLabel("Cancel \(accessibilityLabel ?? title)")
            #if os(tvOS)
                .focused($isCancelFocused)
            #endif
        }

        private var confirmButton: some View {
            Button(title, role: .destructive, action: confirm)
                .debugDrawerButtonStyle(.destructive)
                .accessibilityLabel(accessibilityLabel ?? title)
        }
    }
#endif
