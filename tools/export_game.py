"""Builds the Windows game, starts it for a short while and checks its log.

.venv/Scripts/python tools/export_game.py <godot> [seconds]     the build is in games/island/build/GameDesk-Island

The release engine is stricter than the editor, so a build counts only after the real exe ran without script errors.
"""
import pathlib, shutil, subprocess, sys, tempfile, time

ROOT = pathlib.Path(__file__).resolve().parent.parent
GAME = ROOT / "games/island"
EXE = GAME / "build/GameDesk-Island/GameDesk-Island.exe"
godot, seconds = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 25

EXE.parent.mkdir(parents=True, exist_ok=True)
start = time.time()
done = subprocess.run([godot, "--headless", "--path", GAME, "--export-release", "Windows", EXE], capture_output=True, text=True, errors="replace")
size = sum(f.stat().st_size for f in EXE.parent.iterdir()) / 1e9
print(f"exported in {time.time() - start:.0f} s, {size:.2f} GB")
if done.returncode:
    sys.exit(done.stdout[-3000:] + done.stderr[-3000:])
shutil.copy(ROOT / "docs/HOW-TO-PLAY.txt", EXE.parent / "HOW TO PLAY.txt")
server = pathlib.Path.home() / ".gamedesk/server.txt"      # address:port the start page offers; kept out of the repo
if server.exists():
    shutil.copy(server, EXE.parent / "server.txt")

log = pathlib.Path(tempfile.gettempdir()) / "gamedesk_exe.log"
log.unlink(missing_ok=True)
game = [EXE, "--windowed", "--resolution", "1600x900", "--log-file", log, "--", "--alone", f"--quit={seconds}"]
code = subprocess.run([sys.executable, ROOT / "tools/gpu.py", "--", *game], cwd=EXE.parent).returncode
text = log.read_text(errors="replace")
# Harmless: resources at the end, and a PC without a microphone (two lines of the sound driver).
HARMLESS = ("still in use at exit", "WASAPI: init_input_device", '"hr != ((HRESULT)0x00000000)" is true. Returning: ERR_CANT_OPEN')
bad = [line for line in text.splitlines() if "ERROR" in line and not any(words in line for words in HARMLESS)]
print("\n".join(line for line in text.splitlines() if "ran for" in line))
print("\n".join(bad[:20]) if bad else "the exe ran without errors")
sys.exit(1 if bad or code else 0)
