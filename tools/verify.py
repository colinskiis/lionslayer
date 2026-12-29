"""Run gameplay checks using the same save isolation as the LAN tests."""
from pathlib import Path
import shutil
import subprocess
import tempfile

from verify_coop import ROOT, prepare


def main():
    with tempfile.TemporaryDirectory(prefix="lion-verify-") as temp:
        for test in ("verify_game.gd", "verify_expansion.gd", "verify_forage.gd", "verify_timing.gd", "verify_flow.gd", "verify_routes.gd", "verify_comics.gd", "verify_intents.gd", "verify_rivercoil.gd", "verify_badger.gd", "verify_blessings.gd", "verify_predators.gd"):
            # Keep unlocks and saved campaigns from other suites out of this one.
            project = Path(temp) / Path(test).stem
            prepare(project)
            shutil.copy2(ROOT / "tools" / test, project / "tools")
            result = subprocess.run(
                ["godot", "--headless", "--path", project, "--script", "res://tools/" + test],
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=120,
            )
            print(result.stdout)
            result.check_returncode()
            if "SCRIPT ERROR" in result.stdout or "ERROR:" in result.stdout:
                raise RuntimeError(test + " reported errors")


if __name__ == "__main__":
    main()
