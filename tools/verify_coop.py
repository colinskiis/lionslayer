"""Run the 2–4 player LAN smoke test with disposable profiles."""
from pathlib import Path
import argparse
import os
import secrets
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def prepare(project, ip="127.0.0.1", port=28764):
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
    # Advertise only to this test machine, even for a local interface test.
    path = project / "scripts/coop/Coop.gd"
    path.write_text(path.read_text().replace('"255.255.255.255"', '"127.0.0.1"')
                    .replace('peer.set_bind_ip("0.0.0.0")', f'peer.set_bind_ip("{ip}")')
                    .replace('const PORT := 28764', f'const PORT := {port}'))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--players", type=int, choices=(2, 3, 4), default=2)
    parser.add_argument("--local-ip", default="127.0.0.1")
    parser.add_argument("--nearby", type=Path, help="Path to the compiled LionNearby Mac helper")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="lion-coop-") as temp:
        jobs = {}
        # Concurrent sessions need separate game, discovery and helper ports.
        port = 30000 + 3 * secrets.randbelow(5000)
        try:
            for slot in range(args.players):
                role = f"guest{slot}" if slot else "host"
                path = Path(temp) / role
                prepare(path, args.local_ip, port)
                if args.nearby:
                    helper = args.nearby.resolve(strict=True)
                    script = path / "scripts/coop/Coop.gd"
                    script.write_text(script.read_text().replace(
                        'OS.get_executable_path().get_base_dir().path_join("LionNearby")',
                        'OS.get_environment("LS_HELPER")'))
                with (path / "test.log").open("w") as log:
                    jobs[role] = subprocess.Popen(
                        ["godot", "--headless", "--path", str(path), "--script", "res://tools/verify_coop.gd"],
                        env=dict(os.environ, LS_ROLE="guest" if slot else "host", LS_SLOT=str(slot),
                                 LS_COUNT=str(args.players), LS_IP=args.local_ip, LS_SYNC_DIR=temp,
                                 LS_HELPER=str(helper) if args.nearby else "", LS_ROOM=temp if args.nearby else ""), stdout=log,
                        stderr=subprocess.STDOUT, text=True)
            party_givers = None
            for role, job in jobs.items():
                try:
                    job.wait(timeout=160)
                finally:
                    for name in jobs:
                        if job.returncode is None or job.returncode:
                            print(name, (Path(temp)/name/"test.log").read_text()[-1800:], flush=True)
                output = (Path(temp)/role/"test.log").read_text()
                print(role, output)
                if job.returncode or "ERROR:" in output or "COOP PASS" not in output:
                    raise RuntimeError(f"{role} failed")
                givers = [line.split()[2:] for line in output.splitlines() if line.startswith("ACT GIVER ")]
                if [act for act, _ in givers] != ["2", "3", "4", "5"]:
                    raise RuntimeError(f"{role} missed an act blessing: {givers}")
                if party_givers is not None and givers != party_givers:
                    raise RuntimeError(f"{role} saw different blessing givers: {givers} vs {party_givers}")
                party_givers = givers
        finally:
            for job in jobs.values():
                if job.poll() is None:
                    job.kill()
                    job.wait()


if __name__ == "__main__":
    main()
