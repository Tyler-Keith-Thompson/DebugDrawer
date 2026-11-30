#if DEBUG
    import SwiftUI

    extension View {
        /// Styles the toggles in this view as switches where the platform has that style, and
        /// leaves the platform's default style elsewhere.
        ///
        /// tvOS adds `SwitchToggleStyle` in tvOS 18, above the package's tvOS 17 floor; there the
        /// default style is the focusable button tvOS draws for every toggle.
        @ViewBuilder
        func switchToggleStyle() -> some View {
            #if os(tvOS)
                if #available(tvOS 18, *) {
                    toggleStyle(.switch)
                } else {
                    self
                }
            #else
                toggleStyle(.switch)
            #endif
        }
    }
#endif
