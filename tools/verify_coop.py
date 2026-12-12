"""Run the two-process LAN smoke test with disposable profiles."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def prepare(project):
    for folder in ("scripts", "scenes"):
        shutil.copytree(ROOT / folder, project / folder)
    shutil.copy2(ROOT / "project.godot", project)
    (project / "tools").mkdir()
    shutil.copy2(ROOT / "tools/verify_coop.gd", project / "tools")
    for directory in ("assets", ".godot"):
        (project / directory).symlink_to(ROOT / directory, target_is_directory=True)
    (project / "isolated_saves").mkdir()
    for name in ("RunState", "Compendium", "AudioManager"):
        path = project / f"scripts/core/{name}.gd"
        path.write_text(path.read_text().replace("user://", "res://isolated_saves/"))
    # Test on loopback alone, without advertising on the local network.
    path = project / "scripts/coop/Coop.gd"
    path.write_text(path.read_text().replace('"255.255.255.255"', '"127.0.0.1"')
                    .replace('if peer.create_server', 'peer.set_bind_ip("127.0.0.1")\n\tif peer.create_server'))


def main():
    with tempfile.TemporaryDirectory(prefix="lion-coop-") as temp:
        jobs = {}
        try:
            for role in ("host", "guest"):
                path = Path(temp) / role
                prepare(path)
                jobs[role] = subprocess.Popen(
                    ["godot", "--headless", "--path", str(path), "--script", "res://tools/verify_coop.gd"],
                    env=dict(os.environ, LS_ROLE=role), stdout=subprocess.PIPE,
                    stderr=subprocess.STDOUT, text=True)
            for role, job in jobs.items():
                output, _ = job.communicate(timeout=90)
                print(role, output)
                if job.returncode or "SCRIPT ERROR" in output or "COOP PASS" not in output:
                    raise RuntimeError(f"{role} failed")
        finally:
            for job in jobs.values():
                if job.poll() is None:
                    job.kill()
                    job.wait()


if __name__ == "__main__":
    main()
