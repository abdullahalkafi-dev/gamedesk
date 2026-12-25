# Open jobs

State of 25 December 2026, 17:30. The playable evening version is on `main` and in the hands of friends. What comes next, most wanted first:

## 1. The tactical woman: closer to the reference

The owner wants the same character as on the reference sheet (`sheet.png` in `temp/Compressed.zip`, right half; `temp/` is not in the repo). The outfit follows it; one difference was the builder's choice, not the owner's: the small opening at the chest is closed cloth. How she is made: [people.md](people.md).

- **Face:** it looks angry and is only roughly like the sheet. Lift the inner ends of the brows, relax the lids, softer oval, smaller chin and nose. Look at it at 0.5, 1.5 and 3 m, in sun and in shade.
- **Shoulders:** thin zigzag lines show in the skin near the halter top (an open or doubled edge between `BODY_torso`, `BODY_bare_arms` and the top).
- **Hair:** the ponytail does not swing, looks like a flat sheet from the front and back, and has a jagged crest on top.
- **Clothes:** the belt hardly shows against the shorts, the boots have no lacing, the jacket has no zips or straps, glove edges are jagged in first person.
- **Cost:** about 43,000 triangles near by; the limit is 40,000. Eight of her were never measured on the graphics card.
- **Not looked at yet:** inside the island world, in a real car seat, with hats, first person aim and reload.
- The man of the same sheet is not begun. The owner asked for the woman first.

## 2. Driving: the last small faults

`road_test -- part=play` still fails three checks (cars go flat out, weave and fall from 4 m):

- The big truck dips 0.2 m into the ground at top speed at (65, 22), (3, 544) and (-35, -442), all at bridge ends or crests.
- A weaving jeep and a weaving CNG each got stuck once; the jeep at the port bridge wall near (132, 16).
- `part=dirt` failed three checks before the wheel stops were added; not run since. Look at the steep Cove road (701..739, -380..-297) and the camp end (640, -390), where the camp's truck and gate stand in the way.
- Road ends near the port, (467, 110), (608, -31) and (477, 171), end in a flat dark strip.
- Ground beside the roads was lowered by up to 2.2 m (`tools/clear_roads.py`), most near (302, -365). `tools/build_cover.py` was not run after that, and nobody has looked for floating floors by the pagoda, near (300, -400) and (250, -400).

## 3. Playing together

- Try with real friends in different homes: joining, ping display, voice with real microphones.
- Six players on the server: only tried from one PC, which was too weak for six games. See [04-server.md](../04-server.md).
- The camp raid and the helicopter were never tried on the real server.
- The server ends by itself after 12 hours. Every new version of the game needs the new server too.

## 4. A version for the MacBook

One friend has a MacBook; the owner asked whether it works. Not begun. Needed: the engine's Mac export template, a "macOS" preset, probably ETC2/ASTC textures switched on (every texture is imported again, more disk space), and a friend with an M1 or newer to try it, on Low first. The app would not be signed, so the Mac asks before it opens it.

## 5. Bazaar and villages close up

Folder `.claude/worktrees/agent-aa4aaf30064c7b871`, commit a6f7f9a, the only branch that is not on `main`. It is older than `main`: merge `main` into it first.

- **Begun:** soft edges for roads and paving: `shaders/ground_edge.gdshader`, shared code in `shaders/building.gdshaderinc`, edge materials for cobble and mud, new ground models for the bazaar, the Bangladeshi village and the lanes of the Japanese one. Not looked at yet.
- **Still to do:**
  1. Finish the edges: no straight zigzag at player height, also at the dirt roads of the terrain itself.
  2. Goods on the stalls: jars, biscuit packs, bottles, tea tins, sweets, cloth, fish, spices, books, fans. The shelves of the tea stall hold plain coloured blocks now.
  3. Crops with real leaves (cabbage, daikon, aubergine, chilli, rice). The Japanese field shows dark folded paper shapes.
  4. The mosque's platform is a bare grey box: tiles, steps, shoe racks, a tap.
  5. The "night stone" of the exploration is a grey cone with a white ball: make it a small stone lantern that never stands in a walkway.
  6. Villagers: a body that is gently pushed aside, never blocking a door. Paper lanterns released before somebody joined should be there for the late joiner.
- **Check:** `life_test` (parts vehicles, villagers, things), `places_test`, `walk_test`. No view may gain more than 10 % draw calls.

## 6. Army camp

Waits on purpose, as the owner asked: first the horror night, the port match and the cars. The raid plays from start to end; it needs a look at details and at its rules with real players ([camp_rules.md](camp_rules.md)).

## 7. Second review of the rules

Nothing written down yet. One lead: use points of the camp may stand at different places on the host, because they follow the host's own view, and the host refuses a request from too far away. Check the camp's help and job points (`activities/camp/raid_props.gd`, `camp_raid.gd`) with a client that is far from the host.

The job: check for each finding of [logic-review.md](logic-review.md) whether it is really fixed, then look for new faults in what was merged on 25 December, for evenings of 2 to 8 friends, with late joiners and leavers in every phase.

## 8. Smaller things seen, not begun

- Speed: no clean measurement since the afternoon's merges, and Low was not tried again on a PC like the Ryzen 5 5600G ([12-speed.md](../12-speed.md)).
- Horror: she can stay away for up to two minutes in the mansion; she sometimes hangs for some seconds on a stair of the school near (-662, 24, -133); her veil does not swing; nobody has judged the sounds by ear. The panel was moved and made larger in the afternoon; nobody has looked at it since.
- Port: the lorry, forklifts and tarps are blocky; the racks in the warehouse are dark at night.
- Cars: races use coupes only; the four new kinds borrow engine sounds; no motorbike.
- Bazaar and village need about 1,900 draw calls. Time is fine.
- `games_test -- lapcar`: a computer racer sometimes got stuck three times near (465, 101).
- `net_test -- part=match` and `part=hunt` need a quiet PC. Run nothing else beside them.
