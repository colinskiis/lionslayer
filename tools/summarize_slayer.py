"""Audit and summarize Slayer runs. Match a second sample by hero and seed."""
import argparse
from collections import Counter, defaultdict
import csv
import json
from pathlib import Path
from statistics import mean

from run_playtest import HEROES


def load(directory, start, count):
    records = {}
    seeds = {824701 + i * 7919 for i in range(start, start + count)}
    for path in directory.glob("*.jsonl"):
        log = path.with_suffix(".log").read_text()
        if "ERROR:" in log or "Traceback" in log:
            raise ValueError(f"Check {path.with_suffix('.log')}")
        for line in path.open():
            row = json.loads(line)
            key = row["hero"], row["seed"]
            won = row["outcome"] == "victory"
            if (row["difficulty"] != "Slayer" or key in records or
                    row["outcome"] not in ("victory", "defeat") or
                    won != (row["hp"] > 0) or
                    (won and (row["bosses_slain"] != 5 or row["floor"] != 66))):
                raise ValueError(f"Invalid or duplicate run {key}")
            fights = row["fights"]
            records[key] = dict(hero=row["hero"], seed=row["seed"], strategy=row["build"],
                                won=int(won), act=row["act"], floor=row["floor"],
                                bosses=row["bosses_slain"], last_fight=" + ".join(fights[-1]["enemies"]),
                                hp=row["hp"], max_hp=row["max_hp"], turns=row["turns"],
                                fights=len(fights), cards=len(row["deck"]), relics=len(row["relics"]),
                                mid=set(row.get("mid_deck", [])), plays=row["plays"])
    if set(records) != {(h, s) for h in HEROES for s in seeds}:
        raise ValueError(f"Unexpected hero or seed coverage in {directory}")
    return records


def write_csv(path, rows):
    with path.open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def summary(rows):
    return dict(runs=len(rows), wins=sum(r["won"] for r in rows),
                win_pct=round(100 * mean(r["won"] for r in rows), 2),
                turns_per_fight=round(sum(r["turns"] for r in rows) / sum(r["fights"] for r in rows), 2),
                mean_max_hp=round(mean(r["max_hp"] for r in rows), 1),
                final_boss_losses=sum(r["floor"] == 66 and not r["won"] for r in rows),
                early_losses=sum(r["act"] <= 2 and not r["won"] for r in rows))


def summarize(records, directory):
    directory.mkdir(exist_ok=True)
    write_csv(directory / "runs.csv", [{k: v for k, v in r.items() if k not in ("mid", "plays")}
                                       for _, r in sorted(records.items())])
    heroes, builds, cards = [], [], []
    for hero in HEROES:
        rows = [r for r in records.values() if r["hero"] == hero]
        heroes.append(dict(hero=hero, **summary(rows)))
        groups = defaultdict(list)
        played = Counter()
        held = Counter()
        wins = Counter()
        for r in rows:
            groups[r["strategy"]].append(r)
            played.update(r["plays"])
            held.update(r["mid"])
            if r["won"]:
                wins.update(r["mid"])
        for name, group in sorted(groups.items()):
            builds.append(dict(hero=hero, strategy=name, **summary(group)))
        # Card presence here is an association, not a randomized assignment.
        landmark = [r for r in rows if r["mid"]]
        total = len(landmark)
        victories = sum(r["won"] for r in landmark)
        for card, n in held.most_common():
            cards.append(dict(hero=hero, card=card, plays=played[card],
                              held_at_act3=n, wins_with=wins[card],
                              absent_at_act3=total-n, wins_without=victories-wins[card]))
    write_csv(directory / "heroes.csv", heroes)
    write_csv(directory / "strategies.csv", builds)
    write_csv(directory / "cards.csv", cards)
    print(directory, summary(list(records.values())))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("--count", type=int, default=1000)
    parser.add_argument("--after", type=Path)
    parser.add_argument("--sample", type=int, default=200)
    parser.add_argument("--start", type=int, default=800)
    args = parser.parse_args()
    base = load(args.baseline, 0, args.count)
    summarize(base, args.baseline / "report")
    if args.after:
        patch = load(args.after, args.start, args.sample)
        summarize(patch, args.after / "report")
        paired = []
        for hero in HEROES:
            pairs = [(base[k], r) for k, r in patch.items() if k[0] == hero]
            if any(a["strategy"] != b["strategy"] for a, b in pairs):
                raise ValueError("Draft strategies differ")
            paired.append(dict(hero=hero, runs=len(pairs), before=sum(a["won"] for a, b in pairs),
                               after=sum(b["won"] for a, b in pairs),
                               new_wins=sum(a["won"] < b["won"] for a, b in pairs),
                               new_losses=sum(a["won"] > b["won"] for a, b in pairs)))
        write_csv(args.after / "report" / "paired.csv", paired)


if __name__ == "__main__":
    main()
