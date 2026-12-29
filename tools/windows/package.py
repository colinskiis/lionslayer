"""Build a portable x64 ZIP using Godot and matching standard export templates."""
import os
import re
import shutil
import subprocess
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def godot(*args):
    result = subprocess.run(
        [os.environ.get("GODOT", "godot"), "--headless", "--path", ROOT, *args],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8", errors="replace",
    )
    if result.returncode or "ERROR:" in result.stdout:
        raise SystemExit(result.stdout[-6000:] or "Godot failed")


def build_helper(app):
    pin = (ROOT / "tools/macos/update.pub").read_text().strip()
    subprocess.run(
        ["go", "build", "-trimpath", "-buildvcs=false",
         "-ldflags", f"-s -w -H=windowsgui -X main.publicKey={pin}",
         "-o", app / "LionUpdater.exe", "."],
        cwd=ROOT / "tools/windows/updater", check=True,
        env=dict(os.environ, GOOS="windows", GOARCH="amd64", CGO_ENABLED="0"),
    )
    goroot = subprocess.check_output(["go", "env", "GOROOT"], text=True).strip()
    shutil.copyfile(Path(goroot) / "LICENSE", app / "Go-License.txt")


def main():
    project = (ROOT / "project.godot").read_text(encoding="utf-8")
    version = re.search(r'^config/version="([\d.]+)"', project, re.M).group(1)
    output = ROOT / "build" / f"v{version}"
    output.mkdir(parents=True, exist_ok=True)
    destination = output / "Lion-Slayer-Windows-x64.zip"
    with tempfile.TemporaryDirectory(dir=output) as tmp:
        work = Path(tmp)
        (work / ".gdignore").touch()
        app = work / "Lion Slayer"
        app.mkdir()
        build_helper(app)
        (app / "Version.txt").write_text(version + "\n", encoding="ascii")
        godot("--editor", "--import")
        godot("--export-release", "Windows Desktop", app / "Lion Slayer.exe")
        godot("--script", "res://tools/windows/licenses.gd", "--", app / "Godot-Licenses.txt")
        for name in ("Lion Slayer.exe", "Lion Slayer.pck", "Godot-Licenses.txt", "LionUpdater.exe"):
            if not (app / name).stat().st_size:
                raise SystemExit(f"Empty {name}")
        archive = work / destination.name
        with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=3) as package:
            for path in sorted(app.iterdir()):
                package.write(path, path.relative_to(work))
            package.write(ROOT / "MUSIC_PLAN.md", "Lion Slayer/Music-Credits.md")
            package.write(ROOT / "tools/windows/Readme.txt", "Lion Slayer/Readme.txt")
        archive.replace(destination)
    print(destination)


if __name__ == "__main__":
    main()
