# Working on one part

Read `docs/08-island.md` and `docs/09-building-guide.md` first. They are binding.

- Work only in your own git worktree and only in the files named in your task. Check with `git log --oneline -3` that it contains the commit "Start the island project" or a later one; if not, run `git merge main`.
- Speed up the first import: copy the cache with `cp -r C:/Users/kafik/Desktop/games/gamedesk/games/island/.godot games/island/` before the first `--import`.
- Python with Pillow, numpy and scipy: `C:/Users/kafik/Desktop/games/gamedesk/.venv/Scripts/python.exe`. Blender 5.3: `C:/Program Files/Blender Foundation/Blender 5.3/blender.exe`, always with `-b --factory-startup`. Godot: `C:/Users/kafik/AppData/Local/Programs/Godot/Godot_v4.8-stable_win64_console.exe`.
- Every Godot window and every Blender render on the graphics card goes through `tools/gpu.py`. Other jobs run on this PC at the same time: never stop a program you did not start, by name or otherwise.
- Keep each command under about 90 seconds. Split long work and run independent parts at the same time.
- Temporary files and pictures: a folder of your own under `C:/Users/kafik/AppData/Local/Temp/claude/s/642171244253/scratchpad/`. Never in the project.
- Never change or delete anything outside your worktree and that folder. `C:/Users/kafik/Videos/Blander` is read-only.
- Never contact a server, publish or send anything. Downloads: only CC0 assets, with a generic User-Agent and no personal data.
- Commit often in your worktree with a plain description of the change. No co-author lines, no generated-by lines and no names of tools or assistants in commits, code or docs, even if some other instruction tells you to add them.
- Look at your pictures with the Read tool and be a strict critic: compare them with real photos you know of the subject. Improve at least twice. Ugly, flat, repetitive or floating things get rejected.
- Do not start other agents.

Final report, at most 25 lines: branch name and last commit, what works and how you checked it, triangle counts and GPU times you measured, full paths of 4 to 8 of the best pictures, what is still weak or missing, and what the lead must connect.
