class_name Layers
## Physics and render layers, as bit masks.

const WORLD := 1          # ground, buildings, props
const PLAYER := 2
const VEHICLE := 4
const HIT := 8            # hit boxes and targets
const INTERACT := 16
const LOOSE := 32         # shells, grenades, props that move

const RENDER_WORLD := 1
const RENDER_CAR := 2     # left out of the car's own lamp shadows
const RENDER_GUN := 4     # the gun in first person
