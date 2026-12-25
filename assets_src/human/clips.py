"""Animation clips. Every clip is a small function of time that returns a pose; the poses are solved with the
skeleton's own hand and foot goals and stored as plain bone rotations, so they work in any engine.
Directions here are Blender's: the character looks along -Y, its left is +X."""
import math
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
import body as B
import rig as R

FPS = 30
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
SIDES = (("Left", 1), ("Right", -1))
WALK_SPEED, WALK_FRAMES = 1.10, 32
RUN_SPEED, RUN_FRAMES = 3.00, 20
# driving position measured in retro_coupe, for a driver scaled by DRIVER_SCALE
DRIVER_SCALE = .80
COUPE_HIPS = Vector((.315, .155, .553))
COUPE_WHEEL, COUPE_RIM, COUPE_RIM_THICK = Vector((.315, -.120, .745)), .155, .016
COUPE_FLOOR = .322
WHEEL_UP = Vector((0, -.31, .951)).normalized()
CHAIR = .50                                          # seat height for stand_up


def s01(a, b, x):
    t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def pulse(t, at, rise=.07, hold=.03, fall=.13):
    return s01(at - rise, at, t) * (1 - s01(at + hold, at + hold + fall, t))


def wave(t, period, phase=0.0):
    return math.sin(2 * math.pi * (t / period + phase))


class Pose:
    def __init__(self):
        self.turns, self.hips, self.goals, self.poles, self.face = {}, Vector(), {}, {}, {}
        self.hands = self.feet = False

    def turn(self, bone, axis, deg):
        """Turn a bone about a body direction, as seen in the rest pose."""
        q = Quaternion(axis, math.radians(deg))
        self.turns[bone] = q @ self.turns.get(bone, Quaternion())
        return self

    def lean(self, deg, *bones):
        """Bend forwards (positive) or backwards, shared between the bones."""
        for b in bones:
            self.turn(b, X, deg / len(bones))

    def blink(self, t, *times):
        k = min(1, sum(pulse(t, a) for a in times))
        self.face["eyeBlinkLeft"] = self.face["eyeBlinkRight"] = k


def direction(bone):
    h, t, _ = R.BONES[bone]
    return (R.to_blender(t) - R.to_blender(h)).normalized()


def curl(p, side, s, mcp, pip, dip, thumb=(0, 0, 0), spread=0.0):
    back = Vector((B.BACK[0] * s, 0, B.BACK[2]))
    for i, f in enumerate(("Index", "Middle", "Ring", "Little")):
        for part, d in (("Proximal", mcp), ("Intermediate", pip), ("Distal", dip)):
            d = d[i] if isinstance(d, (tuple, list)) else d
            n = f"{side}{f}{part}"
            p.turn(n, direction(n).cross(-back).normalized(), d)
        if spread:
            p.turn(f"{side}{f}Proximal", back, spread * (1.5 - i) * s * -1)
    across = Vector((0, 1, 0))                         # from the thumb towards the little finger
    for part, d in zip(("Metacarpal", "Proximal", "Distal"), thumb):
        n = f"{side}Thumb{part}"
        aim = (-back * .75 + across * .65).normalized() if part == "Metacarpal" else (across * .9 - back * .35).normalized()
        p.turn(n, direction(n).cross(aim).normalized(), d)


def arm_down(p, side, s, swing=0.0, out=8.0, elbow=14.0, twist=0.0):
    """Arm hanging beside the body. swing: forwards in degrees."""
    d = direction(side + "UpperArm")
    p.turn(side + "UpperArm", Y, s * (45 - out - 9))
    p.turn(side + "UpperArm", X, -swing)
    p.turn(side + "Shoulder", Y, s * 9)
    p.turn(side + "LowerArm", d.cross(-Y).normalized(), elbow)
    if twist:
        p.turn(side + "Hand", d, twist * s)


def rest_hand(p, side, s, k=1.0):
    curl(p, side, s, (12 * k, 15 * k, 18 * k, 21 * k), (22 * k, 25 * k, 28 * k, 30 * k), 14 * k, (6 * k, 8 * k, 10 * k))


def breathe(p, k):
    p.lean(-1.5 * k, "Chest", "UpperChest")
    p.lean(.8 * k, "Neck")
    for side, s in SIDES:
        p.turn(side + "Shoulder", Y, -1.6 * k * s)


