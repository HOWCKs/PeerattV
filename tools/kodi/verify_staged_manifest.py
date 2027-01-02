#!/usr/bin/env python3
"""Verify the staged manifest before compiling the combined APK."""

from __future__ import annotations

import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from xml.dom import minidom

ANDROID_URI = "http://schemas.android.com/apk/res/android"
ANDROID = f"{{{ANDROID_URI}}}"


def verify_android_prefixes(path: Path) -> None:
    """Match the qualified attribute lookup used by Flutter's XML parser."""
    document = minidom.parse(str(path))
    for element in document.getElementsByTagName("*"):
        for attribute in element.attributes.values():
            if attribute.namespaceURI == ANDROID_URI:
                expected = f"android:{attribute.localName}"
                if attribute.name != expected:
                    raise ValueError(
                        f"Android attribute {attribute.name!r} must use {expected!r}; "
                        "another prefix is not read by Flutter"
                    )


def verify(path: Path) -> None:
    verify_android_prefixes(path)
    root = ET.parse(path).getroot()
    app = root.find("application")
    if app is None:
        raise ValueError("manifest has no application element")
    if app.get(ANDROID + "label") != "BurnTV":
        raise ValueError("PeerattV application label must be BurnTV")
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
    main_activity = launchers[0]
    leanback_filters = [
        intent_filter
        for intent_filter in main_activity.findall("intent-filter")
        if any(
            category.get(ANDROID + "name")
            == "android.intent.category.LEANBACK_LAUNCHER"
            for category in intent_filter.findall("category")
        )
    ]
    if not leanback_filters:
        raise ValueError("PeerattV MainActivity must include LEANBACK_LAUNCHER")
    if not app.get(ANDROID + "banner"):
        raise ValueError("PeerattV application must define a TV banner")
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
