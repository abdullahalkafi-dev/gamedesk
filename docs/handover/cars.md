# Cars and other vehicles

## What is there

- 63 parked road vehicles (`vehicles/parking.gd`, table `CARS`): four beside the start, one or more at every place and in lay-bys.
- Kinds that take turns: coupe, jeep, CNG auto-rickshaw, sedan, kei truck. Models of the last four: `art/vehicles_cars.py` (add `-- sedan kei` to build only some).
- Keys in a vehicle: WASD drive, Space handbrake and drift, Shift boost, H horn, L lights, R other seat, F get out. Hold P: put the car back on the road. On foot, hold P: call a car.
- Nobody stays stuck: F works from every side, getting out always finds a free place, a car on its roof turns back after 2 s.

## Roads and cars

- No ground may lie over a road: `tools/clear_roads.py`. No plant stands on one: `tools/place_plants.py`.
- The wheels are rays. `_add_bump_stop` in `vehicles/car.gd` puts a ball inside each wheel that touches the road before the tyre sinks in. Its size comes from `up` in `vehicles/vehicle_list.gd`.
- Bridge walls are 1.6 m high for cars, higher than they look (`world/roads.gd`).

## Cost of parked vehicles

- A still, empty car or rickshaw dozes: frozen, no script per frame, one joined mesh shared by its kind (`vehicles/parked_mesh.gd`). The host wakes it when somebody takes a seat or a vehicle comes near.
- Beyond 60 m every vehicle is one mesh of one surface; beyond 350 m nothing is drawn.
- All vehicles together: 51 draw calls in the start view, 33 in the bazaar, 18 in the village (High).

## Checks

`tests/vehicle_test.gd` (parked cars stand free, level and dry), `tests/vehicle_stuck_test.gd` (ten tight places for each kind), `tests/life_test.gd -- vehicles`.

`tests/road_test.gd -- part=along|dirt|across|play`: cars on every road, both ways, across from the grass, and flat out. After 25 December's changes `along` passes, `play` fails three checks, see [open-jobs.md](open-jobs.md).

A new parking place must pass `tests/parking_spots.gd`. Keep the race road free, also the turn at its end.

## Open

- Races use coupes only, in different colours, so everybody has the same car.
- No motorbike.
- Boats and helicopters never doze. A helicopter flying far off shows a still rotor.
- The new kinds reuse the old engine sounds at another pitch.