def foot_goal(p, side, s, ankle, pitch=0.0, toes=0.0, yaw=0.0):
    """ankle: Blender position. pitch: toes up in degrees. toes: extra bend of the toe joint, up."""
    rest = R_REST[side + "Foot"].to_3x3()
    r = Matrix.Rotation(math.radians(yaw * s), 3, "Z") @ Matrix.Rotation(math.radians(-pitch), 3, "X") @ rest
    p.goals[side + "Foot"] = Matrix.Translation(ankle) @ r.to_4x4()
    if toes:
        p.turn(side + "Toes", X, -toes)
    p.feet = True


R_REST = {}
ANKLE = {side: R.to_blender(B.ANKLE * np.array([s, 1, 1])) for side, s in SIDES}
HEEL = Vector((0, .055, -.085))                      # from the ankle to the ground under the heel
BALL = Vector((.006, -.128, -.085))                  # from the ankle to the ground under the ball


def pitched(v, deg):
    return Matrix.Rotation(math.radians(-deg), 3, "X") @ v


def standing_feet(p, wide=0.0):
    for side, s in SIDES:
        foot_goal(p, side, s, ANKLE[side] + Vector((s * wide, 0, 0)), 0, 0, 7)


# ------------------------------------------------------------------ the clips
def idle(t):
    p = Pose()
    b, sway = wave(t, 4), wave(t, 8)
    p.hips = Vector((.012 * sway, 0, -.006 - .002 * b))
    p.turn("Hips", Y, 1.0 * sway)
    p.turn("Spine", Y, -1.2 * sway)
    p.lean(1.0, "Spine")
    breathe(p, b)
    p.turn("Head", Z, 5 * wave(t, 8, .15))
    p.lean(1.0 * wave(t, 8, .4) + 1, "Head")
    for side, s in SIDES:
        arm_down(p, side, s, 2 + 1.2 * wave(t, 8, .1 * s), 8.5 + .6 * b, 15 + 1.5 * wave(t, 8, .3))
        rest_hand(p, side, s, 1 + .06 * wave(t, 8, .2 * s))
    standing_feet(p, .01)
    p.blink(t, 1.3, 4.4, 4.75, 7.0)
    p.face["mouthSmileLeft"] = p.face["mouthSmileRight"] = .10
    return p


TOE = Vector((.010, -.215, -.074))                   # from the ankle to the underside of the toe tip


def _step(u, speed, period, stance, front, strike, off, lift, back=0.0, clear=.020):
    """One foot. u: 0 at touchdown. Returns the ankle (forward, up), foot pitch, toe bend."""
    travel = speed * period
    rise = lambda deg: .0060 * (deg / 52) ** 2                 # a bent sole pushes the ankle up a little
    if u < stance:
        ground = front - travel * u                       # where a flat foot's ankle would be
        q = u / stance
        heel = strike * (1 - s01(0, .20, q))
        lift_ = off * s01(.52, 1.0, q)
        if heel > 0:
            v = pitched(-HEEL, heel) + HEEL
            return ground + -v.y, .085 + v.z, heel, 0
        v = pitched(-BALL, -lift_) + BALL
        return ground - v.y, .085 + v.z + rise(lift_), -lift_, lift_
    q = (u - stance) / (1 - stance)
    v0 = pitched(-BALL, -off) + BALL
    a = (front - travel * stance - v0.y, .085 + v0.z + rise(off))
    v1 = pitched(-HEEL, strike) + HEEL
    b = (front - v1.y, .085 + v1.z)
    e = s01(0, 1, q)
    m0, m1 = -travel * (1 - stance) * .55, -travel * (1 - stance) * .75    # leave and land with the ground's speed
    h00, h10, h01, h11 = 2 * q ** 3 - 3 * q ** 2 + 1, q ** 3 - 2 * q ** 2 + q, -2 * q ** 3 + 3 * q ** 2, q ** 3 - q ** 2
    fwd = h00 * a[0] + h10 * m0 + h01 * b[0] + h11 * m1
    up = a[1] * (1 - e) + b[1] * e + lift * math.sin(math.pi * q) ** 1.3 + back * math.sin(math.pi * min(1, q * 1.45)) ** 2
    pitch = -off * (1 - s01(0, .55, q)) + strike * s01(.45, .95, q) - (back * 90) * math.sin(math.pi * min(1, q * 1.45)) ** 2
    bend = off * (1 - s01(0, .25, q))
    tip = pitched(BALL, pitch).z * (bend / off) + min(pitched(BALL, pitch).z, pitched(TOE, pitch).z) * (1 - bend / off)
    up = max(up, clear * math.sin(math.pi * q) ** .5 - min(tip, pitched(HEEL, pitch).z))     # the toes never scrape the ground
    return fwd, up, pitch, bend


