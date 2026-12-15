"""Run the real builder only in disposable checkouts, including release tests."""
from hashlib import sha256
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = Path("tools/build_release.py")
NAME = "WootyLockpicking"
TOC = NAME + ".toc"
EXTRAS = {"README.txt", "BETA-CHECKLIST.txt", "LICENSE-Wooty.txt", "Bindings.xml",
          "Media/video-play.tga", "Media/wooty-lock.tga", "Media/wootywoot.tga",
          "Sounds/wooty-woot.mp3"}


class BuildTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name) / "renamed checkout"
        lines = (ROOT / TOC).read_text(encoding="utf-8").splitlines()
        version = next(line.split()[-1] for line in lines if line.startswith("## Version:"))
        self.target = self.root / "dist" / f"{NAME}-{version}-forever.zip"
        self.files = {TOC, *EXTRAS, *(line for line in lines if line.endswith(".lua"))}
        for name in [*self.files, SCRIPT, "tests/validate_exports.py",
                     *(p.relative_to(ROOT) for p in (ROOT / "tests").glob("*.lua"))]:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / name, path)

    def run_build(self, *args, succeeds=True):
        result = subprocess.run([sys.executable, str(self.root / SCRIPT), *args],
                                cwd=self.root.parent, capture_output=True, text=True,
                                encoding="utf-8", errors="replace")
        output = result.stdout + result.stderr
        self.assertEqual(result.returncode == 0, succeeds, output)
        return output

    def test_development(self):
        lua = os.getenv("LUA") or shutil.which("lua") or shutil.which("texlua")
        output = self.run_build("--lua", lua)
        self.assertIn("Seven CSVs verified", output)
        self.assertFalse(self.target.parent.exists())

    def test_package(self):
        for name in [".local/agent-pack/AGENTS.md", ".git/config", ".env", "personal.ini",
                     "tests/private.txt", "tools/notes.txt", "Media/spare.tga", "dist/old.zip"]:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"excluded")
        output = self.run_build("--release")
        self.assertEqual(sorted(p.name for p in self.target.parent.iterdir()),
                         sorted(["old.zip", self.target.name]))
        self.assertIn(sha256(self.target.read_bytes()).hexdigest(), output)
        with ZipFile(self.target) as package:
            self.assertIsNone(package.testzip())
            self.assertEqual(sorted(package.namelist()), sorted(f"{NAME}/{f}" for f in self.files))
            for name in self.files:
                self.assertEqual(package.read(f"{NAME}/{name}"), (self.root / name).read_bytes())

    def test_existing_release(self):
        self.target.parent.mkdir()
        self.target.write_bytes(b"previous build")
        output = self.run_build("--release", succeeds=False)
        self.assertIn("already exists", output)
        self.assertEqual(self.target.read_bytes(), b"previous build")

    def test_invalid_inputs(self):
        for name, change in [(TOC, lambda s: s + "\nStart.lua\n"),
                             (TOC, lambda s: s.replace("Core.lua", "../Core.lua")),
                             ("Updates.lua", lambda s: s.replace('{"', '{"0.', 1)),
                             ("Bindings.xml", lambda s: "<Bindings>"),
                             ("README.txt", lambda s: s + "\n/Users/Example/Private/file.txt"),
                             ("Core.lua", lambda s: s + '\n-- api_key = "dummy-test-value"')]:
            with self.subTest(name=name):
                path = self.root / name
                original = path.read_bytes()
                try:
                    path.write_bytes(change(original.decode("utf-8")).encode("utf-8"))
                    output = self.run_build("--release", succeeds=False)
                    self.assertNotIn("dummy-test-value", output)
                    self.assertFalse(self.target.exists())
                finally:
                    path.write_bytes(original)
        (self.root / "Sounds/wooty-woot.mp3").unlink()
        self.run_build("--release", succeeds=False)
        self.assertFalse(self.target.exists())


if __name__ == "__main__":
    unittest.main()
