# Open jobs

State of 25 December 2026, 16:00. The afternoon's work is on `main`: the port, the horror night for first players, 63 cars, getting free, in-game texts and speed. What is left:

## 1. Bazaar and villages close up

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

## 2. Second review of the rules

Folder `codex-port`, no changes there: only reading had been done, and no findings were written down. One lead was noted: use points of the camp may stand at different places on the host, because they follow the host's own view, and the host now refuses a request from too far away. Check the camp's help and job points (`activities/camp/raid_props.gd`, `camp_raid.gd`) with a client that is far from the host.

The job: check for each finding of [logic-review.md](logic-review.md) whether it is really fixed, then look for new faults in what was merged on 25 December (hide and seek, races, port, bots, camp, grenades, vehicles, villagers) for evenings of 2 to 8 friends, with late joiners and leavers in every phase.

## 3. Army camp

Waits on purpose: friends start with the horror night, the port match and the cars. The raid plays from start to end; it needs a look at details and at its rules with real players ([camp_rules.md](camp_rules.md)).

## 4. Smaller things seen, not begun

- Port: the lorry, forklifts and tarps are blocky; the racks in the warehouse are dark at night.
- Horror: she can stay away for up to two minutes in the mansion; her veil does not swing; nobody has judged the sounds by ear.
- Cars: races use coupes only; the four new kinds borrow engine sounds; no motorbike.
- Bazaar and village need about 1,900 draw calls. Time is fine, see [12-speed.md](../12-speed.md).
- `games_test -- lapcar`: a computer racer sometimes got stuck three times near (465, 101); it passed in every run this afternoon.
- `net_test -- part=match` and `part=hunt` need a quiet PC. Run nothing else beside them.
- Not tried with real friends yet: voice, ping display, joining over the internet through a home router.