def walk(t):
    p, T = Pose(), WALK_FRAMES / FPS
    c = t / T
    for side, s, ph in (("Left", 1, 0.0), ("Right", -1, .5)):
        u = (c + ph) % 1
        f, z, pitch, toe = _step(u, WALK_SPEED, T, .62, .335, 17, 40, .035)
        foot_goal(p, side, s, Vector((s * .083, -f - .000, z)), pitch, toe, 4)
        arm_down(p, side, s, 3 - 20 * math.cos(2 * math.pi * (u - .02)), 6, 20 - 9 * math.cos(2 * math.pi * (u - .06)))
        rest_hand(p, side, s, 1.15)
    w = 2 * math.pi * c
    p.hips = Vector((.017 * math.sin(w - .25), 0, -.030 + .015 * -math.cos(2 * w - .55)))
    yaw, roll = 5.0 * -math.cos(w), 2.6 * math.sin(w)
    p.turn("Hips", Z, yaw)
    p.turn("Hips", Y, roll)
    p.lean(2.0, "Hips")
    p.turn("Spine", Y, -roll * .6)
    p.turn("Spine", Z, -yaw * .6)
    p.turn("Chest", Z, -yaw * .7)
    p.turn("UpperChest", Z, -yaw * .5)
    p.turn("Neck", Z, yaw * .4)
    p.turn("Head", Z, yaw * .4)
    p.lean(-1.5 + .8 * math.cos(2 * w), "Head")
    p.blink(t, .55)
    return p


def run(t):
    p, T = Pose(), RUN_FRAMES / FPS
    c = t / T
    for side, s, ph in (("Left", 1, 0.0), ("Right", -1, .5)):
        u = (c + ph) % 1
        f, z, pitch, toe = _step(u, RUN_SPEED, T, .33, .24, 6, 52, .10, .27)
        foot_goal(p, side, s, Vector((s * .065, -f, z)), pitch, toe, 2)
        arm_down(p, side, s, 6 - 36 * math.cos(2 * math.pi * (u - .02)), 21, 88 - 14 * math.cos(2 * math.pi * (u - .05)))
        p.turn(side + "LowerArm", Z, s * (-3 + 9 * math.cos(2 * math.pi * (u - .02))))
        curl(p, side, s, 40, 55, 30, (12, 18, 20))
    w = 2 * math.pi * c
    p.hips = Vector((.008 * math.sin(w - .6), 0, -.058 - .036 * math.cos(2 * (w - 2 * math.pi * .165))))
    yaw = 8.0 * -math.cos(w)
    p.turn("Hips", Z, yaw)
    p.lean(8, "Hips")
    p.lean(4, "Spine", "Chest")
    p.turn("Spine", Z, -yaw * .8)
    p.turn("Chest", Z, -yaw * .9)
    p.turn("UpperChest", Z, -yaw * .5)
    p.turn("Head", Z, yaw * .9)
    p.lean(-10, "Neck", "Head")
    p.face["jawOpen"] = .12
    return p


SPEECH = [(.20, "viseme_E"), (.34, "viseme_L"), (.50, "viseme_O"), (.72, "viseme_rest"), (.95, "viseme_MBP"), (1.10, "viseme_A"), (1.26, "viseme_I"),
          (1.42, "viseme_FV"), (1.58, "viseme_E"), (1.72, "viseme_MBP"), (1.88, "viseme_I"), (2.08, "viseme_rest"), (2.40, "viseme_L"), (2.54, "viseme_A"),
          (2.70, "viseme_U"), (2.86, "viseme_MBP"), (3.00, "viseme_O"), (3.18, "viseme_I"), (3.34, "viseme_A"), (3.52, "viseme_FV"), (3.66, "viseme_U"),
          (3.82, "viseme_L"), (3.98, "viseme_E"), (4.14, "viseme_I"), (4.36, "viseme_MBP"), (4.52, "viseme_A"), (4.74, "viseme_rest")]


