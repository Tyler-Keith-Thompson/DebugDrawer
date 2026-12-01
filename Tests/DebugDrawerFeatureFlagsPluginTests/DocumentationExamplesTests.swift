// OverridingFeatureFlags.md's change-reporting example, verbatim, so the guide cannot drift from
// the code.

#if DEBUG
    import Combine
    @testable import DebugDrawerFeatureFlagsPlugin
    import Testing

    // OverridingFeatureFlags.md
    final class FetchedFlags: FeatureFlagProvider {
        private var live: [String: FeatureFlagValue] = [:]
        private var overrides: [String: FeatureFlagValue] = [:]
        private var changeContinuation: AsyncStream<Void>.Continuation?

        var changes: AsyncStream<Void> {
            let (stream, continuation) = AsyncStream<Void>.makeStream()
            changeContinuation = continuation
            return stream
        }

        /// Called when the flag service's fetch lands.
        func fetchCompleted(_ values: [String: FeatureFlagValue]) {
            live = values
            changeContinuation?.yield()
        }

        func flags() -> [FeatureFlag] {
            live.sorted { $0.key < $1.key }.map { FeatureFlag(key: $0.key, liveValue: $0.value) }
        }

        func currentValue(forKey key: String) -> FeatureFlagValue? {
            overrides[key] ?? live[key]
        }

        func setOverride(_ value: FeatureFlagValue, forKey key: String) {
            overrides[key] = value
        }

        func clearOverride(forKey key: String) {
            overrides[key] = nil
        }
    }

    @MainActor
    @Suite("Documentation examples", .timeLimit(.minutes(1)))
    struct DocumentationExamplesTests {
        /// Stands in for the drawer a store is installed in.
        private static let drawer = ObjectIdentifier(DocumentationExamplesTests.self)

        @Test("Reporting changes: a fetch that lands after the plugin is installed again redraws the rows with its values")
        func fetchedFlagsRedraw() async {
            let provider = FetchedFlags()
            let sut = FeatureFlagStore(provider: provider, storage: FakeFeatureFlagOverrideStorage())
            sut.install(in: Self.drawer)
            sut.uninstall(from: Self.drawer)
            sut.install(in: Self.drawer)
            let (published, publish) = AsyncStream<Void>.makeStream()
            let subscription = sut.objectWillChange.sink { publish.yield() }
            defer { subscription.cancel() }
            let expected: [FeatureFlagRowState.Control] = [.number(0.2), .toggle(true)]

            provider.fetchCompleted(["new-checkout": .bool(true), "discount": .number(0.2)])
            var iterator = published.makeAsyncIterator()
            await iterator.next()

            let actual = sut.rows.map(\.control)
            sut.uninstall(from: Self.drawer)
            #expect(actual == expected)
        }
    }
#endif
