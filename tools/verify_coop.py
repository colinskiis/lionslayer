"""Run Lion Slayer LAN, Nearby or online co-op tests with disposable profiles."""
from pathlib import Path
import argparse
import getpass
import os
import secrets
import shutil
import subprocess
import tempfile
import time

from coop_proxy import relay_proxy

ROOT = Path(__file__).resolve().parents[1]


def prepare(project, ip="127.0.0.1", port=28764):
    for folder in ("scripts", "scenes"):
        shutil.copytree(ROOT / folder, project / folder)
    shutil.copy2(ROOT / "project.godot", project)
    (project / "tools").mkdir()
    shutil.copy2(ROOT / "tools/verify_coop.gd", project / "tools")
    shutil.copy2(ROOT / "tools/playtest_campaign.gd", project / "tools")
    for directory in ("assets", ".godot"):
        (project / directory).symlink_to(ROOT / directory, target_is_directory=True)
    (project / "isolated_saves").mkdir()
    for name in ("RunState", "Compendium", "AudioManager"):
        path = project / f"scripts/core/{name}.gd"
        path.write_text(path.read_text().replace("user://", "res://isolated_saves/"))
    # Advertise only to this test machine, even for a local interface test.
    path = project / "scripts/coop/Coop.gd"
    path.write_text(path.read_text().replace("user://", "res://isolated_saves/")
                    .replace('"255.255.255.255"', '"127.0.0.1"')
                    .replace('peer.set_bind_ip("0.0.0.0")', f'peer.set_bind_ip("{ip}")')
                    .replace('const PORT := 28764', f'const PORT := {port}'))


def tag_choices(path):
    # Preserve the live buttons and offer order for the existing campaign bot.
    for name, key, line, indent in (
        ("BlessingScreen", "opt", "btn.accessibility_name = opt.label", 1),
        ("EventScreen", "choice", 'btn.text = choice["label"]', 2),
    ):
        script = path / f"scripts/screens/{name}.gd"
        code = script.read_text()
        if line not in code:
            raise RuntimeError(f"Missing {name} button metadata hook")
        script.write_text(code.replace(line, f'btn.set_meta("playtest_option", {key})\n' + '\t' * indent + line))