def talk(t):
    p = idle(t * 8 / 5)
    p.face = {}
    for i, (a, v) in enumerate(SPEECH):
        if v == "viseme_rest":
            continue
        a0 = SPEECH[i - 1][0] if i else a - .13
        a1 = SPEECH[i + 1][0] if i + 1 < len(SPEECH) else a + .15
        k = s01(max(a0, a - .16), a, t) * (1 - s01(a, min(a1, a + .18), t))
        p.face[v] = max(p.face.get(v, 0), k * (.80 if v in ("viseme_A", "viseme_O") else .95))
    p.blink(t, .85, 2.25, 4.0)
    p.face["browInnerUp"] = .55 * (s01(.2, .5, t) * (1 - s01(.9, 1.3, t)) + s01(2.4, 2.7, t) * (1 - s01(3.1, 3.6, t)))
    p.face["mouthSmileLeft"] = p.face["mouthSmileRight"] = .18 + .2 * s01(4.2, 4.6, t) * (1 - s01(4.7, 5.0, t))
    p.lean(2.5 * wave(t, 1.25) + 2 * wave(t, 2.5, .2), "Head")
    p.turn("Head", Z, 6 * wave(t, 5, .1))
    p.turn("Head", Y, 3 * wave(t, 2.5))
    up = s01(.1, .8, t) * (1 - s01(4.2, 4.95, t))
    for side, s in SIDES:
        k = up * (1 if s < 0 else .72)
        beat = wave(t, 1.25, .12 if s > 0 else 0) * k
        d = direction(side + "UpperArm")
        p.turn(side + "UpperArm", X, -(16 + 5 * beat) * k)
        p.turn(side + "UpperArm", Y, -s * 6 * k)
        p.turn(side + "LowerArm", d.cross(-Y).normalized(), (62 + 11 * beat) * k)
        p.turn(side + "LowerArm", Z, s * -12 * k)
        p.turn(side + "Hand", d, -s * (24 + 12 * beat) * k)
        curl(p, side, s, -4 * k, -10 * k, -6 * k, (-6 * k, -4 * k, 0), 3 * k)
    return p


def wave_hand(t):
    p = idle(t * 8 / 3)
    k = s01(.05, .55, t) * (1 - s01(2.35, 2.95, t))
    side, s = "Right", -1
    base = Pose()
    arm_down(base, side, s, 2, 7, 15)
    up = Pose()
    d = direction("RightUpperArm")
    up.turn("RightShoulder", Y, 9)
    up.turn("RightUpperArm", Y, 40)                       # out to the side, a little above the shoulder
    up.turn("RightUpperArm", X, -14)
    up.turn("RightUpperArm", direction("RightUpperArm"), 0)
    swing = 17 * math.sin(2 * math.pi * 2.2 * (t - .5)) * s01(.45, .7, t) * (1 - s01(2.15, 2.4, t))
    up.turn("RightLowerArm", d.cross(Vector((.10, -.25, 1))).normalized(), 98 + swing)
    up.turn("RightHand", d, 55)                          # palm to the front
    up.turn("RightHand", Vector((0, 1, 0)), swing * .45)
    for b in ("RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"):
        a, c = base.turns.get(b, Quaternion()), up.turns.get(b, Quaternion())
        p.turns[b] = a.slerp(c, k)
    curl(p, side, s, -13 * k, -22 * k, -10 * k, (-10 * k, -8 * k, -6 * k), 5 * k)
    p.turn("Head", Z, -4 * k)
    p.turn("Head", Y, -3 * k)
    p.face["mouthSmileLeft"] = p.face["mouthSmileRight"] = .10 + .65 * k
    p.face["browInnerUp"] = .3 * k
    p.blink(t, 1.6)
    return p


def seat_point(v):
    """A place in the coupe, seen from the driver's hips and in the driver's own size."""
    return (v - COUPE_HIPS) / DRIVER_SCALE + R.to_blender(R.BONES["Hips"][0])


HAND_LOWEST = -26.0                                  # degrees below the middle of the wheel


