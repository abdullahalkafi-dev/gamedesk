# Old places: port, villages, shrine, vehicles, night

## Works
- Port: signs fit, closed warehouse gables, brighter dry floors, lamp pools, 10 explosive barrels, steel sounds on metal.
- Night: warm pools under lamps, brighter rooms, less haze glow.
- Vehicles: everybody sits on the seat and holds wheel, bar or oar; motor boat at the bazaar jetty.
- Places to sit (zones/sit_spot.gd, table in zones/seats.gd): F sits, F or a movement key stands up, host decides.
- Notice board panel with map pins, wardrobe opens the character screen, tea at the village stall.
- Sounds: doors, shrine bell, tea, sitting, oar, rickshaw bell; wood and steel footsteps.
- Life (zones/life): flags, steam, birds, pond fish, sleeping cat.

## Weak
- Port navigation mesh not rebaked for the barrels.
- Night lamp ranges not benchmarked on a quiet PC.
- Sit pose seen by another player checked by test only, not by picture. Verandah edges are not seats.
- Notice board shows "Coming soon" until an Activity with the same title exists (see NOTICES).
- Rickshaw bell lives in vehicles/rickshaw.gd; do not add a second horn to the rickshaw.
- Temple bell sound is unused: only the shrine hall has a bell. Mansion doors are silent.

## Commands (in games/island)
- python art/port_build.py
- blender -b --factory-startup --python art/cat.py
- godot --headless --path . -s tests/places_test.gd   (network: one with "-- host", one with "-- join")
