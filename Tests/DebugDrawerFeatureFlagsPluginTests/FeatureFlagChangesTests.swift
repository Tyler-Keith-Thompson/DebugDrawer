#if DEBUG
    import Combine
    @testable import DebugDrawerFeatureFlagsPlugin
    import Testing

    @MainActor
    @Suite(.timeLimit(.minutes(1)))
    struct FeatureFlagChangesTests {
        /// Stands in for the drawer a store is installed in.
        private static let drawer = ObjectIdentifier(FeatureFlagChangesTests.self)

        @Test("A change the provider reports while installed makes the store publish, and its rows read the new value")
        func changeRedraws() async {
            let (changes, reportChange) = AsyncStream<Void>.makeStream()
            let provider = FakeFeatureFlagProvider([FeatureFlag(key: "payments", liveValue: .bool(true), detail: "On")])
            provider.changeStream = changes
            let sut = FeatureFlagStore(provider: provider, storage: FakeFeatureFlagOverrideStorage())
            sut.install(in: Self.drawer)
            let (published, publish) = AsyncStream<Void>.makeStream()
            let subscription = sut.objectWillChange.sink { publish.yield() }
            defer { subscription.cancel() }
            let expectedControls: [FeatureFlagRowState.Control] = [.toggle(false)]
            let expectedDetails: [String?] = ["Off while payments is tripped"]

            provider.flagList = [FeatureFlag(key: "payments", liveValue: .bool(false), detail: "Off while payments is tripped")]
            reportChange.yield()
            var iterator = published.makeAsyncIterator()
            await iterator.next()

            let actual = sut.rows
            sut.uninstall(from: Self.drawer)
            #expect(actual.map(\.control) == expectedControls)
            #expect(actual.map(\.detail) == expectedDetails)
        }

        @Test("Once the last drawer removes the plugin, the store stops reading the provider's changes, which ends the stream")
        func uninstallEndsStream() async {
            let (changes, reportChange) = AsyncStream<Void>.makeStream()
            let (terminated, terminate) = AsyncStream<Void>.makeStream()
            reportChange.onTermination = { _ in terminate.yield() }
            let provider = FakeFeatureFlagProvider()
            provider.changeStream = changes
            let sut = FeatureFlagStore(provider: provider, storage: FakeFeatureFlagOverrideStorage())
            sut.install(in: Self.drawer)

            sut.uninstall(from: Self.drawer)
            var iterator = terminated.makeAsyncIterator()
            let actual: Void? = await iterator.next()

            #expect(actual != nil)
        }

        @Test("A provider that doesn't implement changes reports none: the default stream finishes at once")
        func defaultFinishes() async {
            let sut = AppFlags()
            var count = 0

            for await _ in sut.changes {
                count += 1
            }

            #expect(count == 0)
        }
    }
#endif