def driving(t, steer, look=0.0):
    """Sitting at the wheel. steer: wheel angle in degrees, positive to the left."""
    p = Pose()
    b = wave(t, 4)
    p.lean(-38, "Hips")
    p.lean(15, "Spine", "Chest")
    p.lean(9, "UpperChest")
    p.lean(8, "Neck")
    p.lean(6, "Head")
    breathe(p, b * .7)
    p.turn("UpperChest", Y, steer * .035)
    p.turn("UpperChest", Z, steer * .16)                 # the far shoulder follows the wheel
    p.turn("Neck", Z, steer * -.16)
    p.turn("Head", Z, look)
    p.turn("Head", Y, steer * -.03)
    centre, away = seat_point(COUPE_WHEEL), X.cross(WHEEL_UP)
    rim, thick = COUPE_RIM / DRIVER_SCALE, COUPE_RIM_THICK / DRIVER_SCALE
    for side, s, at in (("Left", 1, 12.0), ("Right", -1, 168.0)):
        a = at - steer                                          # near the lap the lower hand stops and the rim slides through it
        a = math.radians(max(a, HAND_LOWEST) if s > 0 else min(a, 180 - HAND_LOWEST))
        out = X * math.cos(a) + WHEEL_UP * math.sin(a)
        thumb = (WHEEL_UP * math.cos(a) - X * math.sin(a)) * s
        c, sn = math.cos(math.radians(28)), math.sin(math.radians(28))
        fingers, back = away * c - out * sn, out * c + away * sn
        m = Matrix((fingers.cross(back), fingers, back)).transposed()
        grip = centre + out * rim
        p.goals[side + "Hand"] = Matrix.Translation(grip - fingers * .082 + back * (.0125 + thick) - thumb * .004) @ m.to_4x4()
        p.poles[side + "Elbow"] = grip + Vector((s * .42, .42, -.55))
        curl(p, side, s, (52, 54, 56, 58), (62, 62, 62, 62), 34, (22, 14, 22))
        p.turn(side + "Shoulder", Z, -s * (9 + .20 * max(0, -s * steer)))
    p.hands = True
    floor = seat_point(Vector((0, 0, COUPE_FLOOR))).z
    for side, s, y in (("Left", 1, -.478), ("Right", -1, -.490)):          # ankles, in the car
        ankle = Vector((s * .135, seat_point(Vector((0, y, 0))).y, floor - pitched(HEEL, 36).z))
        foot_goal(p, side, s, ankle, 36, 0, 5)
        p.poles[side + "Knee"] = Vector((s * .75, -.45, 1.9))
    p.blink(t, 1.1, 3.6, 6.3)
    return p


def sit_drive(t):
    return driving(t, 5 * wave(t, 4, .1) + 3 * wave(t, 8 / 3), 4 * wave(t, 8, .2))


TURN_FRAMES = 120


def turn_angle(t):
    """Wheel angle in turn_wheel: 0, 60 left at 1 s, 0 at 2 s, 60 right at 3 s, 0 at 4 s."""
    return 60 * math.sin(2 * math.pi * t / 4)


def turn_wheel(t):
    a = turn_angle(t)
    return driving(t, a, a * .22)


def stand_up(t):
    p = Pose()
    lean_in = s01(0, .75, t) * (1 - s01(.95, 1.75, t))
    up = s01(.70, 1.85, t)
    end = idle(0)
    seat_y = .40                                            # the hips start this far behind the feet
    p.hips = Vector((0, seat_y * (1 - up) - .07 * lean_in * (1 - up), (CHAIR + .10 - .960) * (1 - up) - .006 * up))
    back = 1 - s01(0, .6, t)
    p.lean(-6 * back + 34 * lean_in, "Hips")
    p.lean(4 * back + 14 * lean_in + 1.0 * up, "Spine", "Chest")
    p.lean(-20 * lean_in, "Neck", "Head")
    for side, s in SIDES:
        foot_goal(p, side, s, ANKLE[side] + Vector((s * .01, 0, 0)), 0, 0, 7)
        d = direction(side + "UpperArm")
        k = 1 - s01(.75, 1.7, t)
        arm_down(p, side, s, 2 + 24 * k - 2 * lean_in, 8 - 4 * k + 14 * lean_in, 15 + 18 * k + 10 * lean_in * k)
        p.turn(side + "Hand", d, s * 60 * k)                # palms down on the thighs
        p.turn(side + "Hand", d.cross(-Y).normalized(), 12 * k)
        rest_hand(p, side, s, 1 - .35 * k)
    p.blink(t, .3, 1.5)
    return p


