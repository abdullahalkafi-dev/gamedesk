# Tech stack

| Part | Choice | Why |
|---|---|---|
| Launcher | **Tauri 2** (Rust shell) + TypeScript UI | Far smaller installer than Electron and less memory. Uses the WebView2 already in Windows 11. |
| Games | **Godot 4.8** (Forward+ renderer, Mobile renderer on weak PCs) | Small builds, fast start, free, and a Linux server export without compiling the engine. |
| Game code | Typed GDScript; Rust only for a measured hot spot | One language for client and server, readable, easy to test. |
| Asset scripts | Python (Blender, textures) | Used only while building the game. Never shipped. |
| Physics | Jolt (built into Godot) | Faster and steadier than the older Godot physics. |
| Netcode | ENet over UDP + [netfox](https://github.com/foxssake/netfox) | Prediction and rollback already exist there. Must pass the phase 1 latency test. |
| Platform API | One Node.js + TypeScript service, WebSocket for live updates | Accounts, friends, parties, rooms. |
| Database | SQLite | One file, simple backup, ample for 20 users. |
| Voice | **LiveKit**, self-hosted | WebRTC voice with echo and noise control. Screen share is possible later. |
| Server | Docker on the existing VPS | Isolated from the sites already running there. |
| 3D prep | Blender 5.3 (installed) | Clean up, optimise and export assets. |

## Electron or Rust?

Rust, through Tauri, for the **launcher only**. This choice does not affect game FPS: the launcher starts the game as a separate native program. FPS depends on the engine, assets and lighting.

## Godot or Unreal?

| | Godot 4.8 | Unreal 5 |
|---|---|---|
| Best possible visuals | Very good | **Best** |
| Download and start time | **Small, fast** | Large, slower |
| Runs on mid-range PCs | **Easier** | Needs heavy tuning |
| Linux game server | **Direct export** | Needs an engine source build |
| Files | **Plain text, reviewable** | Mostly binary, needs manual editor work |

**Decision: Godot,** because the hub must stay light and many small games will be added.

**Risk:** visuals are the top priority, and Unreal's ceiling is higher. The look test exists to settle this before gameplay is written. It is built and meets the speed target; the look needs final approval. Numbers and sizes: [07-graphics-and-size.md](07-graphics-and-size.md).

## Performance targets

Reference PC: GTX 1660 Ti, Ryzen 5 5600G, 1080p. These are targets, not measurements.

- 100 FPS on High, 60 FPS or more on Low for weaker PCs
- Frame time under 10 ms, with no shader stutter after loading
- Launcher under 200 MB of memory with voice on
- Game download under 2 GB

Measured results: [07-graphics-and-size.md](07-graphics-and-size.md)

How we reach the visual target cheaply: baked lighting, reflection probes, LODs, occlusion culling, 2K textures, light fog, FSR upscaling, and shaders compiled at load.
