"""Run private room checks with disposable clients and no external games."""
import argparse
import os
import shutil
from pathlib import Path
import subprocess
import sys
import tempfile

from verify_coop import ROOT, prepare
from verify_online_recovery import start


def check(*args):
    print("+", *args, flush=True)
    subprocess.run(args, check=True, cwd=ROOT)


def check_menu():
    # Only the synthetic host can create a room. The game uses the guest endpoint.
    fixture = """
        import {createRelay} from './relay/server.mjs'
        const {server} = createRelay({hostPath: '/test-create'})
        server.listen(0, '127.0.0.1', () => console.log(server.address().port))
    """
    relay = subprocess.Popen(["node", "--input-type=module", "-e", fixture], cwd=ROOT,
                             text=True, stdout=subprocess.PIPE)
    try:
        url = f"ws://127.0.0.1:{int(relay.stdout.readline())}/v1"
        for profile in ("fresh", "stale", "custom"):
            with tempfile.TemporaryDirectory(prefix="lion-menu-") as temp:
                project = Path(temp)
                prepare(project)
                shutil.copy2(ROOT / "tools/verify_relay_menu.gd", project / "tools")
                env = dict(os.environ, LS_MENU_PROFILE=profile, LS_MENU_FIXTURE=url)
                env.pop("LS_RELAY_URL", None)
                result = subprocess.run(["godot", "--headless", "--path", temp, "--script",
                                         "res://tools/verify_relay_menu.gd"], env=env, check=True,
                                        text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=45)
                if "ERROR:" in result.stdout or f"RELAY MENU PASS {profile}" not in result.stdout:
                    print(result.stdout)
                    raise RuntimeError(f"Relay menu failed for {profile}")
                print(f"Relay menu passed for {profile}", flush=True)
    finally:
        relay.terminate()
        relay.wait()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--campaigns", action="store_true", help="Also play 2, 3 and 4-seat campaigns")
    parser.add_argument("--local", action="store_true", help="Include Wi-Fi LAN loopback regression checks")
    parser.add_argument("--nearby", type=Path, help="Compiled LionNearby helper for a two-player test")
    parser.add_argument("--shots", type=Path, help="Render recovery test to a folder (requires display)")
    args = parser.parse_args()
    if not (ROOT / ".godot/global_script_class_cache.cfg").exists():
        check("godot", "--headless", "--import")
    check("npm", "--prefix", "relay", "test")
    check_menu()
    coop = [sys.executable, "-u", "tools/verify_coop.py"]
    relay, port = start(grace=45)
    url = f"ws://127.0.0.1:{port}/v1"
    try:
        with tempfile.TemporaryDirectory(prefix="lion-link-") as temp:
            (Path(temp) / "project.godot").touch()
            check("godot", "--headless", "--path", temp, "--script",
                  ROOT / "tools/verify_online_link.gd", "--", url)
        for players in ("2", "3", "4"):
            check(*coop, "--online", url, "--players", players)
            if args.campaigns:
                check(*coop, "--online", url, "--players", players, "--campaign")
        check(*coop, "--online", url, "--campaign", "--rooms", "7",
              "--lag-ms", "75", "--jitter-ms", "45", "--cut-after", "6")
    finally:
        relay.terminate()
        relay.wait()
    shots = ["--shots", args.shots.resolve()] if args.shots else []
    check(sys.executable, "tools/verify_online_recovery.py", "--players", "4", *shots)
    if args.local:
        for players in ("2", "3", "4"):
            check(*coop, "--players", players)
    if args.nearby:
        check(*coop, "--nearby", args.nearby.resolve())
    print("Online regression checks passed")


if __name__ == "__main__":
    main()