CLIPS = {  # name: (function, frames, loops)
    "idle": (idle, 240, True), "walk": (walk, WALK_FRAMES, True), "run": (run, RUN_FRAMES, True), "talk": (talk, 150, True),
    "wave": (wave_hand, 90, False), "sit_drive": (sit_drive, 240, True), "turn_wheel": (turn_wheel, TURN_FRAMES, True), "stand_up": (stand_up, 66, False)}


# ------------------------------------------------------------------ solving and storing
class Solver:
    def __init__(self, rig):
        self.rig = rig
        for b in rig.data.bones:
            R_REST[b.name] = b.matrix_local.copy()
        self.order = [n for n in R.NAMES]
        self.local = {}
        for n in self.order:
            par = R.BONES[n][2]
            self.local[n] = (R_REST[par].inverted() @ R_REST[n]) if par else R_REST[n].copy()

    def world(self, name, pose, mats):
        par = R.BONES[name][2]
        base = (mats[par] if par else Matrix()) @ self.local[name]
        r = R_REST[name].to_quaternion()
        q = r.inverted() @ pose.turns.get(name, Quaternion()) @ r
        m = base @ q.to_matrix().to_4x4()
        if name == "Hips":
            m = Matrix.Translation(pose.hips) @ m
        return m, q

    def limb(self, mats, rot, top, low, end, goal, pole):
        """Two-bone reach with exact lengths; returns how far the goal is out of reach."""
        a = mats[top].translation.copy()
        l1 = (R_REST[low].translation - R_REST[top].translation).length
        l2 = (R_REST[end].translation - R_REST[low].translation).length
        c = goal.translation
        v = c - a
        far = v.length
        miss = max(0, far - (l1 + l2) * .9995)
        d = min(far, (l1 + l2) * .9995)
        v.normalize()
        side_ = (pole - a) - v * (pole - a).dot(v)
        side_.normalize()
        ca = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
        knee = a + v * l1 * ca + side_ * l1 * math.sqrt(max(0, 1 - ca * ca))
        end_at = a + v * d
        for name, h, t, nxt in ((top, a, knee, low), (low, knee, end_at, end)):
            y = (t - h).normalized()
            rest = R_REST[name].to_3x3()
            along = (R_REST[nxt].translation - R_REST[name].translation).normalized()
            hinge = side_.cross(v)                             # the joint's axis, the same for both bones
            rest_side = self.rest_side[top]
            rest_hinge = rest_side.cross((R_REST[end].translation - R_REST[top].translation).normalized())
            f = lambda a1, b1: Matrix((a1, b1, a1.cross(b1))).transposed()
            hr = (rest_hinge - along * rest_hinge.dot(along)).normalized()
            hn = (hinge - y * hinge.dot(y)).normalized()
            m = f(y, hn) @ f(along, hr).inverted() @ rest
            mats[name] = Matrix.Translation(h) @ m.to_4x4()
        mats[end] = Matrix.Translation(end_at) @ goal.to_3x3().to_4x4()
        return miss

    def solve(self, pose):
        if not hasattr(self, "rest_side"):
            self.rest_side = {}
            for side, s in SIDES:
                self.rest_side[side + "UpperArm"] = Vector((0, 1, 0))       # elbows point backwards at rest
                self.rest_side[side + "UpperLeg"] = Vector((0, -1, 0))
        mats, miss = {}, 0
        for n in self.order:
            if n in mats:
                continue
            mats[n], _ = self.world(n, pose, mats)
            for side, s in SIDES:
                if pose.feet and n == side + "UpperLeg":
                    pole = pose.poles.get(side + "Knee", (mats[n].translation + pose.goals[side + "Foot"].translation) / 2 + Vector((s * .05, -1.0, 0)))
                    miss = max(miss, self.limb(mats, None, side + "UpperLeg", side + "LowerLeg", side + "Foot", pose.goals[side + "Foot"], pole))
                if pose.hands and n == side + "UpperArm":
                    miss = max(miss, self.limb(mats, None, side + "UpperArm", side + "LowerArm", side + "Hand", pose.goals[side + "Hand"], pose.poles[side + "Elbow"]))
        for side, s in SIDES:                                   # the forearm shares the turn of the hand
            low, hand, tw = side + "LowerArm", side + "Hand", side + "LowerArmTwist"
            q = (mats[low] @ self.local[hand]).to_quaternion().inverted() @ mats[hand].to_quaternion()
            a = 2 * math.atan2(q.y, q.w)
            a = (a + math.pi) % (2 * math.pi) - math.pi
            mats[tw] = mats[low] @ self.local[tw] @ Matrix.Rotation(a * .5, 4, "Y")
        basis = {}
        for n in self.order:
            par = R.BONES[n][2]
            m = (mats[par] if par else Matrix()) @ self.local[n]
            basis[n] = m.inverted() @ mats[n]
        return basis, mats, miss


