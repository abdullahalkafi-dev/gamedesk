"""Plays on a running server with several copies of the game and measures delay, loss and smoothness.

.venv/Scripts/python tools/server_test.py <godot> <address:port> [players] [tcp]
"""
import json, pathlib, statistics, subprocess, sys, tempfile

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
print("scores", [n.get("scores") for n in notes])
for i in range(count):
    bad += sorted({f"{i}: {line.strip()}" for line in (folder / f"{i}.log").read_text(errors="replace").splitlines() if "SCRIPT ERROR" in line})
print("\n".join(bad) if bad else "ALL PASSED")
print("logs:", folder)
sys.exit(bool(bad))
