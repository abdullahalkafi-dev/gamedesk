"""Builds the game's Linux server, copies it to a machine and runs it there for a test.

.venv/Scripts/python tools/server.py build <godot>
.venv/Scripts/python tools/server.py start <user@machine> [port] [hours]     copies the build and starts it
.venv/Scripts/python tools/server.py stats|log|stop|remove <user@machine>

Everything stays in one folder there. The program runs as its own user without rights, with at most 3 cores and 8 GB,
and ends by itself after two hours, or as many as you say. It changes no firewall rule: use a UDP port that is already open.
"""
import pathlib, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
BUILD = ROOT / "games/island/build/server"
FOLDER = "/opt/gamedesk"
UNIT = "gamedesk-server"
LIMITS = ["DynamicUser=yes", "CPUQuota=300%", "MemoryMax=8G", "Nice=5", "ProtectSystem=strict", "ProtectHome=yes",
          "PrivateTmp=yes", "NoNewPrivileges=yes", "RuntimeDirectory=gamedesk", f"WorkingDirectory={FOLDER}"]


def there(target, command):
    return subprocess.run(["ssh", "-o", "BatchMode=yes", target, command]).returncode


what, target = sys.argv[1:3]
if what == "build":
    BUILD.mkdir(parents=True, exist_ok=True)
    done = subprocess.run([target, "--headless", "--path", ROOT / "games/island", "--export-release", "Server", BUILD / "gamedesk-server.x86_64"],
                          capture_output=True, text=True, errors="replace")
    print("\n".join(line for line in (done.stdout + done.stderr).splitlines() if "ERROR" in line))
    print(f"{sum(f.stat().st_size for f in BUILD.iterdir()) / 1e6:.0f} MB")
    sys.exit(done.returncode)
elif what == "start":
    port = sys.argv[3] if len(sys.argv) > 3 else "24545"
    there(target, f"systemctl stop {UNIT} 2>/dev/null; mkdir -p {FOLDER}")
    subprocess.run(["scp", "-q", "-C", *BUILD.iterdir(), f"{target}:{FOLDER}/"], check=True)
    hours = float(sys.argv[4]) if len(sys.argv) > 4 else 2.0
    options = " ".join(f"-p {limit}" for limit in [*LIMITS, f"RuntimeMaxSec={round(hours * 3600)}"])
    sys.exit(there(target, f"chmod 755 {FOLDER} {FOLDER}/*.x86_64 && systemd-run --unit {UNIT} --collect {options} -E XDG_DATA_HOME=/run/gamedesk "
                           f"{FOLDER}/gamedesk-server.x86_64 --headless --max-fps 60 -- --server --port={port}"))
elif what == "stats":
    sys.exit(there(target, f"systemctl show {UNIT} -p ActiveState,CPUUsageNSec,MemoryCurrent,MemoryPeak,IPIngressBytes; "
                           f"top -b -d 5 -n 2 -p $(systemctl show {UNIT} -p MainPID --value) | tail -1; uptime"))
elif what == "log":
    sys.exit(there(target, f"journalctl -u {UNIT} -n 60 --no-pager -o cat"))
elif what == "stop":
    sys.exit(there(target, f"systemctl stop {UNIT}"))
elif what == "remove":
    sys.exit(there(target, f"systemctl stop {UNIT} 2>/dev/null; rm -r {FOLDER}"))
