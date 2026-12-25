# Handover: gunfight and river port

## How it works
- Every gun has its own recoil path (`recoil_pattern` in its `.tres`: sideways, upwards for each shot; a long burst repeats
  the last five). The path starts again shortly after the trigger rests. Spread grows walking, in the air and on landing.
- Last round: a click and the bolt stays back. A magazine counts from the moment it goes in.
- Others' shots: a crack when a bullet passes close, far shots arrive late. Marks and sounds for concrete, metal, wood,
  earth, water, glass and cloth. Screen shake has a slider in Settings (Display).
- Grenades: frag, smoke, flash, fire. The arc shows the bounces. Pressing fire while holding pulls the pin of a frag or
  flash. Smoke hides from bots by its real size and puts fire out. A flash blinds bots too.
- Bots (`activities/port_bot.gd`): cover to cover, crouch and peek, every third one flanks, they call out what they see and
  never fire at what a wall or smoke hides. Easy sends its first shots wide. The level is `level`, a field of each bot; the
  board at the gate sets it for the port (`PortMatch.skill`), the raid sets its own.
- Port match: four friends a side, teams locked once it runs. Who is down watches a friend with the view key.
- Port: `art/port_build.py` with `art/port_dressing.py`, `port_goods.py` (lorries, forklifts, stacks, screens, tea
  corner, ground wear) and `port_signs.py` (the painted signs); after solid things moved, `art/port_navigation.gd`.
- Three lanes run from one team's end to the other's: the fence side (z -34.5), the middle yard and the shed side
  (z 54). Cover every 9 m along them; bots keep to one lane each and mostly push forward.
- Lamps come on at 17:00. The walls of the middle yard are occluders, and its small things are drawn to 65 m.

## Balance (100 health, no armour; time is from the first hit to the kill, body hits)
| Gun | Damage | Rounds/min | Full damage to / falls until (m) | Hits and time at 5 m | at 25 m | at 60 m | Head hits |
|---|---|---|---|---|---|---|---|
| M416 | 24 | 750 | 40 / 110 | 5, 0.32 s | 5, 0.32 s | 5, 0.32 s | 2 |
| AKM | 31 | 600 | 35 / 100 | 4, 0.30 s | 4, 0.30 s | 4, 0.30 s | 2 |
| AUG (3x) | 24 | 720 | 45 / 120 | 5, 0.33 s | 5, 0.33 s | 5, 0.33 s | 2 |
| M24 | 82 | 50 | 80 / 300 | 2, 1.20 s | 2, 1.20 s | 2, 1.20 s | 1 |
| Shotgun | 9 x 13 | 72 | 8 / 32 | 1 | 2, 0.83 s | 3, 1.67 s | 1 |
| UMP45 | 23 | 650 | 18 / 60 | 5, 0.37 s | 5, 0.37 s | 8, 0.65 s | 3 |
| Bizon | 19 | 700 | 16 / 55 | 6, 0.43 s | 6, 0.43 s | 10, 0.77 s | 3 |
| P90 | 17 | 900 | 20 / 65 | 6, 0.33 s | 7, 0.40 s | 10, 0.60 s | 3 |
| MAC-10 | 18 | 1050 | 10 / 40 | 6, 0.29 s | 8, 0.40 s | 13, 0.69 s | 3 |
| Desert Eagle | 47 | 220 | 14 / 55 | 3, 0.55 s | 3, 0.55 s | 4, 0.82 s | 1 |

## Checks
```
"$G" --headless --path games/island -s tests/gun_test.gd -- part=feel    # grenades, match, rules, bots, net
```
`part=bots time=180 level=Hard` runs eight bots; `part=net` starts three copies on port 25310.

## Weak or open
- No friends have played it: recoil, balance and the bots' levels are judged by numbers.
- First-person frames were looked at for the AKM, M24 and shotgun only.
- The warehouse racks and the low side of the lorries are dark at night.
- Draw calls: the port's own share is about 1000; with the island behind it a view westward at dusk reaches about
  3000 (the island alone is about 1900 there), over the 1500 aimed at. Frame time stays inside the budget.
- Bot grenades are frag only.
