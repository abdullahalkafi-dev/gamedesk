# Server

Checked on 2026-12-25.

| Item | Measured |
|---|---|
| CPU | 4 virtual cores, AMD EPYC 9354P, about 99% idle |
| Memory | 15 GB total, 13 GB available |
| Disk | 193 GB total, 169 GB free |
| System | Ubuntu 24.04, Docker 29 |
| Ping | 39 ms average, 38-40 ms range, 0 of 40 packets lost |

**Verdict:** a good fit for this group. Steady ping matters more than low ping, and this one varies by only 2 ms. It was measured from one home connection, so each friend should test too.

## Shared with other services

The server also runs several websites, a game panel and a VPN. To protect them:

- The game server: at most 3 cores and 8 GB of memory (the owner's limit). It needs far less, see below.
- There is no swap, so memory limits are required.
- Existing containers, nginx sites and firewall rules stay as they are; we only add new ones.

## Needed before the first deploy (each needs approval)

- Two DNS records: one for the API, one for voice
- HTTPS certificates for both
- Firewall: UDP 27100-27109 (matches), UDP 7882 and TCP 7881 (voice)
- Daily backup of the database file

## The island on the real server

Tested on 2026-12-25 with `tools/server.py` and `tools/server_test.py`: test players on one PC at home join over the internet, walk, and play a port match with bots.

| Measured | 4 players, first try | 6 players, after the fixes |
|---|---|---|
| Ping inside the game | 60 ms | 57 ms |
| Packets lost | up to 0.4 % | up to 0.2 % |
| A friend's move is seen after | 147 ms | 93 ms |
| Longest standstill of a friend | 251 ms | 16 ms |
| A hit is answered after | 49 ms | 46 ms |
| Server | crashed in the match | ran on |

- One running island needed about 1.4 GB of memory then (2.3 GB with the evening version), 0.2 to 0.35 of a core when quiet and 0.8 of a core in a match with 6 players and bots.
- The build is 547 MB. The start takes about 8 s.
- When the PC at home is very busy, friends stand still for up to 0.6 s. That is the PC, not the line.

**Fixed because of this test:** the server drew bullet cases and played sounds and crashed; it used a full core while nobody played; friends moved with a fixed delay of 100 ms.

**How it runs there:** one folder, `/opt/gamedesk`, as a user without rights, and it ends by itself after two hours, or after the hours given. No firewall rule was changed: it uses a port that was already open for UDP and TCP and free. On 25 December, 17:15, it was started for 12 hours with the version the friends have.

**A new version of the game:** build the server from the same commit, start it, then hand out the new game. Starting puts out everybody who is playing, so ask first.

```
.venv/Scripts/python tools/server.py build <godot>
.venv/Scripts/python tools/server.py start <user@machine> <port> [hours]      then: stats, log, stop, remove
.venv/Scripts/python tools/server_test.py <godot> <address:port> 6 [tcp] [part=walk,match,drive,horror]
```

**The address on the start page** comes from a file `server.txt` (`address:port`) beside the exe. `tools/export_game.py` copies it from `.gamedesk/server.txt` in the user folder of the PC that builds, so the address is never in this repo.

## Homes that let no UDP through

The game speaks UDP. On 25 December a home line answered ping, but for hours not one UDP packet came back from the server, so nobody could join from there. Later that evening it worked again.

- `Join` tries UDP for 4 s and then carries the same packets over TCP to the same port number (`core/tunnel.gd`). Players notice only that joining takes longer.
- The server listens on both. Its port must be open for UDP and TCP.
- `direct_for = 0` in `Net`, or the word `tcp` behind `tools/server_test.py`, forces the TCP way.

| Measured on the real server, from one home | 2 players, UDP | 2 players, TCP | 4 players, TCP |
|---|---|---|---|
| Ping inside the game, middle | 85 ms | 55 ms | 61 ms |
| Packets lost, most | 2.0 % | 0.8 % | 0.5 % |
| A friend's move is seen after | 90 ms | 89 ms | 92 ms |
| A hit is answered after | 53 ms | 52 ms | 103 ms |

Driving and the horror night, 2 and 3 players over UDP:

| Measured | Result |
|---|---|
| Joining, once the island is loaded | 0.14 s |
| Seat in a car after | 55 ms |
| The car's move is seen after | 170 to 184 ms |
| Longest standstill of the car | 24 ms |
| Where the car stops, between players | the same place |
| Where the ghost is, between players | at most 0.1 m apart |

**Fixed because of this test**
- Who joined while the island was still loading had a slow line for the first seconds (up to 5 s until a seat in a car was theirs). `Join` now waits until the island is loaded.
- A PC that stops for some seconds was thrown out after 4 to 10 s. Now it has 10 to 20 s.

**Not measured well:** six players from one PC. Six copies of the game fill its processor and memory, and most of them could not join in time. The server was at half a core then.

## Still unknown

- Real friends from different homes, with real voices.
- The camp raid and the helicopter on the server.
- For good use: an own port (needs one firewall rule), a start by itself after a restart, and a place where found relics are kept.
