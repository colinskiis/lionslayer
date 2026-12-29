"""Start an isolated relay, cut power during combat, resume the last shared save."""
import argparse
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import time

from verify_coop import ROOT, prepare


def start(port=0, grace=3):
    relay = subprocess.Popen(["node", ROOT / "relay/server.mjs"], stdout=subprocess.PIPE,
                             text=True, env=dict(os.environ, GRACE_SECONDS=str(grace), PORT=str(port),
                                                 HOST="127.0.0.1", TRUST_PROXY="0"))
    line = relay.stdout.readline()
    if not line:
        raise RuntimeError("Relay startup failed. Install relay dependencies first.")
    return relay, int(line.strip().split(":")[-1])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shots", type=Path, help="Render all clients and save screenshots here")
    parser.add_argument("--players", type=int, choices=(2, 3, 4), default=2)
    args = parser.parse_args()
    if args.shots:
        args.shots.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="lion-recover-") as tmp:
        folder = Path(tmp)
        jobs = {}
        relay, port = start()
        try:
            for slot in range(args.players):
                game = folder / str(slot)
                prepare(game)
                shutil.copy2(ROOT / "tools/verify_online_recovery.gd", game / "tools")
                flags = ["--audio-driver", "Dummy", "--resolution", "1280x720"] if args.shots else ["--headless"]
                with (game / "output").open("w") as log:
                    jobs[game] = subprocess.Popen(
                        ["godot", *flags, "--path", game, "--script", "res://tools/verify_online_recovery.gd"],
                        env=dict(os.environ, LS_SLOT=str(slot), LS_COUNT=str(args.players), LS_CAMPAIGN="",
                                 LS_ROLE="guest" if slot else "host", LS_ROOM=tmp, LS_SYNC_DIR=tmp,
                                 LS_SHOTS=str(args.shots.resolve()) if args.shots else "",
                                 LS_RELAY_URL=f"ws://127.0.0.1:{port}/v1"), stdout=log, stderr=subprocess.STDOUT)
            stop = folder / "stop"
            deadline = time.monotonic() + 90
            while not stop.exists():
                if time.monotonic() > deadline or any(job.poll() is not None or
                        "ERROR:" in (path/"output").read_text() for path, job in jobs.items()):
                    raise RuntimeError("Party failed before combat")
                time.sleep(0.1)
            relay.kill()
            relay.wait()
            time.sleep(4)
            relay, _ = start(port)
            (folder / "restarted").touch()
            for game, job in jobs.items():
                job.wait(timeout=60)
                text = (game / "output").read_text()
                if job.returncode or "ERROR:" in text or "RECOVERY PASS" not in text or "COOP PASS" not in text:
                    raise RuntimeError("Failed to recover")
        finally:
            for game, job in jobs.items():
                if job.poll() is None:
                    job.kill()
                    job.wait()
                print((game / "output").read_text()[-1800:])
            relay.terminate()
            relay.wait()


if __name__ == "__main__":
    main()
