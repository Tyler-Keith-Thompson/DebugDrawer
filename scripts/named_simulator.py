#!/usr/bin/env python3
"""The simulator a SwiftPM recipe or `just run` uses by name, made when no simulator has that name.

Usage:
    python3 scripts/named_simulator.py udid <platform> <name>

`platform` is xcodebuild's (iOS, visionOS, tvOS, watchOS) and `name` a device name such as
VISIONOS_DEVICE's "Apple Vision Pro". It prints the UDID of the available simulator with that name
on the platform's newest runtime that has one. When there is none, as on a Mac whose default
simulators were deleted or never made for a new runtime, it makes one: the device type called
`name` on the newest installed runtime of the platform that supports it. When no installed runtime
has that device type, it exits naming the runtime to install.

It never deletes a simulator. The recipes call it only when no *_DESTINATION override is set.
"""

import json
import subprocess
import sys

# simctl lists visionOS runtimes under the platform name xrOS.
RUNTIME_PLATFORMS = {"iOS": {"iOS"}, "visionOS": {"visionOS", "xrOS"}, "tvOS": {"tvOS"}, "watchOS": {"watchOS"}}


# The same ordering as scripts/ios_simulator.py's; each script stays standalone, as Bazel runs
# each one's test with only its own file.
def version_key(runtime):
    return tuple(int(part) for part in runtime["version"].split(".") if part.isdigit())


def platform_runtimes(runtimes, platform):
    """The platform's available runtimes, newest first."""
    if platform not in RUNTIME_PLATFORMS:
        raise SystemExit(f"Unknown simulator platform {platform}: use one of {', '.join(RUNTIME_PLATFORMS)}")
    matching = [
        runtime
        for runtime in runtimes["runtimes"]
        if runtime.get("platform") in RUNTIME_PLATFORMS[platform] and runtime.get("isAvailable")
    ]
    return sorted(matching, key=version_key, reverse=True)


def existing(devices, runtimes, platform, name):
    """The UDID of the available simulator called `name` on the platform's newest runtime with one, or None."""
    for runtime in platform_runtimes(runtimes, platform):
        for device in devices["devices"].get(runtime["identifier"], []):
            if device["name"] == name and device.get("isAvailable", False):
                return device["udid"]
    return None


def creation(runtimes, platform, name):
    """The (runtime, device type) identifiers to make a simulator called `name` from.

    Raises SystemExit naming the runtime to install when no installed runtime has the device type.
    """
    for runtime in platform_runtimes(runtimes, platform):
        for device_type in runtime.get("supportedDeviceTypes", []):
            if device_type["name"] == name:
                return runtime["identifier"], device_type["identifier"]
    raise SystemExit(
        f"No simulator is called {name}, and no installed {platform} runtime has that device type: "
        f"install the {platform} simulator runtime (Xcode's Components settings, or "
        f"`xcodebuild -downloadPlatform {platform}`), or name another device"
    )


def simctl(*arguments):
    return subprocess.run(["xcrun", "simctl", *arguments], check=True, capture_output=True, text=True).stdout


def listing(kind):
    return json.loads(simctl("list", kind, "-j"))


def main(arguments):
    if len(arguments) != 3 or arguments[0] != "udid":
        raise SystemExit(__doc__)
    _, platform, name = arguments
    runtimes = listing("runtimes")
    udid = existing(listing("devices"), runtimes, platform, name)
    if udid is None:
        runtime, device_type = creation(runtimes, platform, name)
        udid = simctl("create", name, device_type, runtime).strip()
        print(f"Made simulator {udid} ({name}, {runtime})", file=sys.stderr)
    print(udid)


if __name__ == "__main__":
    main(sys.argv[1:])
