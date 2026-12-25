# The two haunted houses: handover

The abandoned zamindar mansion (`zones/mansion/`) and the old Japanese school (`zones/school/`). The night's rules are not part of this; see [horror.md](horror.md).

## Built
- **Mansion rooms**: dining room with a laid table and the hanging fan, music room, kitchen with the clay stove, study, store room, sitting room with a chair that rocks by itself, prayer room with the altar, nursery, bedroom, cellar with shelves of jars and chains.
- **Mansion doors**: each stands in a frame of its own size. The four front rooms have one door each, so the night can lock them (4 of 10 doors).
- **Mansion grounds**: one old brick wall with fallen places, an open iron gate, a gravel drive with two sunken, darker tracks and grass between, ruined flower beds, thorns, dead trees and crows. The island's own ground and grass show everywhere else.
- **School**: name plates over the rooms, moonlight through the corridor windows, torn curtains, writing, damp, candles, toilets left in a mess, the caretaker's corner, a hoop and benches in the hall, rusty bars, a bicycle, drums and crows in the yard. Paper screens no longer glow.
- **Mansion inside**: vases, plates, lamps, legs and columns are lathed and smooth (brass, glaze, glass, teak); the thakur dalan has steps, carved panels, brass lamps, garlands, a bell and old pictures; walls have wainscot, frames, family paintings, cracks, torn paper and vines; chequered marble or red cement floors with carpets; chandeliers, torn mosquito nets, a library ladder.
- **School walls**: panels broken to the laths or patched with boards, a hand washing poster, the timetable, children's drawings, stopped clocks and coat hooks (`zones/school/board.png`).
- **Both**: baked corner shade in the vertex colours, dust in the air, low fog outside (presets with volumetric fog), flickering candles, a ticking clock, dripping water, doors that creak by themselves.

## How it is made
- Marker names in the models ask for the living things: `Flame_`, `Dust_`, `Fog_`, `Rocker_`, `Clock_`, `Drip_`, `Crow_`, `Creak_`. `zones/haunted_house.gd` builds them.
- Wall writing and name plates are pictures, because Bangla and Japanese need real text shaping (`art/school_writing.py`, Windows text engine).
- Moonlight and curtains use `zones/mansion/shaft.gdshader` and `curtain.gdshader`; the light shows only when the shared `night` value is up.

## Commands (G = Godot, B = Blender, P = project venv Python)
    P games/island/art/school_writing.py
    B -b --factory-startup -P games/island/art/mansion.py
    B -b --factory-startup -P games/island/art/school.py
    python tools/gpu.py -- G --path games/island --import
    G --headless --path games/island -s zones/mansion/check_navigation.gd -- house=mansion   (and house=school)
    G --headless --path games/island -s tests/house_walk_test.gd -- house=mansion            (and house=school)

Run the two navigation checks after every change of a model: they also write `rooms.json`.

`house_walk_test.gd` walks the real player (0.35 x 1.8 m) up and down every stair, through every door both ways and to every marker. It bakes its own, wider navigation mesh to steer by, so it takes some minutes.

## After a merge
Run `tools/build_cover.py` and then `tools/place_plants.py`: the old cover map still hides the mansion's grass.

## Open
- `tests/horror_test.gd`: two checks fail, `Pad_help can be used` (school) and `Pad_hunt can be used` (mansion). The made-up player at the gate board asks for the neighbouring choice.
- The mansion now has locked rooms, so the balance numbers for a friend as the Nishi should be measured again with `tests/horror_balance.gd`.
- The cellar has only its candles for light.
- The creaks, drips and ticks have not been listened to.
