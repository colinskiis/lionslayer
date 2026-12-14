"""Validate a matched campaign study and export CSVs without changing the checkout."""
import argparse
from collections import Counter, defaultdict
import csv
from itertools import combinations
import json
import os
from pathlib import Path
import subprocess
import tempfile

import run_playtest as runner

LEVELS = ("Explorer", "Hunter", "Slayer", "Legend")
CORE = json.loads(Path(__file__).with_name("build_families.json").read_text())
UNFORMED = "No clear build"
MIX = "Mixed"
EARLY = "Early defeat"


def catalog_at(root):
    path = root / "catalog.json"
    if not path.exists():
        with tempfile.TemporaryDirectory() as home:
            script = Path(home) / "catalog.gd"
            script.write_text("""extends SceneTree
func _initialize():
    call_deferred("write")
func write():
    var gd = root.get_node("GameData")
    var file = FileAccess.open(OS.get_environment("CATALOG"), FileAccess.WRITE)
    file.store_string(JSON.stringify({"cards": gd.CARDS, "heroes": gd.HEROES}))
    file.close()
    quit()
""")
            subprocess.run(["godot", "--headless", "--path", str(runner.ROOT), "--script", str(script)],
                           env=dict(os.environ, HOME=home, CATALOG=str(path)), check=True)
    return json.loads(path.read_text())


def make_tags(catalog, hero):
    tags = defaultdict(list)
    for family, ids in CORE[hero].items():
        for cid in ids:
            if catalog["cards"][cid]["hero"] != hero:
                raise ValueError(cid)
            tags[cid].append(family)
    for cid, card in catalog["cards"].items():
        if card["hero"] == hero and "build" in card:
            if card["build"] not in CORE[hero] or cid in tags:
                raise ValueError(cid)
            tags[cid].append(card["build"])
    for cid in catalog["heroes"][hero]["starter_deck"]:
        tags.pop(cid, None)
    return dict(tags)


def classify(deck, plays, tags):
    # Classify without consulting the pilot's target, later drafts or outcome.
    weights, active = Counter(), Counter()
    if deck is None:
        return EARLY, active
    used = set(deck) & set(plays)
    for cid in deck:
        for family in tags.get(cid, []):
            weights[family] += 1 / len(tags[cid])
    for cid in used:
        active.update(tags.get(cid, []))
    total = sum(weights.values())
    if total >= 3:
        first, size = weights.most_common(1)[0]
        if size >= total / 2 and list(weights.values()).count(size) == 1 and active[first] >= 2:
            return first, active
        if sum(v >= 2 for v in active.values()) >= 2:
            return MIX, active
    return UNFORMED, active


def batches(root, hero, count, open_only):
    seeds = [824701 + i * 7919 for i in range(count)]
    for level in LEVELS:
        for mode in ("open", "target", "focus"):
            if mode == "focus" and level != "Slayer" or open_only and mode != "open":
                continue
            for i, target in enumerate(["Open"] if mode == "open" else CORE[hero], 1):
                file = root / ("focus" if mode == "focus" else "runs") / (
                    f"{hero}-{level}-{'open' if mode == 'open' else i}.jsonl")
                log = file.with_suffix(".log").read_text()
                if "SCRIPT ERROR" in log or "ERROR:" in log:
                    raise ValueError(f"Inspect {file.with_suffix('.log')}")
                with file.open() as stream:
                    runs = [json.loads(line) for line in stream]
                if [r["seed"] for r in runs] != seeds:
                    raise ValueError(f"Missing or mismatched seeds in {file}")
                for r in runs:
                    if (r["hero"], r["difficulty"], r["build"]) != (hero, level, target):
                        raise ValueError(f"Wrong group in {file}")
                    if (r["outcome"] not in ("victory", "defeat")
                            or (r["outcome"] == "victory") != (r["hp"] > 0)
                            or (r["outcome"] == "victory" and (r["bosses_slain"], r["floor"]) != (5, 66))):
                        raise ValueError(f"Incomplete run in {file}")
                    if ("mid_deck" in r) != any(f["act"] == 3 for f in r["fights"]):
                        raise ValueError(f"Missing snapshot in {file}")
                    if bool(r["theme_ids"]) != (mode != "open"):
                        raise ValueError(f"Policy mismatch in {file}")
                yield level, mode, target, runs


