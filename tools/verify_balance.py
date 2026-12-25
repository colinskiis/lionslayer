"""Regression checks for the balance runner across fresh Godot processes."""
import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

SCRIPT = Path(__file__).with_name("balance.py")


def main():
    with TemporaryDirectory(prefix="lion-balance-check-") as directory:
        work = Path(directory)

        def batch(label, *args):
            result = work / (label + ".json")
            subprocess.run([sys.executable, str(SCRIPT), *args, "--output", result], check=True)
            return json.loads(result.read_text())["results"]

        checks = batch("checks", "check")[0]
        assert checks["tests"]
        fight = work / "fight.bin"
        original = batch("fight", "solve", "--at-fight", "3", "--play", "end", "--save", fight)[0]
        restored = batch("resume", "solve", "--load", fight)[0]
        for key in ("best", "roots", "turn", "hands", "nodes", "cache_hits", "enemies", "seed"):
            assert original[key] == restored[key], key
        assert original["turn"] == 2

        choice = work / "decision.bin"
        args = ("campaign", "--branch", "reward", "--limit", "4")
        left = batch("original", *args, "--save", choice)
        right = batch("restored", *args, "--load", choice)
        assert left == right and left[0]["reached"]
        assert left[0]["leaves"][-1]["path"][0]["id"] == "skip"

        report = work / "report.html"
        lab = batch("pair", "lab", "--hero", "eagle", "--goal", "damage",
                    "--hand", "eagle_strike", "eagle_defend", "eagle_strike", "eagle_defend",
                    "--items", "sky_ring", "dive_bomb", "--pairs", "--act", "5",
                    "--enemies", "boss_lion_emperor", "--report", report)[0]
        baseline, first, second, pair = lab["cases"]
        assert pair["pair_complete"] and second["items"] == ["dive_bomb"]
        assert pair["interaction"] == (pair["best"]["score"] - first["best"]["score"]
                                       - pair["second_only"]["score"] + baseline["best"]["score"])
        assert "__RESULTS__" not in report.read_text()
        print(f"{len(checks['tests'])} in-engine groups, cross-process replays and pair controls passed")


if __name__ == "__main__":
    main()
