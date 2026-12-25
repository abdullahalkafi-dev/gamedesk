"""Shares the one graphics card between jobs that run at the same time.

python tools/gpu.py -- <command>           waits for one of four places, then runs
python tools/gpu.py --alone -- <command>   waits until nothing else runs (benchmarks and light bakes)
"""
import msvcrt, pathlib, subprocess, sys, time

PLACES = 4


def main():
    split = sys.argv.index("--")
    alone, command = "--alone" in sys.argv[:split], sys.argv[split + 1:]
    common = subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], capture_output=True, text=True, check=True, cwd=pathlib.Path(__file__).parent).stdout.strip()
    folder = pathlib.Path(common).parent / ".gpu-places"
    folder.mkdir(exist_ok=True)
    files = [open(folder / str(i), "a+") for i in range(PLACES)]
    held, started = [], time.time()
    while len(held) < (PLACES if alone else 1):
        for f in files:
            if f in held:
                continue
            f.seek(0)
            try:
                msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
            except OSError:
                if alone:  # always in the same order, or two such jobs would wait for each other for ever
                    break
                continue
            held.append(f)
            if not alone:
                break
        if len(held) < (PLACES if alone else 1):
            time.sleep(0.5)
    waited = time.time() - started
    if waited > 5:
        print(f"[gpu] waited {waited:.0f} s", flush=True)
    sys.exit(subprocess.run(command).returncode)  # closing the files frees the places


main()
