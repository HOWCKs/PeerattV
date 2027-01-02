#!/usr/bin/env python3
"""Apply PeerattV diagnostics hardening to a temporary Kodi Android checkout.

The upstream xbmc repository is cloned by build-runtime.sh. This script changes
only that temporary checkout before the official Android packaging step.
"""

from __future__ import annotations

import argparse
import shutil
from pathlib import Path


SPLASH_TASKS_START = "    // Check if @APP_NAME@ is not already running\n"
SPLASH_TASKS_END = "    mStateMachine.sendEmptyMessage(Checking);\n"
SPLASH_START_XBMC = (
    "  protected void startXBMC()\n"
    "  {\n"
    "    // Run @APP_NAME@\n"
)
SPLASH_CREATE = "  @Override\n  public void onCreate(Bundle savedInstanceState)\n"
SPLASH_SUPER_CREATE = "    super.onCreate(savedInstanceState);\n"
MAIN_LOAD_LIBRARY = '    System.loadLibrary("@APP_NAME_LC@");\n'
MAIN_SUPER_CREATE = "    super.onCreate(savedInstanceState);\n"


def _replace_once(source: str, marker: str, replacement: str, label: str) -> str:
    if source.count(marker) != 1:
        raise ValueError(f"Kodi {label} marker was not found exactly once")
    return source.replace(marker, replacement, 1)


def patch_splash(source: str) -> str:
    """Harden Splash startup and persist native-load failures.

    The deprecated getRunningTasks probe can throw SecurityException on modern
    Android. The normal Splash state machine remains responsible for starting
    Main. Diagnostics is initialized before libkodi so a load/ABI error has an
    explicit, persisted cause instead of an unexplained activity closure.
    """
    start = source.find(SPLASH_TASKS_START)
    if start < 0:
        raise ValueError("Kodi Splash tasks probe marker was not found")
    end = source.find(SPLASH_TASKS_END, start)
    if end < 0:
        raise ValueError("Kodi Splash state-machine marker was not found")
    replacement = (
        "    // A consulta deprecated de tasks foi removida para evitar\n"
        "    // SecurityException em Android moderno. O estado normal continua.\n\n"
    )
    source = source[:start] + replacement + source[end:]
    source = _replace_once(
        source,
        SPLASH_SUPER_CREATE,
        SPLASH_SUPER_CREATE + "    PeerattNativeDiagnostics.initialize(this);\n",
        "Splash onCreate",
    )

    start = source.find(SPLASH_START_XBMC)
    end = source.find(SPLASH_CREATE, start)
    if start < 0 or end < 0:
        raise ValueError("Kodi Splash startXBMC method markers were not found")
    method = '''  protected void startXBMC()
  {
    PeerattNativeDiagnostics.initialize(this);
    try {
      System.loadLibrary("@APP_NAME_LC@");
    } catch (LinkageError error) {
      final String cause = "Falha ao carregar a biblioteca nativa do Kodi: " + error;
      PeerattNativeDiagnostics.record(this, "crash", "kodi_native_load", cause);
      Log.e(TAG, cause, error);
      showErrorDialog(this, "Erro ao iniciar Kodi", cause);
      return;
    }
    // Run @APP_NAME@
    Intent intent = getIntent();
    intent.setClass(this, @APP_PACKAGE@.Main.class);
    intent.addFlags(Intent.FLAG_ACTIVITY_PREVIOUS_IS_TOP);
    try {
      startActivity(intent);
      finish();
    } catch (RuntimeException error) {
      final String cause = "Falha ao abrir a Activity nativa do Kodi: " + error;
      PeerattNativeDiagnostics.record(this, "error", "kodi_activity_start", cause);
      Log.e(TAG, cause, error);
      showErrorDialog(this, "Erro ao abrir Kodi", cause);
    }
  }

'''
    return source[:start] + method + source[end:]