def store(action, block, path, index, times, values):
    fc = action.fcurve_ensure_for_datablock(block, path, index=index)
    n = len(times)
    fc.keyframe_points.add(n)
    co = np.empty(n * 2, np.float32)
    co[0::2], co[1::2] = times, values
    fc.keyframe_points.foreach_set("co", co)
    fc.keyframe_points.foreach_set("interpolation", np.full(n, 1, np.int32))        # straight lines between frames
    fc.update()


def build(rig, parts, log):
    solver = Solver(rig)
    head = parts["head"]
    keys = head.data.shape_keys
    rig.animation_data_create()
    keys.animation_data_create()
    names = [k.name for k in keys.key_blocks[1:]]
    for clip in CLIPS:                                          # start clean when the clips are made again
        if clip in bpy.data.actions:
            bpy.data.actions.remove(bpy.data.actions[clip])
    for block in (rig, keys):
        for tr in list(block.animation_data.nla_tracks):
            block.animation_data.nla_tracks.remove(tr)
    for clip, (fn, frames, loops) in CLIPS.items():
        rot = {n: np.empty((frames + 1, 4)) for n in solver.order}
        loc = np.empty((frames + 1, 3))
        face = {k: np.zeros(frames + 1) for k in names}
        worst = 0
        for i in range(frames + 1):
            pose = fn((0 if loops and i == frames else i) / FPS)
            basis, _, miss = solver.solve(pose)
            worst = max(worst, miss)
            for n in solver.order:
                q = basis[n].to_quaternion()
                rot[n][i] = q
                if i and np.dot(rot[n][i], rot[n][i - 1]) < 0:
                    rot[n][i] *= -1
            loc[i] = basis["Hips"].translation
            for k, v in pose.face.items():
                face[k][i] = v
        act = bpy.data.actions.new(clip)
        act.use_fake_user = True
        rig.animation_data.action = keys.animation_data.action = act
        times = np.arange(frames + 1) + 1
        for n in solver.order:
            r = rot[n]
            if n != "Hips" and np.abs(r - np.array([1, 0, 0, 0])).max() < 1e-5:
                r = r[[0, -1]]
                tt = times[[0, -1]]
            else:
                tt = times
            for c in range(4):
                store(act, rig, f'pose.bones["{n}"].rotation_quaternion', c, tt, r[:, c])
        for c in range(3):
            store(act, rig, 'pose.bones["Hips"].location', c, times, loc[:, c])
        for k in names:
            v = face[k]
            still = np.abs(v).max() < 1e-4
            store(act, keys, f'key_blocks["{k}"].value', None or 0, times[[0, -1]] if still else times, v[[0, -1]] if still else v)
        act.use_frame_range, act.frame_start, act.frame_end = True, 1, frames + 1
        act.use_cyclic = loops
        rig.animation_data.action = keys.animation_data.action = None
        for block in (rig, keys):
            tr = block.animation_data.nla_tracks.new()
            tr.name = clip
            st = tr.strips.new(clip, 1, act)
            st.name = clip
            slot = next(s for s in act.slots if s.target_id_type == block.id_type)
            st.action_slot = slot
            tr.mute = True
        log(f"clip {clip}: {frames} frames, farthest miss of a hand or foot {worst * 1000:.1f} mm")
    show(rig, head, "idle")


def seat(rig):
    """Location and scale that put the character on the coupe's driver seat."""
    return COUPE_HIPS - DRIVER_SCALE * R.to_blender(R.BONES["Hips"][0]), DRIVER_SCALE


def show(rig, head, clip):
    act = bpy.data.actions[clip]
    for block in (rig, head.data.shape_keys):
        block.animation_data.action = act
        block.animation_data.action_slot = next(s for s in act.slots if s.target_id_type == block.id_type)
    bpy.context.scene.frame_start, bpy.context.scene.frame_end = 1, int(act.frame_end)
