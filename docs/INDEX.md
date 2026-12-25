# Documentation index

| Doc | What it answers |
|---|---|
| [01-feature-audit.md](01-feature-audit.md) | What we build now, later, or never |
| [02-tech-stack.md](02-tech-stack.md) | Which tools, and why |
| [03-architecture.md](03-architecture.md) | Folders, joining, latency, voice |
| [04-server.md](04-server.md) | Measured server capacity and limits |
| [05-roadmap.md](05-roadmap.md) | Build order and the test that ends each phase |
| [06-assets.md](06-assets.md) | Asset formats, limits and the shopping list |
| [07-graphics-and-size.md](07-graphics-and-size.md) | Graphics presets, measured FPS, download size |
| [../assets_src/SOURCES.md](../assets_src/SOURCES.md) | Where every asset came from, and its licence |
| [screenshots/](screenshots/) | Real in-game screenshots |
| [Launcher](mockups/launcher.png), [lobby](mockups/lobby.png), [HUD](mockups/hud.png) | Target layouts. The 3D models are placeholders, not the final look. |
| [changelog/](changelog/) | Detailed notes per change |

## Rules

- A change to a decision updates its doc in the same commit.
- Every change gets one line in the root `CHANGELOG.md`. Big ones also get a file in `changelog/`, named `YYYY-MM-DD-topic.md`.
- Server addresses, passwords and keys never go in this repo.
