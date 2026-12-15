"""Test a staged player ZIP before making it available in dist/. Python 3.9+."""
import argparse
from hashlib import sha256
from pathlib import Path
import os
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
import zipfile

ROOT = Path(__file__).resolve().parents[1]
ADDON_NAME = "WootyLockpicking"
TOC = ROOT / f"{ADDON_NAME}.toc"
EXTRAS = ("Bindings.xml", "README.txt", "LICENSE-Wooty.txt", "BETA-CHECKLIST.txt",
          "Media/wooty-lock.tga", "Media/wootywoot.tga", "Media/video-play.tga",
          "Sounds/wooty-woot.mp3")

# Screen common accidental disclosures without printing the matched content.
PRIVATE_TEXT = re.compile(
    rb"(?:[a-z]:[\\/]+users[\\/]+|/(?:home|users)/)[^\\/\s]+[\\/]"
    rb"|[\w.+-]+@[\w.-]+\.[a-z]{2,}\b"
    rb"|-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----"
    rb"|\b(?:api[_-]?key|password|access[_-]?token|client[_-]?secret)\s*[:=]\s*['\"]?\S+",
    re.I,
)


def check(condition, message):
    if not condition:
        raise SystemExit(message)


def manifest():
    lines = TOC.read_text(encoding="utf-8").splitlines()
    versions = [x.split(":", 1)[1].strip() for x in lines if x.startswith("## Version:")]
    check(len(versions) == 1 and re.fullmatch(r"\d+\.\d+\.\d+", versions[0]),
          "Expected a single X.Y.Z version in the TOC.")
    version = versions[0]
    scripts = [x.strip() for x in lines if x.strip() and not x.lstrip().startswith("#")]
    check(scripts[-1:] == ["Start.lua"] and sorted(scripts) == sorted(p.name for p in ROOT.glob("*.lua")),
          "Every Lua module must occur once in the TOC, ending with Start.lua.")
    notes = (ROOT / "Updates.lua").read_text(encoding="utf-8")
    entries = re.findall(r'^\s*\{"([0-9][^"]*)",', notes, re.M)
    check(entries[:1] == [version] and len(set(entries)) == len(entries),
          "Make the latest Updates.lua entry match the TOC and remove duplicate versions.")
    for file in ("README.txt", "BETA-CHECKLIST.txt"):
        header = (ROOT / file).read_text(encoding="utf-8").splitlines()[0]
        check(header.split()[:3] == ["WOOTY", "LOCKPICKING", version], f"Update the version in {file}.")
    ET.parse(ROOT / "Bindings.xml")
    files = [TOC.name, *scripts, *EXTRAS]
    for name in files:
        p = ROOT / name
        check(p.is_file() and p.stat().st_size and p.resolve() == p, f"Missing or unsafe file {name}")
    return version, files


def run(*command):
    result = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, encoding="utf-8", errors="replace")
    if result.returncode:
        raise SystemExit(result.stdout)
    for line in result.stdout.splitlines():
        if "total" in line or "login checks" in line or "verified" in line or "CPU seconds" in line:
            print(line)


def test(archive, folder, files, lua):
    with zipfile.ZipFile(archive) as z:
        check(z.testzip() is None and sorted(z.namelist()) == sorted(f"{ADDON_NAME}/{n}" for n in files),
              "Archive validation failed.")
        z.extractall(folder)
    addon = (folder / ADDON_NAME).as_posix() + "/"
    csv = folder / "csv"
    csv.mkdir()
    for mode in ("fresh", "upgrade", "reload", "skip", "unknown", "combat", "fresh-combat",
                 "nonrogue", "malformed"):
        run(lua, "tests/checks.lua", addon, csv.as_posix(), "login:" + mode)
    run(lua, "tests/checks.lua", addon, csv.as_posix(), "cleanup")
    run(lua, "tests/checks.lua", addon, csv.as_posix(), "benchmark")
    run(sys.executable, "tests/validate_exports.py", csv.as_posix())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--release", action="store_true", help="Write the tested player ZIP into dist/")
    parser.add_argument("--lua", help="Path to a compatible Lua interpreter")
    args = parser.parse_args()
    check(not sys.flags.optimize, "Run without Python optimization to keep validation assertions enabled.")
    lua = args.lua or os.getenv("LUA") or shutil.which("lua") or shutil.which("texlua")
    check(lua and shutil.which(lua), "Install Lua or specify the executable with --lua.")
    version, files = manifest()
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        archive = folder / f"{ADDON_NAME}-{version}-forever.zip"
        target = ROOT / "dist" / archive.name
        if args.release:
            check(not target.exists(), f"Release already exists: {target}")
        with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as z:
            for name in sorted(files):
                data = (ROOT / name).read_bytes()
                if name.endswith((".lua", ".toc", ".xml", ".txt")):
                    check(not PRIVATE_TEXT.search(data), f"Possible private content in {name}.")
                info = zipfile.ZipInfo(f"{ADDON_NAME}/{name}", (2026, 1, 1, 0, 0, 0))
                info.create_system = 3
                info.external_attr = 0o100644 << 16
                z.writestr(info, data, compress_type=zipfile.ZIP_DEFLATED)
        test(archive, folder, files, lua)
        print(f"Verified {version}, {len(files)} files, {archive.stat().st_size} bytes")
        if args.release:
            target.parent.mkdir(exist_ok=True)
            # A second builder could have finished while this one ran its tests.
            try:
                with archive.open("rb") as source, target.open("xb") as output:
                    shutil.copyfileobj(source, output)
            except FileExistsError:
                raise SystemExit(f"Release already exists: {target}")
            print(target, sha256(target.read_bytes()).hexdigest())


if __name__ == "__main__":
    main()
