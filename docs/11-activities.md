# Activities: rules

The host runs the rules. All activities build on `activities/activity.gd`.

| Activity | Players | State |
|---|---|---|
| Port arena | 1 to 8, bots fill up to 4 against 4 | playable |
| Island Hunt | 2 to 8 | playable |
| Camp raid | 1 to 8, two modes | playable, being polished |
| Horror night | 1 to 6 | playable, being polished, see [handover/horror.md](handover/horror.md) |
| Fishing, car race, boat race, football, ludo | 1 to 8 (ludo 2) | playable, see [handover/games.md](handover/games.md) |
| Exploration | any time | done, see [handover/exploration.md](handover/exploration.md) |

## Port arena

Choose a team at the port gate. First to 40 kills, or most kills after 8 minutes. You come back after 3 seconds.

## Island Hunt

- Anybody starts a vote (pause menu; F2 and F3 answer). It begins when 70% agree.
- Everybody against everybody, on the whole island, inside a circle that gets smaller.
- The dead become ghosts: faster, they can find people who hide, they talk with each other, and they can come back to life.

## Camp raid

A hidden army camp in the eastern mountains with a cove for boats. Zone `camp` in `world/layout.json`; roads `camp` and `cove`. Own design, own names.

**Both modes**
- No health comes back by itself, only from medkits. A map computer in the camp shows the area.
- Raiders have silenced guns and quiet shoes. Guards have stronger guns and noisy boots.
- Raiders can cut the power and the fences, use the tunnel or the cliff path, throw noise makers and wear uniforms.

**Mode A: friends against bot guards**
1. Switch off the alarm, 2. steal the files from the bunker, 3. blow up the radar, 4. escape by boat or truck.
- Guards walk patrols, become suspicious, search, and call the alarm.
- Three difficulty levels. More players, more guards.

**Mode B: friends against friends, 2 against 2 up to 4 against 4; bots fill empty places**
- 5 secrets lie in 8 possible places, so guards must keep moving. Guards don't see where the secrets are.
- Raiders win when they bring any 3 to the boat or the truck. A carrier who dies drops the secret.
- A guard who stays within 15 m of one secret for more than 20 seconds makes the radio crackle, and raiders hear it. This stops camping.
- Guards have repairs to do: generator, radar, cameras. The cameras work only with power.
- Two rounds with changed sides. The better total wins.

## Horror night

1 to 6 friends (8 at most) get out of the mansion or the old school before dawn, while a ghost hunts them: the Nishi of
the mansion or the onryo of the school. The computer plays her, or one of the friends does.

- **Two ways out**: 5 lost things to the altar, then the front gate; or fuse, bolt cutter and old keys at the back gate.
- **Locks and tools**: rooms and chests are shut with planks, a chain or a lock. One tool in the hands.
- **Hold her back**: torch in her face, salt or iron nails (thrown at her or across a doorway), the prayer bell.
- **Caught**: the screen says why. With few friends you wake by the gate again; else you are a spirit until a friend
  lights incense.
- **Fair play**: she acts only on what she saw or heard, opens hiding places without knowing who is in them, never stays
  to camp one, opens doors but no locks, and goes far away after a catch. After a quiet minute she comes to your part of
  the house.
- **Difficulty** at the board: Calm, Normal, Nightmare.

## Exploration

Lookout towers, 42 relics with clues, a journal, and a shared house where the finds are shown.
