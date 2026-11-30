#if DEBUG
    @testable import DebugDrawerNetworkPlugin
    import Foundation
    import Testing

    // These requests go through the URL protocol, which reads the process's one set of mock rules,
    // so they are part of the mock interception suite, which is serialized: no other test's rules
    // answer them. The protocol instance URLSession makes for a task holds that task (its `task`),
    // so a task that is never deallocated shows an instance that was never let go.
    extension NetworkMockInterceptionTests {
        @Test("Once its requests finish and the app's session is invalidated, no task is kept alive by the interception")
        func releasesTasks() async throws {
            let server = try RecordingServer()
            defer { server.stop() }
            let port = try await server.start()
            let configuration = URLSessionConfiguration.ephemeral
            configuration.protocolClasses = [DebugNetworkProtocol.self]
            let observer = TaskLifetimeObserver()
            let session = URLSession(configuration: configuration, delegate: observer, delegateQueue: nil)
            let url = try #require(URL(string: "http://127.0.0.1:\(port)/v1/lifetime"))
            let requestCount = 4
            for _ in 0 ..< requestCount {
                _ = try await session.data(from: url)
            }

            await observer.invalidate(session)
            // URLSession lets go of the protocol, and so of its task, on its own thread, sometimes
            // after it reports the session invalid: so the test waits for each task's
            // deallocation rather than counting the live ones then. A task kept alive never
            // arrives, and the suite's time limit fails the test.
            var released = 0
            for await _ in observer.releases {
                released += 1
                if released == requestCount { break }
            }

            let created = observer.createdCount
            #expect(created == requestCount)
            #expect(released == requestCount)
        }
    }

    /// Counts the tasks a session creates, reports each as it is deallocated, and reports when the
    /// session has been invalidated.
    private final class TaskLifetimeObserver: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        private let lock = NSLock()
        private var created = 0
        private var invalidated: CheckedContinuation<Void, Never>?

        /// One element as each task the session created is deallocated.
        let releases: AsyncStream<Void>
        private let released: AsyncStream<Void>.Continuation

        override init() {
            (releases, released) = AsyncStream.makeStream(of: Void.self)
        }

        var createdCount: Int {
            lock.withLock { created }
        }

        func urlSession(_: URLSession, didCreateTask task: URLSessionTask) {
            lock.withLock { created += 1 }
            let sentinel = DeallocationSentinel { [released] in released.yield() }
            objc_setAssociatedObject(task, &DeallocationSentinel.key, sentinel, .OBJC_ASSOCIATION_RETAIN)
        }

        /// Lets `session`'s tasks finish, invalidates it, and returns once the session says it is
        /// invalid.
        func invalidate(_ session: URLSession) async {
            await withCheckedContinuation { continuation in
                lock.withLock { invalidated = continuation }
                session.finishTasksAndInvalidate()
            }
        }

        func urlSession(_: URLSession, didBecomeInvalidWithError _: Error?) {
            let continuation = lock.withLock {
                defer { invalidated = nil }
                return invalidated
            }
            continuation?.resume()
        }
    }

    /// Runs `onDeallocation` as the object it is associated with is deallocated, which releases
    /// its associated objects.
    private final class DeallocationSentinel: Sendable {
        nonisolated(unsafe) static var key: UInt8 = 0
        private let onDeallocation: @Sendable () -> Void

        init(onDeallocation: @escaping @Sendable () -> Void) {
            self.onDeallocation = onDeallocation
        }

        deinit {
            onDeallocation()
        }
    }
#endif
