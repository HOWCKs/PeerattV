#!/usr/bin/env python3
"""Stage PeerattV diagnostics Java sources in Kodi's generated Android src."""

from __future__ import annotations

import argparse
import shutil
from pathlib import Path

REQUIRED_SOURCES = ("PeerattNativeDiagnostics.java", "KodiDiagnosticsOverlay.java")


def stage(source_dir: Path, peerattv_root: Path) -> None:
    """Copy required classes after CMake generation and before `make apk`.

    Kodi's Install.cmake generates only its explicitly listed Java files.
    `make apk` then deletes xbmc/java and repopulates it from this src folder.
    """
    if not source_dir.is_dir():
        raise ValueError(f"Kodi generated Android source directory does not exist: {source_dir}")
    java_dir = (
        peerattv_root
        / "android"
        / "app"
        / "src"
        / "main"
        / "java"
        / "com"
        / "howcks"
        / "peerattv"
    )
    for name in REQUIRED_SOURCES:
        source = java_dir / name
        if not source.is_file():
            raise ValueError(f"Required diagnostics source is missing: {source}")
        shutil.copy2(source, source_dir / name)
        print(f"Staged diagnostics source in Kodi build: {source_dir / name}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--peerattv-root", type=Path, required=True)
    args = parser.parse_args()
    try:
        stage(args.source.resolve(), args.peerattv_root.resolve())
    except (OSError, ValueError) as error:
        parser.exit(1, f"Kodi diagnostics staging failed: {error}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
