"""Compare standalone campaign logs, including prefixed Linux runner output."""
import argparse
from pathlib import Path
import re


def read_log(path):
    events = []
    seats = {}
    passed = False
    for line in path.read_text(errors="replace").splitlines():
        match = re.search(r"(?:^|\s)((?:CHECKPOINT|BATTLE|OUTCOME|SEAT) .+|COOP PASS)$", line)
        if not match:
            continue
        entry = match.group(1)
        if entry.startswith("SEAT "):
            _, floor, hero, digest = entry.split()
            if (floor, hero) in seats:
                raise ValueError(f"Repeated seat record in {path} on floor {floor}")
            seats[floor, hero] = digest
        elif entry == "COOP PASS":
            passed = True
        else:
            events.append(entry)
    if not passed or not events or not events[-1].startswith("OUTCOME "):
        raise ValueError(f"Missing completion record in {path}")
    return events, seats


def compare(host_log, guest_logs):
    expected, seats = read_log(host_log)
    checks = sum(item.startswith("CHECKPOINT ") for item in expected)
    fights = sum(item.startswith("BATTLE ") for item in expected)
    if not checks or not fights or len(seats) != checks * (len(guest_logs) + 1):
        raise ValueError("Check the player count and host inventory records")
    for guest in guest_logs:
        events, actual = read_log(guest)
        if events != expected:
            raise ValueError(f"Different checkpoint, battle or outcome in {guest}")
        if len(actual) != checks:
            raise ValueError(f"Missing inventory checks in {guest}")
        for key, digest in actual.items():
            if seats.pop(key, None) != digest:
                raise ValueError(f"Inventory mismatch or duplicate player in {guest} at {key}")
    if len(seats) != checks or any(hero != "tiger" for _, hero in seats):
        raise ValueError("Expected exactly one remaining host inventory per checkpoint")
    print(f"{checks} checkpoints, {fights} battles and {len(guest_logs) * checks} guest inventories match")
    print(expected[-1])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("host", type=Path)
    parser.add_argument("guests", type=Path, nargs="+")
    args = parser.parse_args()
    compare(args.host, args.guests)