def analyze(root, count, open_only=False):
    catalog = catalog_at(root)
    cards = catalog["cards"]
    tables = defaultdict(list)
    for hero in CORE:
        tags = make_tags(catalog, hero)
        starter = set(catalog["heroes"][hero]["starter_deck"])
        targeted = {}
        for level, mode, target, runs in batches(root, hero, count, open_only):
            group = dict(hero=hero, difficulty=level, policy=mode, target=target)
            wins, formed, leads, reached = set(), 0, 0, 0
            classes, class_wins, played, offers, picks, active, pairs = (Counter() for _ in range(7))
            for r in runs:
                won = int(r["outcome"] == "victory")
                if won:
                    wins.add(r["seed"])
                label, used = classify(r.get("mid_deck"), r.get("mid_plays"), tags)
                end_label, _ = classify([c["id"] for c in r["deck"]], r["plays"], tags)
                reached += int(label != EARLY)
                classes[label] += 1
                class_wins[label] += won
                leads += int(label == target)
                formed += int(used[target] >= 3)
                if mode == "focus":
                    for draft in r["drafts"]:
                        picked = draft["picked"]
                        if (draft["source"] != "blessing" and picked in tags
                                and target not in tags[picked]):
                            raise ValueError(f"Unexpected restricted pick {picked} on seed {r['seed']}")
                if mode == "open":
                    for draft in r["drafts"]:
                        if draft["source"] in ("boss", "combat"):
                            offers.update(set(draft["offered"]))
                            if draft["picked"]:
                                picks[draft["picked"]] += 1
                    played.update((set(r.get("mid_deck", [])) & set(r.get("mid_plays", {}))) - starter)
                    active.update(k for k in used if used[k] >= 3)
                    pairs.update(combinations(sorted(k for k in used if used[k] >= 2), 2))
                tables["campaigns"].append(dict(
                    **group, seed=r["seed"], win=won, act=r["act"], floor=r["floor"],
                    lead=label, end_lead=end_label, boss_count=r["bosses_slain"],
                    shivs=r["plays"].get("bone_shiv", 0), feathers=r["plays"].get("wind_feather", 0),
                    feather_block=sum(f["feather_guard_block"] for f in r["fights"]),
                    distinct_played=" | ".join(f"{k}={used[k]}" for k in CORE[hero]),
                    act3_deck=" ".join(r.get("mid_deck", [])),
                    final_deck_size=len(r["deck"]), final_deck=" ".join(c["id"] for c in r["deck"])))
            if mode == "target":
                targeted[target] = wins
            tables["results"].append(dict(
                **group, runs=count, wins=len(wins), reached=reached,
                target_leads=leads if mode != "open" else "",
                target_active=formed if mode != "open" else "",
                lost_wins=len(targeted[target] - wins) if mode == "focus" else "",
                gained_wins=len(wins - targeted[target]) if mode == "focus" else ""))
            if mode == "open":
                base = dict(hero=hero, difficulty=level)
                for k in [*CORE[hero], MIX, UNFORMED, EARLY]:
                    tables["open"].append(dict(**base, build=k, runs=classes[k], wins=class_wins[k],
                                                active=active[k] if k in CORE[hero] else ""))
                for a, b in combinations(sorted(CORE[hero]), 2):
                    tables["overlap"].append(dict(**base, first=a, second=b, together=pairs[a, b], reached=reached))
                for cid in sorted(set(offers) | set(played) | set(tags)):
                    tables["cards"].append(dict(**base, card=cid, name=cards[cid]["name"],
                                                families=" | ".join(tags.get(cid, [])), offered=offers[cid],
                                                picked=picks[cid], mid_players=played[cid]))
    dest = root / ("preliminary" if open_only else "report")
    dest.mkdir(exist_ok=True)
    for table, rows in tables.items():
        with (dest / (table + ".csv")).open("w", newline="") as out:
            writer = csv.DictWriter(out, fieldnames=list(rows[0]))
            writer.writeheader()
            writer.writerows(rows)
    print(f"Validated {len(tables['campaigns'])} campaigns. CSVs in {dest}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--count", type=int, default=100)
    parser.add_argument("--open-only", action="store_true")
    args = parser.parse_args()
    analyze(args.directory.resolve(), args.count, args.open_only)
