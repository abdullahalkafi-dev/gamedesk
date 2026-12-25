# The island: plan

One shared 2 x 2 km island for 2 to 8 friends. You spawn in a mixed Japanese and Bangladeshi bazaar and walk, drive or sail to things to do. No loading screens between places.

## Places

| Place | What is there | What you do |
|---|---|---|
| Bazaar (centre) | Torii gate, tea stalls, ramen shop, rickshaws, lanterns, river promenade | Spawn, hang out, mini-games, pick activities |
| Japanese village (north-west) | Wooden houses, shrine on the hill, bamboo, rice terraces, sakura | Shrine puzzles, climbing, hill driving |
| Bangladeshi village (south-west) | Tin-roof houses, ponds, paddy fields, ghat, wooden boats | Fishing, boat races, hidden items |
| River port (east) | Container yard, warehouse, cranes, ships | Team deathmatch |
| Army camp (north-east) | Bunker, radar, fences, tunnel, cove with a boat (half built) | Camp raid |
| Foggy forest (west) | Abandoned zamindar mansion, old Japanese school | Horror |
| Also | Hot spring, pagoda lookout, lighthouse, beach, waterfall | Exploration |

Positions, heights, roads and rivers: `games/island/world/layout.json`. Everything else reads that file.

## Stages

Each stage ends with a tested build that can be played.

1. **Base:** terrain, water, roads, humans, swimming, car, truck, boat, multiplayer for 8
2. **Look:** sakura and other plants, both villages, bazaar, water, light
3. **People:** female and male characters, faces, outfits, emotes, voice with lip movement
4. **Port:** team deathmatch with 10 guns, sights, grenades, scores and bots
5. **Horror:** mansion and school, one ghost, 2 to 6 players
6. **Exploration:** towers, relics, clues, shared house, day and night, rain
7. **Island Hunt:** everybody against everybody on the whole island, with ghosts
8. **Camp raid:** an army camp, against bot guards or friends against friends

Rules: [11-activities.md](11-activities.md). State: [HANDOVER.md](HANDOVER.md).

## Decisions

- **Engine:** Godot 4.8, one project in `games/island`. The look test in `games/tdm` stays only as a reference and leaves when the port is done.
- **Network:** the host (a player or a server) decides about shared things: matches, damage, doors, items, vehicles' seats. Each player's own PC decides that player's movement, and the driver's PC decides the vehicle. This feels instant and is safe enough among friends.
- **Light:** outdoors is fully live, because of day and night. Models carry baked occlusion in their vertex colours.
- **Style:** semi-realistic, warm and colourful.

## Targets

| | High | Low |
|---|---|---|
| PC | GTX 1660 Ti, 1080p | Ryzen 5 5600G without a card |
| Frame rate | 60 or more everywhere | about 60 (estimate; not testable here) |
| Triangles in view, shadows included | under 4 million | under 1.5 million |
| Draw calls in view | under 2500 | under 1200 |
| Texture memory | under 3.5 GB | under 1.5 GB |