def monitor(folder, jobs, args):
    timeout = args.timeout or (1800 if args.campaign else 240 if args.online else 160)
    deadline = time.monotonic() + timeout
    room = folder / "room1"
    announced = False
    while True:
        if args.slot == 0 and not announced and room.exists():
            code = room.read_text().strip()
            if len(code) == 10:
                with open("/dev/tty", "w") as terminal:
                    print("Private room code", code, file=terminal, flush=True)
                announced = True
        outputs = {name: (folder / name / "test.log").read_text(errors="replace") for name in jobs}
        for name, job in jobs.items():
            if job.poll() or "ERROR:" in outputs[name] or "SCRIPT ERROR" in outputs[name]:
                raise RuntimeError(f"{name} failed")
        if all(job.returncode is not None for job in jobs.values()):
            break
        if time.monotonic() > deadline:
            raise TimeoutError(f"co-op exceeded {timeout}s")
        time.sleep(0.15)

    reference = None
    snapshots = {}
    for name in jobs:
        output = (folder / name / "test.log").read_text()
        print(name, output)
        if "COOP PASS" not in output or "ERROR:" in output:
            raise RuntimeError(f"{name} failed")
        if args.campaign:
            records = 0
            for line in output.splitlines():
                if line.startswith("SEAT "):
                    records += 1
                    _, floor, hero, digest = line.split()
                    key = floor, hero
                    if name == "host":
                        if key in snapshots:
                            raise RuntimeError("Duplicate host inventory record")
                        snapshots[key] = digest
                    elif args.slot is None and snapshots.pop(key, None) != digest:
                        raise RuntimeError(f"{name} disagrees with host about {hero} on floor {floor}")
            shared = [line for line in output.splitlines() if line.startswith(("CHECKPOINT ", "BATTLE ", "OUTCOME "))]
            seats = args.players if name == "host" else 1
            if records != seats * sum(line.startswith("CHECKPOINT ") for line in shared):
                raise RuntimeError(f"{name} has incomplete inventory records")
            if not shared or not shared[-1].startswith("OUTCOME ") or not any(s.startswith("BATTLE ") for s in shared):
                raise RuntimeError(f"{name} did not play a campaign")
        else:
            shared = [line.split()[2:] for line in output.splitlines() if line.startswith("ACT GIVER ")]
            if [act for act, _ in shared] != ["2", "3", "4", "5"]:
                raise RuntimeError(f"{name} missed an act blessing: {shared}")
        if reference is not None and shared != reference:
            raise RuntimeError(f"{name} diverged from the host")
        reference = shared
    if args.campaign and args.slot is None:
        # The host adds one row for itself and each guest at every checkpoint.
        # Guest rows above consume their corresponding host records.
        expected = sum(line.startswith("CHECKPOINT ") for line in reference)
        if not expected or len(snapshots) != expected or any(hero != "tiger" for _, hero in snapshots):
            raise RuntimeError("Incomplete inventory comparison")
        battles = sum(line.startswith("BATTLE ") for line in reference)
        print(f"MATCH {args.players} players, {expected} checkpoints, {battles} battles, "
              f"{expected * (args.players-1)} guest inventories, {reference[-1].split()[1]}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--players", type=int, choices=(2, 3, 4), default=2)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--local-ip", default="127.0.0.1")
    mode.add_argument("--nearby", type=Path, help="Path to the compiled LionNearby Mac helper")
    mode.add_argument("--online", metavar="URL", help="Online relay endpoint e.g. ws://127.0.0.1:8787/v1")
    mode.add_argument("--quick-host", type=Path, metavar="APP", help="Open a real temporary public tunnel with a Mac app's bundled helpers")
    parser.add_argument("--campaign", action="store_true", help="Play real encounters with the campaign bot")
    parser.add_argument("--rooms", type=int, default=0, help="Save after this many rooms (default entire campaign)")
    parser.add_argument("--slot", type=int, help="Run one online campaign participant independently (0 hosts)")
    parser.add_argument("--code", help="Private room code from --slot 0")
    parser.add_argument("--lag-ms", type=int, default=0, help="One-way delay per relay link (local campaigns)")
    parser.add_argument("--jitter-ms", type=int, default=0, help="Random +/- variation per TCP chunk")
    parser.add_argument("--cut-after", type=float, default=0, help="Cut one TCP link after N connected seconds")
    parser.add_argument("--timeout", type=int, help="Wall clock limit in seconds")
    args = parser.parse_args()
    if args.quick_host:
        if not args.campaign or args.slot is not None:
            parser.error("Use --quick-host with --campaign and all players on this machine")
        binaries = args.quick_host.resolve(strict=True) / "Contents/MacOS"
        for helper in ("Lion-node", "Lion-tunnel"):
            (binaries / helper).resolve(strict=True)
    if args.slot is not None and (not args.online or not args.campaign or not 0 <= args.slot < args.players):
        parser.error("--slot requires --online, --campaign and a slot in 0..players-1")
    if args.slot and not args.code:
        args.code = getpass.getpass("Private room code: ").strip()
    if bool(args.slot) != bool(args.code):
        parser.error("Supply --code only for standalone guests")
    if args.rooms < 0 or (args.rooms and not args.campaign):
        parser.error("--rooms requires --campaign and a positive room count")
    faults = (args.lag_ms, args.jitter_ms, args.cut_after)
    if any(faults) and (not args.online or not args.campaign or min(faults) < 0):
        parser.error("Network faults require --online, --campaign and nonnegative values")
    if not (ROOT / ".godot/global_script_class_cache.cfg").exists():
        subprocess.run(["godot", "--headless", "--path", str(ROOT), "--import"], check=True)
    with relay_proxy(args.online, *faults) as relay, tempfile.TemporaryDirectory(prefix="lion-coop-") as temp:
        jobs = {}
        port = 30000 + 3 * secrets.randbelow(5000)
        folder = Path(temp)
        if args.code:
            (folder / "room1").write_text(args.code.strip())
        try:
            for slot in (range(args.players) if args.slot is None else [args.slot]):
                role = f"guest{slot}" if slot else "host"
                path = folder / role
                prepare(path, args.local_ip, port)
                if args.quick_host:
                    script = path / "scripts/coop/QuickHost.gd"
                    script.write_text(script.read_text().replace(
                        'OS.get_executable_path().get_base_dir()', 'OS.get_environment("LS_TEST_BIN")'))
                if args.campaign:
                    tag_choices(path)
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
                                 LS_HELPER=str(helper) if args.nearby else "",
                                 LS_CAMPAIGN=str(args.rooms) if args.campaign else "",
                                 LS_TEST_BIN=str(binaries) if args.quick_host else "",
                                 LS_RELAY_URL=relay or "", LS_ROOM=temp if args.nearby or args.online or args.quick_host else ""),
                        stdout=log, stderr=subprocess.STDOUT, text=True)
            monitor(folder, jobs, args)
        except Exception:
            for name in jobs:
                print(name, (folder / name / "test.log").read_text(errors="replace")[-2500:], flush=True)
            raise
        finally:
            for job in jobs.values():
                if job.poll() is None:
                    job.kill()
                    job.wait()


if __name__ == "__main__":
    main()
