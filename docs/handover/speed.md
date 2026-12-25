# Speed work: handover

Numbers, method and rules for new places: [../12-speed.md](../12-speed.md).

## Works
- Driving no longer stalls; the worst village view needs 2,438 draw calls (target under 2,500).
- Nearest trees and bushes, which were culled by mistake, are drawn.
- Still meshes of every place are joined at load, checked by comparing 8 fixed views before and after.
- Low textures, keep-frame-rate setting, grass bending at the own player, loading progress signal.

## Weak or open
- Clean benchmark on an idle PC (`tools/gpu.py --alone`): GPU times and hitches above 25 ms are still unknown.
- Triangles went up to 4.6 M in the village, mostly the trees that are drawn now. If the GPU is over 11 ms, shorten `tree_range` or lighten the near tree meshes.
- The worst view is only just under the draw call target; camp and new places add to their own views only.
- Low needs 1.5 GB of video memory, at the limit of the target. Freeing the hidden originals of joined meshes would save about 100 MB.
- The swap to joined meshes is one short stop (0.25 s) a few seconds after start. Show a loading bar on `Island/Places.loading_progress` to hide it.
- Thin parts of far models (window bars) can thin out a little earlier than before.

## Ideas not done
Far stand-ins for houses, BC7 for close textures, measuring whether the occluders help.
