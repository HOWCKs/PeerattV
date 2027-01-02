import tempfile
import unittest
from pathlib import Path

from patch_android_runtime import (
    copy_diagnostics_sources,
    patch_main,
    patch_splash,
)


class PatchAndroidRuntimeTest(unittest.TestCase):
    def test_splash_removes_tasks_probe_and_preflights_native_library(self) -> None:
        source = (
            "  protected void startXBMC()\n"
            "  {\n"
            "    // Run @APP_NAME@\n"
            "    Intent intent = getIntent();\n"
            "  }\n"
            "  @Override\n"
            "  public void onCreate(Bundle savedInstanceState)\n"
            "  {\n"
            "    super.onCreate(savedInstanceState);\n"
            "    // Check if @APP_NAME@ is not already running\n"
            "    activityManager.getRunningTasks(Integer.MAX_VALUE);\n"
            "    mStateMachine.sendEmptyMessage(Checking);\n"
            "  }\n"
        )
        patched = patch_splash(source)
        self.assertNotIn("getRunningTasks", patched)
        self.assertIn("mStateMachine.sendEmptyMessage(Checking);", patched)
        self.assertIn("SecurityException", patched)
        self.assertIn("PeerattNativeDiagnostics.initialize(this);", patched)
        self.assertIn('System.loadLibrary("@APP_NAME_LC@")', patched)
        self.assertIn("catch (LinkageError error)", patched)
        self.assertIn("kodi_native_load", patched)
        self.assertIn("showErrorDialog", patched)

    def test_main_adds_overlay_and_preserves_super_before_early_return(self) -> None:
        source = (
            "public class Main {\n"
            "  public XBMCMainView mMainView = null;\n"
            "  void onCreate() {\n"
            '    System.loadLibrary("@APP_NAME_LC@");\n'
            "    super.onCreate(savedInstanceState);\n"
            "    mVideoLayout.addView(mMainView, layoutParams);\n"
            "  }\n"
            "}\n"
        )
        patched = patch_main(source)
        self.assertIn("KodiDiagnosticsOverlay diagnosticsOverlay", patched)
        self.assertIn("new KodiDiagnosticsOverlay(this)", patched)
        self.assertIn("PeerattNativeDiagnostics.initialize(this);", patched)
        self.assertIn("catch (LinkageError error)", patched)
        self.assertIn("peerattNativeLoadFailed", patched)
        self.assertLess(
            patched.index("super.onCreate"),
            patched.index("if (peerattNativeLoadFailed)"),
        )
        self.assertLess(
            patched.index("if (peerattNativeLoadFailed)"),
            patched.index("return;"),
        )

    def test_diagnostics_sources_are_copied_into_kodi_src(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            kodi_src = root / "kodi-src"
            kodi_src.mkdir()
            java_dir = (
                root
                / "peerattv"
                / "android"
                / "app"
                / "src"
                / "main"
                / "java"
                / "com"
                / "howcks"
                / "peerattv"
            )
            java_dir.mkdir(parents=True)
            names = ("PeerattNativeDiagnostics.java", "KodiDiagnosticsOverlay.java")
            for name in names:
                (java_dir / name).write_text(name, encoding="utf-8")

            copy_diagnostics_sources(kodi_src, root / "peerattv")

            for name in names:
                self.assertEqual((kodi_src / name).read_text(encoding="utf-8"), name)

    def test_diagnostics_copy_fails_closed_when_source_is_missing(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            kodi_src = root / "kodi-src"
            kodi_src.mkdir()
            with self.assertRaises(ValueError):
                copy_diagnostics_sources(kodi_src, root / "peerattv")

    def test_patch_fails_closed_when_upstream_marker_changes(self) -> None:
        with self.assertRaises(ValueError):
            patch_splash("public class Splash {}")
        with self.assertRaises(ValueError):
            patch_main("public class Main {}")


if __name__ == "__main__":
    unittest.main()
