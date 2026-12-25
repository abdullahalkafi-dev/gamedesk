"""Plays on a running server with several copies of the game and measures delay, loss and smoothness.

.venv/Scripts/python tools/server_test.py <godot> <address:port> [players] [tcp] [part=walk,match,drive,horror]
"""
import json, math, pathlib, statistics, subprocess, sys, tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
godot, address = sys.argv[1:3]
count = int(sys.argv[3]) if len(sys.argv) > 3 else 4

folder = pathlib.Path(tempfile.mkdtemp(prefix="gamedesk_server_"))
games = [subprocess.Popen([godot, "--headless", "--path", ROOT / "games/island", "-s", "tests/server_test.gd", "--",
                           address, str(count), str(i), folder / f"{i}.json", *sys.argv[4:]], stdout=(folder / f"{i}.log").open("w"), stderr=subprocess.STDOUT)
         for i in range(count)]
for game in games:
    try:
        game.wait(240)
    except subprocess.TimeoutExpired:
        game.kill()

notes = [json.loads((folder / f"{i}.json").read_text()) if (folder / f"{i}.json").exists() else None for i in range(count)]
bad = [f"player {i} gave no result" for i, n in enumerate(notes) if n is None]
notes = [n for n in notes if n]
bad += [f"{n.get('id')}: {what}" for n in notes for what, ok in n["checks"].items() if not ok]


def seen_delay(owner, watcher):
    """How much later the watcher sees the owner at the same place, in ms, and the longest standstill while walking."""
    name = str(owner["id"])
    own = [(t, seen[name][1]) for t, seen in owner["tracks"] if name in seen]
    other = [(t, seen[name][1]) for t, seen in watcher["tracks"] if name in seen]
    delays, still, longest, i = [], 0.0, 0.0, 0
    for (t0, z0), (t, z) in zip(other, other[1:]):
        walking = own[0][1] - 5 > z > own[-1][1] + 2
        still = still + t - t0 if walking and abs(z - z0) < 0.002 else 0.0
        longest = max(longest, still)
        while i < len(own) and own[i][1] > z:
            i += 1
        if walking and 0 < i < len(own):
            delays.append((t - own[i][0]) * 1000)
    return delays, longest * 1000


def car_delay(driver, watcher):
    """How much later the watcher sees the car as far from its start as the driver does, in ms, and the longest standstill."""
    own, delays, still, longest, i = driver["drive"], [], 0.0, 0.0, 0
    for (t0, d0), (t, d) in zip(watcher["drive"], watcher["drive"][1:]):
        driving = 1 < d < own[-1][1] - 1
        still = still + t - t0 if driving and abs(d - d0) < 0.002 else 0.0
        longest = max(longest, still)
        while i < len(own) and own[i][1] < d:
            i += 1
        if driving and i < len(own):
            delays.append((t - own[i][0]) * 1000)
    return delays, longest * 1000


def ghost_apart(a, b):
    """Metres between the places where two players see the ghost at the same moment."""
    apart, i = [], 0
    for t, *at in a["ghost"]:
        while i < len(b["ghost"]) - 1 and b["ghost"][i][0] < t:
            i += 1
        if b["ghost"] and abs(b["ghost"][i][0] - t) < 0.02:
            apart.append(math.dist(at, b["ghost"][i][1:]))
    return apart


def show(name, values, unit="ms"):
    if values:
        values = sorted(values)
        print(f"{name:34} middle {statistics.median(values):6.1f}   95% below {values[int(len(values) * 0.95)]:6.1f}   most {values[-1]:6.1f} {unit}")


walked = [n for n in notes if "id" in n]
pairs = [seen_delay(a, b) for a in walked for b in walked if a is not b]
show("join", [n["join_ms"] for n in notes if "join_ms" in n])
show("ping", [p for n in notes for p in n["ping"]])
show("packets lost", [100 * p for n in notes for p in n["loss"]], "%")
show("a friend's move is seen after", [d for delays, _ in pairs for d in delays])
show("longest standstill of a friend", [still for _, still in pairs])
show("a hit is answered after", [a for n in notes for a in n["answers"]])
show("a seat in the car after", [ms for n in notes for ms in n["seats"]])
driven = [car_delay(notes[0], n) for n in notes[1:] if notes[0]["drive"] and n["drive"]]
show("the car's move is seen after", [d for delays, _ in driven for d in delays])
show("longest standstill of the car", [still for _, still in driven])
show("the car ends apart by", [math.dist(notes[0]["car"], n["car"]) for n in notes[1:] if "car" in n and "car" in notes[0]], "m")
show("the ghost is seen apart by", [d for i, a in enumerate(notes) for b in notes[i + 1:] for d in ghost_apart(a, b)], "m")
show("the ghost walked", [sum(math.dist(a[1:], b[1:]) for a, b in zip(n["ghost"], n["ghost"][1:])) for n in notes if n["ghost"]], "m")
show("longest step of the ghost", [max(math.dist(a[1:], b[1:]) for a, b in zip(n["ghost"], n["ghost"][1:])) for n in notes if len(n["ghost"]) > 1], "m")
print("scores", [n.get("scores") for n in notes])
for i in range(count):
    bad += sorted({f"{i}: {line.strip()}" for line in (folder / f"{i}.log").read_text(errors="replace").splitlines() if "SCRIPT ERROR" in line})
print("\n".join(bad) if bad else "ALL PASSED")
print("logs:", folder)
sys.exit(bool(bad))
