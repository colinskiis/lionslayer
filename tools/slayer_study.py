"""Run matched Slayer campaigns on a frozen copy of the current game."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse
import json
import shutil
import subprocess
import sys

from run_playtest import ROOT, HEROES


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--count", type=int, default=1000)
    parser.add_argument("--workers", type=int, default=6)
    parser.add_argument("--start", type=int, default=0)
    parser.add_argument("--heroes", nargs="+", choices=HEROES, default=HEROES)
    args = parser.parse_args()
    if args.count < 1 or args.start < 0 or len(set(args.heroes)) != len(args.heroes):
        parser.error("Use a positive count, a nonnegative start and unique heroes")
    dest = args.directory.resolve()
    dest.mkdir(parents=True)
    (dest / ".gdignore").touch()
    src = dest / "snapshot"
    for folder in ("scenes", "scripts"):
        shutil.copytree(ROOT / folder, src / folder)
    for folder in ("assets", ".godot"):
        (src / folder).symlink_to(ROOT / folder, target_is_directory=True)
    shutil.copy2(ROOT / "project.godot", src)
    (src / "tools").mkdir()
    for tool in ("run_playtest.py", "build_study.py", "playtest_campaign.gd"):
        shutil.copy2(ROOT / "tools" / tool, src / "tools")

    def batch(job):
        hero, first = job
        n = min(50, args.start + args.count - first)
        path = dest / f"{hero}-{first:05d}.jsonl"
        log = path.with_suffix(".log")
        with log.open("x") as stream:
            result = subprocess.run([sys.executable, str(src / "tools/build_study.py"), "worker",
                                     str(path), "--difficulty", "Slayer", "--hero", hero,
                                     "--start-index", str(first), "--runs-per-hero", str(n)],
                                    stdout=stream, stderr=stream)
        if result.returncode or "ERROR:" in log.read_text():
            raise RuntimeError(f"Check {log}")
        rows = [json.loads(line) for line in path.read_text().splitlines()]
        if len(rows) != n or any(r["hero"] != hero or r["difficulty"] != "Slayer"
                                 or r["seed"] != 824701 + (first + i) * 7919
                                 for i, r in enumerate(rows)):
            raise ValueError(f"Invalid campaign records in {path}")
        print(path.stem, n, sum(r["outcome"] == "victory" for r in rows), flush=True)

    jobs = [(hero, first) for first in range(args.start, args.start + args.count, 50)
            for hero in args.heroes]
    with ThreadPoolExecutor(args.workers) as pool:
        list(pool.map(batch, jobs))


if __name__ == "__main__":
    main()
