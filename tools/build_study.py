"""Matched build study. Only temporary copies of the game are instrumented."""
import argparse
import concurrent.futures
import json
import os
from pathlib import Path
import subprocess
import sys

import run_playtest as runner

prepare = runner.prepare


def fast_copy(project):
    cache = prepare(project)
    runner.edit(project, "project.godot", lambda s: s + "\n[threading]\nworker_pool/max_threads=1\n")
    for file, names in [
        ("ui/TopHUD", ["refresh", "_on_relic_triggered"]),
        ("ui/CardWidget", ["_build_ui", "refresh", "_apply_frame_glow"]),
        ("core/RunState", ["save_run"]),
        ("combat/FighterRig", ["setup", "_process", "_draw"]),
        ("combat/FighterView", ["update_intent_display"]),
    ]:
        runner.edit(project, f"scripts/{file}.gd", lambda s: runner.strip_presentation(s, names))
    runner.edit(project, "scripts/ui/UITheme.gd", lambda s: s.replace(
        "if _icon_cache.has(path):", "if true:\n\t\treturn null\n\tif _icon_cache.has(path):", 1))
    if os.environ.get("LS_FOCUS") == "yes":
        # Keep the regular offers. Decline cards exclusive to a different
        # family where skipping is possible. Never block a mandatory pick.
        families = json.loads((runner.ROOT / "tools/build_families.json").read_text())
        code = """
	if card.hero == result.hero:
		var tagged: bool = card.has("build")
		var matches: bool = card.get("build", "") == result.build
		for family in CORE_TAGS[result.hero]:
			if card.id in CORE_TAGS[result.hero][family]:
				tagged = true
				if family == result.build: matches = true
		if tagged and not matches:
			return value - 10000.0
"""
        runner.edit(project, "tools/playtest_campaign.gd", lambda s: s.replace(
            "var game\n", "const CORE_TAGS := " + json.dumps(families) + "\nvar game\n").replace(
            "var value := _card_value(card)\n", "var value := _card_value(card)\n" + code, 1))
    return cache


def main():
    if sys.argv[1:2] == ["worker"]:
        sys.argv.pop(1)
        runner.prepare = fast_copy
        runner.main()
        return
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--workers", type=int, default=6)
    parser.add_argument("--count", type=int, default=100)
    parser.add_argument("--focus-only", action="store_true", help="Run the separate Slayer cross-family restriction test")
    args = parser.parse_args()
    args.directory.mkdir(parents=True, exist_ok=True)

    def simulate(job):
        hero, level, policy = job
        base = args.directory / f"{hero}-{level}-{policy}"
        with base.with_suffix(".log").open("x") as log:
            rc = subprocess.call([sys.executable, __file__, "worker", str(base.with_suffix(".jsonl")),
                                  "--difficulty", level, "--hero", hero, "--policy", policy,
                                  "--runs-per-hero", str(args.count)], stdout=log, stderr=log,
                                 env=dict(os.environ, LS_FOCUS="yes" if args.focus_only else "no"))
        print(base.name, rc, flush=True)
        return rc

    builds = json.loads((runner.ROOT / "tools/build_families.json").read_text())
    jobs = [(h, level, str(i) if i else "open") for i in range(max(map(len, builds.values())) + 1)
            for level in ("Slayer", "Legend", "Hunter", "Explorer") for h in runner.HEROES
            if i <= len(builds[h])]
    if args.focus_only:
        jobs = [job for job in jobs if job[1] == "Slayer" and job[2] != "open"]
    with concurrent.futures.ThreadPoolExecutor(args.workers) as pool:
        results = list(pool.map(simulate, jobs))
    if any(results):
        raise SystemExit("Some batches failed. Inspect the corresponding logs.")


if __name__ == "__main__":
    main()
