// ViewInspector is linked on Apple platforms only.
#if os(macOS)
    // Core's own hook, for DebugDrawerConfirmationButton, whose question is its own state. This
    // file imports core alone, so `Inspection` names core's and not the plugin's.
    @testable import DebugDrawer
    import ViewInspector

    extension Inspection: InspectionEmissary {}
#endif
