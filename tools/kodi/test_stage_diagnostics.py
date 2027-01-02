import tempfile
import unittest
from pathlib import Path

from stage_diagnostics import REQUIRED_SOURCES, stage


class StageDiagnosticsTest(unittest.TestCase):
    def test_copies_required_classes_into_generated_kodi_src(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            generated_src = root / "kodi-build/src"
            generated_src.mkdir(parents=True)
            java_dir = (
                root
                / "peerattv/android/app/src/main/java/com/howcks/peerattv"
            )
            java_dir.mkdir(parents=True)
            for name in REQUIRED_SOURCES:
                (java_dir / name).write_text(name, encoding="utf-8")

            stage(generated_src, root / "peerattv")

            for name in REQUIRED_SOURCES:
                self.assertEqual(
                    (generated_src / name).read_text(encoding="utf-8"), name
                )

    def test_fails_closed_when_a_required_class_is_missing(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            generated_src = root / "kodi-build/src"
            generated_src.mkdir(parents=True)
            java_dir = (
                root
                / "peerattv/android/app/src/main/java/com/howcks/peerattv"
            )
            java_dir.mkdir(parents=True)
            (java_dir / REQUIRED_SOURCES[0]).write_text("present", encoding="utf-8")

            with self.assertRaises(ValueError):
                stage(generated_src, root / "peerattv")


if __name__ == "__main__":
    unittest.main()
