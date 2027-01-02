import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path
from xml.dom import minidom

from integrate_android import APP_PACKAGE, stage
from verify_staged_manifest import verify

ANDROID = "{http://schemas.android.com/apk/res/android}"
ROOT = Path(__file__).resolve().parents[2]


class IntegrateAndroidTest(unittest.TestCase):
    def make_kodi_project(self, root: Path, package: str = APP_PACKAGE) -> Path:
        project = root / "kodi"
        package_dir = project / "java" / Path(*package.split("."))
        package_dir.mkdir(parents=True)
        (package_dir / "Main.java").write_text(f"package {package}; class Main {{}}")
        (package_dir / "Splash.java").write_text(f"package {package}; class Splash {{}}")
        lib = project / "lib" / "arm64-v8a"
        lib.mkdir(parents=True)
        (lib / "libkodi.so").write_bytes(b"test-native-library")
        (lib / "libpeerattv_diagnostics.so").write_bytes(b"test-diagnostics")
        (project / "assets" / "addons").mkdir(parents=True)
        (project / "res" / "values").mkdir(parents=True)
        (project / "res" / "values" / "colors.xml").write_text(
            '<resources><style name="AppTheme"/></resources>'
        )
        (project / "AndroidManifest.xml").write_text(
            """<manifest xmlns:android="http://schemas.android.com/apk/res/android">
              <application android:label="Kodi">
                <activity android:name=".Splash" android:exported="true">
                  <intent-filter>
                    <action android:name="android.intent.action.MAIN" />
                    <category android:name="android.intent.category.LAUNCHER" />
                  </intent-filter>
                </activity>
                <activity android:name=".Main" android:exported="true" />
              </application>
            </manifest>"""
        )
        return project

    def test_stages_one_flutter_launcher_and_isolated_kodi(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            project = self.make_kodi_project(root)
            output = root / "output"
            stage(project, ROOT, output)

            manifest_path = output / "src" / "main" / "AndroidManifest.xml"
            self.assertTrue(manifest_path.is_file())
            manifest = ET.parse(manifest_path).getroot()
            embedding_versions = [
                item.get(ANDROID + "value")
                for item in manifest.iter("meta-data")
                if item.get(ANDROID + "name") == "flutterEmbedding"
            ]
            self.assertIn("2", embedding_versions)
            self.assertNotIn("1", embedding_versions)

            # Flutter 3.24 reads these literal qualified attribute names, not
            # just the namespace URI.  A generated ns0 prefix would fail there.
            document = minidom.parse(str(manifest_path))
            embedding = next(
                item
                for item in document.getElementsByTagName("meta-data")
                if item.getAttribute("android:name") == "flutterEmbedding"
            )
            self.assertEqual(embedding.getAttribute("android:value"), "2")

            activities = manifest.find("application").findall("activity")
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
            self.assertEqual(len(launchers), 1)
            self.assertEqual(launchers[0].get(ANDROID + "name"), ".MainActivity")
            self.assertTrue(
                any(
                    category.get(ANDROID + "name")
                    == "android.intent.category.LEANBACK_LAUNCHER"
                    for intent_filter in launchers[0].findall("intent-filter")
                    for category in intent_filter.findall("category")
                )
            )
            self.assertEqual(
                manifest.find("application").get(ANDROID + "label"),
                "BurnTV",
            )
            self.assertEqual(
                manifest.find("application").get(ANDROID + "banner"),
                "@drawable/tv_banner",
            )
            self.assertTrue(
                (output / "java/com/howcks/peerattv/KodiDiagnosticsOverlay.java").is_file()
            )
            self.assertTrue(
                (output / "java/com/howcks/peerattv/PeerattNativeDiagnostics.java").is_file()
            )
            self.assertTrue(
                (output / "lib/arm64-v8a/libpeerattv_diagnostics.so").is_file()
            )
            for name in (".Splash", ".Main"):
                activity = next(
                    item for item in activities if item.get(ANDROID + "name") == name
                )
                self.assertEqual(activity.get(ANDROID + "process"), ":kodi")
                self.assertEqual(activity.get(ANDROID + "exported"), "false")
                self.assertEqual(len(activity.findall("intent-filter")), 0)

            verify(manifest_path)
            self.assertTrue((output / "build.gradle").is_file())
            self.assertIn(
                "applicationId 'com.howcks.peerattv'",
                (output / "build.gradle").read_text(),
            )
            self.assertFalse((output / "build.gradle.kts").exists())
            self.assertTrue(
                (output / "src/main/kotlin/com/howcks/peerattv/MainActivity.kt").is_file()
            )
            self.assertTrue(
                (output / "src/main/res/mipmap-xxhdpi/peerattv_ic_launcher.png").is_file()
            )

    def test_rejects_missing_native_diagnostics_library(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            project = self.make_kodi_project(root)
            (project / "lib/arm64-v8a/libpeerattv_diagnostics.so").unlink()
            with self.assertRaisesRegex(ValueError, "libpeerattv_diagnostics"):
                stage(project, ROOT, root / "output")

    def test_rejects_kodi_generated_with_another_package(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            project = self.make_kodi_project(root, package="org.xbmc.kodi")
            with self.assertRaisesRegex(ValueError, "APP_PACKAGE"):
                stage(project, ROOT, root / "output")

    def test_rejects_non_android_prefix_for_flutter_attributes(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            project = self.make_kodi_project(root)
            output = root / "output"
            stage(project, ROOT, output)
            manifest_path = output / "src" / "main" / "AndroidManifest.xml"
            namespaced = manifest_path.read_text()
            manifest_path.write_text(
                namespaced.replace("xmlns:android=", "xmlns:ns0=").replace(
                    "android:", "ns0:"
                )
            )
            with self.assertRaisesRegex(ValueError, "must use.*android:"):
                verify(manifest_path)


if __name__ == "__main__":
    unittest.main()
