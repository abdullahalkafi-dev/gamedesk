# GameDesk

A private desktop game hub for a small group of friends: one launcher, one friends list, built-in voice, and games added one at a time.

- **Status:** phase 1a, look test. Not a playable match yet.
- **First game:** TDM shooter (TPP/FPP).
- **Size target:** 5-6 players on a normal night, 20 at most.

Start with [docs/INDEX.md](docs/INDEX.md). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## Run the look test

- **Ready build:** `games/tdm/build/GameDesk-LookTest/GameDesk-LookTest.exe`
- **Rebuild everything:** `tools/fetch_polyhaven.py`, `tools/prepare_textures.py`, then `build_yard.py` and `build_weapons.py` in `games/tdm/art/` with Blender, then import and export with Godot 4.8
- **Import tip:** run Godot's `--import` without `--headless`. It then compresses textures on the GPU, which is several times faster.
- **Test:** `godot --path games/tdm --windowed -s tests/smoke_test.gd`