def patch_main(source: str) -> str:
    """Add diagnostics without changing Main's required lifecycle order."""
    source = _replace_once(
        source,
        MAIN_LOAD_LIBRARY,
        '''    PeerattNativeDiagnostics.initialize(this);
    boolean peerattNativeLoadFailed = false;
    String peerattNativeLoadCause = "";
    try {
      System.loadLibrary("@APP_NAME_LC@");
    } catch (LinkageError error) {
      peerattNativeLoadFailed = true;
      peerattNativeLoadCause = "Falha ao carregar a biblioteca nativa do Kodi: " + error;
      PeerattNativeDiagnostics.record(this, "crash", "kodi_native_load", peerattNativeLoadCause);
      Log.e(TAG, peerattNativeLoadCause, error);
    }
''',
        "Main loadLibrary",
    )
    source = _replace_once(
        source,
        MAIN_SUPER_CREATE,
        '''    super.onCreate(savedInstanceState);
    if (peerattNativeLoadFailed) {
      android.widget.Toast.makeText(
          this, peerattNativeLoadCause, android.widget.Toast.LENGTH_LONG).show();
      finish();
      return;
    }
    PeerattNativeDiagnostics.record(
        this, "info", "kodi_main", "Biblioteca nativa do Kodi carregada.");
''',
        "Main onCreate",
    )

    view_field = "  public XBMCMainView mMainView = null;\n"
    source = _replace_once(
        source,
        view_field,
        view_field + "  private KodiDiagnosticsOverlay diagnosticsOverlay = null;\n",
        "Main view field",
    )

    add_view = "    mVideoLayout.addView(mMainView, layoutParams);\n"
    overlay = '''    mVideoLayout.addView(mMainView, layoutParams);

    diagnosticsOverlay = new KodiDiagnosticsOverlay(this);
    ((android.widget.FrameLayout) findViewById(android.R.id.content))
        .addView(diagnosticsOverlay);
    diagnosticsOverlay.bringToFront();
    final String diagnosticsError = PeerattNativeDiagnostics.getLastError(this);
    diagnosticsOverlay.showStatus(
        "Ativo",
        diagnosticsError == null ? "Nenhum erro registrado." : diagnosticsError);
'''
    source = _replace_once(source, add_view, overlay, "Main video view")
    return source


def copy_diagnostics_sources(source_dir: Path, peerattv_root: Path) -> None:
    """Make diagnostics classes available to Kodi's early Gradle compile.

    Kodi's `make apk` deletes and regenerates `xbmc/java` from `xbmc/src`.
    Copying only after that step is too late: Main.java and Splash.java have
    already been patched to reference these classes.
    """
    if not source_dir.is_dir():
        raise ValueError(f"Kodi Android source directory does not exist: {source_dir}")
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
    for name in ("PeerattNativeDiagnostics.java", "KodiDiagnosticsOverlay.java"):
        source = java_dir / name
        if not source.is_file():
            raise ValueError(f"Required diagnostics source is missing: {source}")
        shutil.copy2(source, source_dir / name)
        print(f"Copied diagnostics source into Kodi packaging: {source_dir / name}")


def apply(source_dir: Path, peerattv_root: Path) -> None:
    copy_diagnostics_sources(source_dir, peerattv_root)
    patches = (
        ("Splash.java.in", patch_splash),
        ("Main.java.in", patch_main),
    )
    for filename, patch in patches:
        path = source_dir / filename
        original = path.read_text(encoding="utf-8")
        patched = patch(original)
        if patched == original:
            raise ValueError(f"Kodi patch did not change {filename}")
        path.write_text(patched, encoding="utf-8")
        print(f"Patched Kodi Android runtime: {path}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--peerattv-root", type=Path, required=True)
    args = parser.parse_args()
    try:
        apply(args.source.resolve(), args.peerattv_root.resolve())
    except (OSError, ValueError) as error:
        parser.exit(1, f"Kodi Android patch failed: {error}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
