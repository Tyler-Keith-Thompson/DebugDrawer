"""Tests of how scripts/named_simulator.py picks the simulator a SwiftPM recipe or `just run` uses
by name: an existing one reused, else the device type on the newest runtime that has it, else an
error naming the runtime to install."""

import importlib.machinery
import importlib.util
import os
import unittest

RUNFILES = os.getcwd()
SCRIPT = os.path.join(RUNFILES, "scripts", "named_simulator.py")

loader = importlib.machinery.SourceFileLoader("named_simulator", SCRIPT)
specification = importlib.util.spec_from_loader("named_simulator", loader)
named_simulator = importlib.util.module_from_spec(specification)
loader.exec_module(named_simulator)

VISION_PRO = {"name": "Apple Vision Pro", "identifier": "Apple-Vision-Pro"}
APPLE_TV = {"name": "Apple TV 4K (4th generation)", "identifier": "Apple-TV-4K-4th-generation-4K"}
IPHONE = {"name": "iPhone 18 Pro", "identifier": "iPhone-18-Pro"}


def runtime(identifier, version, types, platform, available=True):
    return {"identifier": identifier, "version": version, "platform": platform, "isAvailable": available, "supportedDeviceTypes": types}


def device(name, udid, available=True):
    return {"name": name, "udid": udid, "isAvailable": available}


class ExistingTests(unittest.TestCase):
    RUNTIMES = {"runtimes": [
        runtime("xrOS-27-1", "27.1", [VISION_PRO], "xrOS"),
        runtime("xrOS-27-2", "27.2", [VISION_PRO], "xrOS"),
        runtime("iOS-27-2", "27.2", [IPHONE], "iOS"),
    ]}

    def test_reuses_the_one_on_the_newest_runtime(self):
        devices = {"devices": {
            "xrOS-27-1": [device("Apple Vision Pro", "OLDER")],
            "xrOS-27-2": [device("Apple Vision Pro", "NEWER")],
        }}

        actual = named_simulator.existing(devices, self.RUNTIMES, "visionOS", "Apple Vision Pro")

        self.assertEqual(actual, "NEWER")

    def test_none_when_no_simulator_has_the_name(self):
        devices = {"devices": {"xrOS-27-2": [device("bazel-visionos-test-Apple-Vision-Pro-27.2", "BAZEL")]}}

        actual = named_simulator.existing(devices, self.RUNTIMES, "visionOS", "Apple Vision Pro")

        self.assertIsNone(actual)

    def test_none_when_there_are_no_devices(self):
        devices = {"devices": {}}

        actual = named_simulator.existing(devices, self.RUNTIMES, "visionOS", "Apple Vision Pro")

        self.assertIsNone(actual)

    def test_skips_an_unavailable_one(self):
        devices = {"devices": {
            "xrOS-27-1": [device("Apple Vision Pro", "WORKING")],
            "xrOS-27-2": [device("Apple Vision Pro", "BROKEN", available=False)],
        }}

        actual = named_simulator.existing(devices, self.RUNTIMES, "visionOS", "Apple Vision Pro")

        self.assertEqual(actual, "WORKING")

    def test_ignores_another_platforms_simulator_of_that_name(self):
        devices = {"devices": {"iOS-27-2": [device("Apple Vision Pro", "ON_IOS")]}}

        actual = named_simulator.existing(devices, self.RUNTIMES, "visionOS", "Apple Vision Pro")

        self.assertIsNone(actual)

    def test_ignores_one_on_a_runtime_that_is_gone(self):
        devices = {"devices": {"xrOS-26-0": [device("Apple Vision Pro", "ORPHAN")]}}

        actual = named_simulator.existing(devices, self.RUNTIMES, "visionOS", "Apple Vision Pro")

        self.assertIsNone(actual)


class CreationTests(unittest.TestCase):
    def test_the_device_type_on_the_newest_runtime_that_has_it(self):
        runtimes = {"runtimes": [
            runtime("tvOS-26-2", "26.2", [APPLE_TV], "tvOS"),
            runtime("tvOS-27-2", "27.2", [APPLE_TV], "tvOS"),
            runtime("tvOS-27-10", "27.10", [APPLE_TV], "tvOS", available=False),
            runtime("tvOS-28-0", "28.0", [], "tvOS"),
            runtime("iOS-28-0", "28.0", [APPLE_TV], "iOS"),
        ]}

        actual = named_simulator.creation(runtimes, "tvOS", "Apple TV 4K (4th generation)")

        self.assertEqual(actual, ("tvOS-27-2", "Apple-TV-4K-4th-generation-4K"))

    def test_versions_compare_as_numbers(self):
        runtimes = {"runtimes": [
            runtime("iOS-27-9", "27.9", [IPHONE], "iOS"),
            runtime("iOS-27-10", "27.10", [IPHONE], "iOS"),
        ]}

        actual = named_simulator.creation(runtimes, "iOS", "iPhone 18 Pro")

        self.assertEqual(actual[0], "iOS-27-10")

    def test_visionos_runtimes_are_listed_as_xros(self):
        runtimes = {"runtimes": [runtime("xrOS-27-2", "27.2", [VISION_PRO], "xrOS")]}

        actual = named_simulator.creation(runtimes, "visionOS", "Apple Vision Pro")

        self.assertEqual(actual, ("xrOS-27-2", "Apple-Vision-Pro"))

    def test_no_runtime_with_the_device_type_names_the_runtime_to_install(self):
        runtimes = {"runtimes": [runtime("iOS-27-2", "27.2", [IPHONE], "iOS")]}

        with self.assertRaises(SystemExit) as raised:
            named_simulator.creation(runtimes, "watchOS", "Apple Watch Series 12 (46mm)")

        message = str(raised.exception)
        self.assertIn("install the watchOS simulator runtime", message)
        self.assertIn("xcodebuild -downloadPlatform watchOS", message)
        self.assertIn("Apple Watch Series 12 (46mm)", message)

    def test_an_unknown_platform_says_so(self):
        runtimes = {"runtimes": []}

        with self.assertRaises(SystemExit) as raised:
            named_simulator.creation(runtimes, "macOS", "Mac")

        self.assertIn("Unknown simulator platform macOS", str(raised.exception))


if __name__ == "__main__":
    unittest.main()
