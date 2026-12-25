# Open jobs

Stopped on 25 December 2026 at 14:00, in the middle of the work, because the session ended. `main` is complete and tested without them. Each unfinished job is saved as one commit called "UNFINISHED: ..." on its own branch. All three branches with changes load without errors (`load_test`); nothing else was tested on them.

To continue one: open its folder under `.claude/worktrees/`, run `git merge main`, read the last commit (`git show --stat`), work on, test, take pictures and look at them, then merge into `main`.

## 1. Port arena, third look

Folder `agent-aa8b8a20dc930bef8`, commit f6de753.

- **Begun:** a new goods builder (`art/port_goods.py`), painted signs (`art/port_signs.py`, `port_signs.json`, `textures/port_signs.png`), changed `art/port_build.py` and `art/port_dressing.py`, a new `port.glb`, `port.tscn` and navigation. The model was built, but its pictures were not looked at and the bots were not run on it.
- **Still to do:**
  1. Fill the yard like a working river port in Bangladesh: containers 2 to 3 high in varied colours, forklifts, a lorry, cable drums, sacks, nets, tea crates, bicycles, a van gari, a tea corner, Bangla signs, tyre marks, patched concrete, drains. Three readable lanes, cover every 6 to 10 m, no spawn seen by the other team.
  2. Replace the plain beige screens by container walls, stacked sacks, corrugated fences or brick with posters.
  3. Divide the office into furnished rooms with windows to shoot from.
  4. Dusk and night: every lane readable, warm lamps with pools of light. Lanes and stairs are black at dusk now.
  5. The bolt of the M24 looks loose; the fire grenade needs a real model (it is a red smoke canister).
- **Check:** `gun_test` (parts feel, grenades, match, rules, net), `match_test`, a long bot run (last good one: 180 s, 27 kills, no bot stuck). At most 1500 draw calls and 14 ms at 1080p High.

## 2. Bazaar and villages close up

Folder `agent-aa4aaf30064c7b871`, commit a6f7f9a.

- **Begun:** soft edges for roads and paving: `shaders/ground_edge.gdshader`, shared code in `shaders/building.gdshaderinc`, edge materials for cobble and mud, new ground models for the bazaar, the Bangladeshi village and the lanes of the Japanese one. Not looked at yet.
- **Still to do:**
  1. Finish the edges: no straight zigzag at player height, also at the dirt roads of the terrain itself.
  2. Goods on the stalls: jars, biscuit packs, bottles, tea tins, sweets, cloth, fish, spices, books, fans. The shelves of the tea stall hold plain coloured blocks now.
  3. Crops with real leaves (cabbage, daikon, aubergine, chilli, rice). The Japanese field shows dark folded paper shapes.
  4. The mosque's platform is a bare grey box: tiles, steps, shoe racks, a tap.
  5. The "night stone" of the exploration is a grey cone with a white ball: make it a small stone lantern that never stands in a walkway.
  6. Villagers: a body that is gently pushed aside, never blocking a door. Paper lanterns released before somebody joined should be there for the late joiner.
- **Check:** `life_test` (parts vehicles, villagers, things), `places_test`, `walk_test`. No view may gain more than 10 % draw calls.

## 3. Processor work, second round

Folder `cpu-work`, commit 35426e5. The list of what costs time is [cpu.md](cpu.md).

- **Begun, code written, only `load_test` run:** grass plans its rings only after the eye moved and shows a few blocks per frame; plants skip blocks no level edge passes and spread uploads; parked vehicles idle; effects, grenades, smoke and fire are prepared while loading; joined meshes are swapped in cell by cell.
- **Still to do:** idle loops in port, camp, haunted houses, horror mood and small games; text of the gun, camp and helicopter displays only when it changes; numbers before and after (grass before: 31.9 microseconds a callback for one field standing still).
- **Check:** `load`, `walk`, `match`, `vehicle`, `places`, `camp -- part=guards`, `games -- football`, `life -- vehicles`, `preset_test` and pictures of the plants at Low and High. Look at the change with `git show --ignore-cr-at-eol -w`, because some line endings differ.

## 4. Second review of the rules

Folder `codex-port`, no changes there: only reading had been done, and no findings were written down. One lead was noted: use points of the camp may stand at different places on the host, because they follow the host's own view, and the host now refuses a request from too far away. Check the camp's help and job points (`activities/camp/raid_props.gd`, `camp_raid.gd`) with a client that is far from the host.

The job: check for each finding of [logic-review.md](logic-review.md) whether it is really fixed, then look for new faults in what was merged on 25 December (hide and seek, races, port, bots, camp, grenades, vehicles, villagers) for evenings of 2 to 8 friends, with late joiners and leavers in every phase.

## 5. Smaller things seen, not begun

- Horror: wood grain of chests and planks runs across, and they are very dark; the information box on the left is large for a horror night; the Nishi's veil looks like a bonnet; each ghost has about 110,000 triangles and no lighter level for the distance.
- Mansion: the upper front hall has no hiding place close by.
- Bazaar needs about 3,080 draw calls (1,323 before the villagers and new things), the Bangladeshi street 3,500. Time is still fine, see [12-speed.md](../12-speed.md).
- `games_test -- lapcar`: computer racers sometimes get stuck three times near (465, 101); the check allows two. It failed once and passed once.
- `net_test -- part=match` and `part=hunt` failed once on a crowded PC and passed in later runs. Run nothing else beside them.
