# Graphics presets and download size

> These numbers are from the look test in `games/tdm`. The island: exe and data 1.05 GB now, budget 5 to 6 GB installed. A clean benchmark is still open.

Measured with the look test at 1920x1080 on a GTX 1660 Ti and Ryzen 5 5600G, over a fixed 8-second camera route per preset.

| Preset | Average FPS | Slowest 1% | GPU time per frame |
|---|---|---|---|
| Low, light renderer | 845 | 709 | 1.0 ms |
| Low | 447 | 200 | 2.1 ms |
| Medium | 193 | 165 | 5.0 ms |
| High | 126 | 110 | 7.8 ms |
| Ultra | 67 | 59 | 14.7 ms |

The yard has no players, bots or effects yet. Expect lower numbers in a full match; the target stays 100 FPS on High.

## Presets

| | Low | Medium | High | Ultra |
|---|---|---|---|---|
| Meant for | Built-in graphics (5600G) | Older or small cards | GTX 1660 Ti and similar | Stronger than a 1660 Ti |
| Render resolution | 67% | 100% | 100% | 100% + FSR 2 smoothing |
| Sun shadows | 1 layer, 32 m | 2 layers, 50 m | 4 layers, 70 m | 4 layers, 90 m, sharpest |
| Contact shading (SSAO) | Off | Low | Medium | High + bounced colour (SSIL) |
| Reflections | Room probe | Room probe | Probe + live reflections | Probe + sharper live reflections |
| Light shafts | Off | Off | On | On, finer |

- Textures, models, baked bounce light and decals are the same on every preset. That is why Low still looks good.
- The game picks a preset on first start. Players can change it at any time.
- PCs without a graphics card also switch to a lighter renderer, which needs about half the GPU time.
- Presets never change what is visible to a player: same map, same cover, same view distance.

## Built-in graphics (5600G)

**Not tested yet.** This PC's built-in graphics is switched off in the BIOS.

Estimate: it has about a third of the GTX 1660 Ti's computing power and a sixth of its memory speed. If frames take 3 to 6 times longer, Low with the light renderer needs about 3 to 6 ms, well inside the 16.7 ms needed for 60 FPS. A real test must confirm this.

## Godot or Unreal: size

| | Godot | Unreal 5 |
|---|---|---|
| Engine on the developer's PC | 0.5 GB with export files (measured) | Tens of GB; users report 35 GB and up, and 100 GB or more free space needed while installing |
| Linux game server | Included | Needs the engine's source build; users report 100 to 400 GB |
| Look test build | **453 MB installed, 297 MB zipped** (measured) | Not built. Roughly 0.6 to 1.5 GB for the same content (estimate) |
| Finished TDM game | 1 to 2 GB (estimate) | 4 to 10 GB (estimate) |

The finished-game estimate assumes 3 maps, 10 guns, 4 outfits, animations and sound.

**Decision: stay with Godot.** The look test meets the visual target on the 1660 Ti, and Low leaves room for PCs without a card. Unreal's best features, Lumen and Nanite, are the ones those PCs would have to turn off.
