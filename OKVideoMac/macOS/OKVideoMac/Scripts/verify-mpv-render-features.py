#!/usr/bin/env python3
"""Require the macOS native playback fixes and compatible deployment target."""

import pathlib
import subprocess
import sys


def main() -> int:
    if len(sys.argv) != 2:
        print("Usage: verify-mpv-render-features.py LIBMPV", file=sys.stderr)
        return 64
    library = pathlib.Path(sys.argv[1])
    data = library.read_bytes()
    # mpv embeds its Meson configuration in the binary. Require the explicit
    # settings used by our reproducible recipe, rather than trusting the
    # recipe in the worktree while packaging an older staged dylib.
    required = ("cocoa", "gl-cocoa", "videotoolbox-gl")
    missing = [name for name in required if f"-D{name}=enabled".encode() not in data]
    disabled = [name for name in required if f"-D{name}=disabled".encode() in data]
    if missing or disabled:
        print(
            "libmpv lacks the required macOS hardware-frame interop build: "
            + ", ".join(sorted(set(missing + disabled)))
            + ". Rebuild libmpv before packaging.",
            file=sys.stderr,
        )
        return 1
    if b"Disabled GPU timer queries for Apple OpenGL." not in data:
        print("libmpv lacks the Apple OpenGL timer-query fix. Rebuild libmpv before packaging.", file=sys.stderr)
        return 1
    if b"Configured CoreAudio SInt32 channel map." not in data:
        print("libmpv lacks the CoreAudio channel-map fix. Rebuild libmpv before packaging.", file=sys.stderr)
        return 1
    # Fail before the expensive app build if an incremental native link has
    # inherited the host SDK's minimum OS instead of our deployment target.
    load_commands = subprocess.check_output(
        ["/usr/bin/otool", "-l", str(library)], text=True
    )
    command = ""
    minimums = []
    for line in load_commands.splitlines():
        parts = line.split()
        if len(parts) < 2:
            continue
        if parts[0] == "cmd":
            command = parts[1]
        elif (command == "LC_BUILD_VERSION" and parts[0] == "minos") or (
            command == "LC_VERSION_MIN_MACOSX" and parts[0] == "version"
        ):
            version = tuple(int(part) for part in parts[1].split("."))
            minimums.append(version + (0,) * (3 - len(version)))
    if not minimums or max(minimums) > (12, 0, 0):
        print("libmpv minimum OS exceeds the macOS 12.0 app target or cannot be verified.", file=sys.stderr)
        return 1
    print("libmpv macOS rendering fixes verified")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
