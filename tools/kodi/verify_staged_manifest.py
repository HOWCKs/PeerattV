#!/usr/bin/env python3
"""Verify the staged manifest before compiling the combined APK."""

from __future__ import annotations

import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ANDROID = "{http://schemas.android.com/apk/res/android}"


def verify(path: Path) -> None:
    root = ET.parse(path).getroot()
    app = root.find("application")
    if app is None:
        raise ValueError("manifest has no application element")
    embedding_versions = [
        item.get(ANDROID + "value")
        for item in root.iter("meta-data")
        if item.get(ANDROID + "name") == "flutterEmbedding"
    ]
    if "1" in embedding_versions or "2" not in embedding_versions:
        raise ValueError(
            "manifest must contain Flutter embedding v2 "
            "(flutterEmbedding android:value=\"2\")"
        )
    activities = app.findall("activity")
    launchers = [
        activity
        for activity in activities
        if any(
            category.get(ANDROID + "name")
            == "android.intent.category.LAUNCHER"
            for intent_filter in activity.findall("intent-filter")
            for category in intent_filter.findall("category")
        )
    ]
    if len(launchers) != 1 or launchers[0].get(ANDROID + "name") != ".MainActivity":
        raise ValueError("PeerattV MainActivity must be the only launcher")
    for name in (".Splash", ".Main"):
        matches = [
            activity
            for activity in activities
            if activity.get(ANDROID + "name") == name
        ]
        if len(matches) != 1:
            raise ValueError(f"expected one Kodi {name} activity")
        activity = matches[0]
        if activity.get(ANDROID + "process") != ":kodi":
            raise ValueError(f"Kodi {name} is not isolated in :kodi")
        if activity.get(ANDROID + "exported") != "false":
            raise ValueError(f"Kodi {name} must not be exported")
        if activity.findall("intent-filter"):
            raise ValueError(f"Kodi {name} must not have an intent filter")
    print("Manifest verification passed: one Flutter launcher; Kodi isolated in :kodi")


def main() -> int:
    if len(sys.argv) != 2:
        print(f"usage: {sys.argv[0]} ANDROID_MANIFEST", file=sys.stderr)
        return 2
    try:
        verify(Path(sys.argv[1]))
    except (OSError, ValueError, ET.ParseError) as error:
        print(f"manifest verification failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
