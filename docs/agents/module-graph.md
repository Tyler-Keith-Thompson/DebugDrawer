# Changing the module graph

How to add each kind of target or package to `scripts/modules.py`. After any change:
`just modules`, `just test` (which runs `//:package_swift_test`) and `just spm`.

## Modules and test targets

- Add a module: a row in `MODULES` (name, group, description, dependencies), then `just modules`.
- Add a test target: a row in `TEST_TARGETS`. A target with a `Performance/` directory of Swift
  sources must be listed in `PERFORMANCE_TESTS`, and the reverse.
- Add a test helper (shared checks several test targets run): a row in `TEST_HELPERS`. It is a
  testonly library visible only to `//Tests/...`, which no module may list.
- Run a test target in the iOS simulator as well: a row in `TESTED_PLATFORMS["iOS"]`, then
  `just modules`. It runs through `//tools:ios_test_runner` in a new simulator, hosted by
  `tools/test_host`, without the packages `BAZEL_TESTED_PLATFORM_EXCLUDED_PACKAGES` names. Leave
  the template's `SIMULATOR_TESTS` empty: its runner links every Apple-only package and has no
  such exclusions. The iOS apps are the hand-written ones under `Example/`, so the template's
  `--ios` option doesn't apply.
- Run a test target in the visionOS, tvOS or watchOS simulator as well: a row in that platform's
  `TESTED_PLATFORMS` list, testing only modules `EXTRA_PLATFORMS` lists for it, then
  `just modules`. It runs as `//Tests/<Target>:<Target>_<platform>` through
  `//tools:<platform>_test_runner` in a new simulator. Leave the template's
  `WATCH_SIMULATOR_TESTS`, `TVOS_SIMULATOR_TESTS`, `VISIONOS_SIMULATOR_TESTS` and
  `HOSTED_SIMULATOR_TESTS` empty: `TESTED_PLATFORMS` does their job here, and `--watchos`, `--tvos`
  and `--visionos` aren't on.
- Build a module for visionOS, tvOS or watchOS as well: its name in that platform's
  `EXTRA_PLATFORMS` list, with every module it depends on, then `just modules`. Bazel builds it
  for the simulator through a `<platform>_build_test` beside its library, and `just build-spm`
  builds its scheme there. For Mac Catalyst, list it in `CATALYST_MODULES`, and a test target in
  `CATALYST_TESTS`.
- Give a test target an environment variable under `bazel test` (an integration test that runs
  only when `TEST_DATABASE_URL` is set, say): its name and the variables in `TEST_ENVIRONMENT`
  (`{"<Target>Tests": ["TEST_DATABASE_URL"]}`), then `just modules`. Bazel strips the test
  environment; the generator writes the names as `env_inherit` on that target's `swift_test`, its
  Performance one and its simulator `ios_unit_test`, so only those targets see the variable and
  only their cached results depend on it. Not `--test_env` in `.bazelrc`, which hands it to every
  test. SwiftPM passes the whole environment already. `check()` refuses a name that isn't a test
  target.
- Compile a target with a Swift language feature (`@_extern(c)` needs `Extern` on Swift 6.4): the
  module or test target's name and the features in `EXPERIMENTAL_FEATURES` or `UPCOMING_FEATURES`
  (`{"<Module>": ["Extern"]}`), then `just modules`. Package.swift gets
  `.enableExperimentalFeature` or `.enableUpcomingFeature` in the target's `swiftSettings`, beside
  MOCKING's define, and never `unsafeFlags`, which would stop other packages depending on this
  one. Bazel gets the matching `-enable-experimental-feature` or `-enable-upcoming-feature` in
  `copts`,
  and `//:package_swift_test` fails while the two disagree. A test target's speed-reliant target
  takes its features. Only the target named compiles with them, so a module that uses one in its
  implementation alone asks nothing of its dependents. `check()` refuses a name that isn't a module
  or test target, and a feature listed twice or under both tables. A release compiler refuses an
  experimental feature that isn't available in production, so build with Xcode's toolchain after
  adding one.
- Add an executable: a row in `EXECUTABLES` (name, description, dependencies). It holds only
  `@main`; its code lives in a module, where tests reach it.
- Add a dynamic library (C code that must be an image of its own, loaded at launch, such as
  `DebugDrawerDiskIOInterposer`'s dyld interposing tuples): a row in `DYNAMIC_LIBRARIES`. It is a
  `.dynamic` product in SwiftPM and a dylib in Bazel; only test targets and apps link it, and a
  module that uses it finds its functions with `dlsym`.
- Run an executable from a test (one that starts a child process, sends it a signal and reads its
  output): the test target's name and the executables in `TEST_EXECUTABLES`
  (`{"<Target>Tests": ["<Executable>"]}`), then `just modules`. Bazel puts each in the target's
  swift_test runfiles (`data`) and sets a variable named after it to its path there (`env`);
  SwiftPM builds it beside the test bundle, where a test that finds no variable looks. A mutant's
  target passes the variable on, and the child inherits the mutant's switch, so `just mutate`
  reaches the code it runs.
  `check()` refuses a name that isn't a test target or an executable, and a simulator-only target.
- Add an example module (a demo app's views, a sample server's routes): a row in `MODULES` and its
  name in `EXAMPLE_MODULES`, then `just modules`. It builds and tests like any module, but has no
  library product, umbrella import or DocC archive, so neither it nor its dependencies ship. Only
  executables, test targets and other example modules may depend on it (`check()` enforces it).
- Offer a module on its own but not through `import DebugDrawer` (a test-support back end, such as
  an in-memory store adopters use in their tests): its name in `NON_UMBRELLA_MODULES` too, then
  `just modules`. It keeps its library product and DocC archive; only the umbrella leaves it out.
  The umbrella catalog's topic list is hand-written: list it there under a heading of its own, not
  among the production modules.
- A library module that imports Swift Testing (a helper adopters add to their test targets: a
  custom `Trait`, an assertion that records an `Issue`): its name in `TESTING_MODULES` and
  `NON_UMBRELLA_MODULES` too, then `just modules`. Bazel finds Testing only on the developer search
  paths, which rules_swift gives testonly targets alone; the generator gives them to its
  `swift_library` and its docs' symbol graph. A module that depends on it must be listed too, and no
  executable may (`check()` enforces both).

## Packages

- Add an external package: a row in `PACKAGES`, its `swiftpkg_<identity>` repository in
  `MODULE.bazel`'s `use_repo`, then `just modules` and `just resolve`. A library target takes
  no DI framework, Mockable or other macro package, and a plugin only OSLogClient for Console
  (AGENTS.md, `## DebugDrawer`); tests use hand-written fakes.
- A package whose main module takes the project's name (`import DebugDrawer` is the library
  itself) lists it in `MODULES`; the generator then writes no umbrella.
- A package only Apple platforms build (Objective-C, a wrapper of an Apple framework) goes in
  `APPLE_ONLY_PACKAGES` too. Package.swift declares it only on an Apple host, since SwiftPM builds
  every declared package's plugins and an Apple-only package's may not build on Linux, and links
  its products on Apple platforms only. So the targets still build on Linux, and the code that uses
  them sits under `#if canImport(...)`.
- A module that builds on a platform where one of its dependencies doesn't (the sidecar kit on
  watchOS, without Console, Network and the Hang Detector): list the dependency for it in
  `PLATFORM_CONDITIONAL_DEPENDENCIES`. Package.swift then links it with `.target(name:condition:)`
  and Bazel in a `select`, on the platforms that build it, and the code that uses it sits under
  `#if canImport(...)`. Xcode builds a package target's whole dependency closure and filters only
  edges that carry a condition, so the generator also conditions that dependency's own
  dependencies that don't build there (`closure_conditions()`: the Console plugin's OSLogClient,
  the Network plugin's DebugDrawerNetwork), on the dependency's platforms.
