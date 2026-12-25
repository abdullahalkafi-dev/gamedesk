"""The clips beyond standing around: moving, crouching, lying, swimming, weapons, falling and gestures.
Blender's directions: the character looks along -Y, its left is +X, up is +Z. All clips stay in place."""
import json
import math
import os
from mathutils import Matrix, Vector
import body as B
import rig as R
from clips import (ANKLE, FPS, HEEL, Pose, SIDES, X, Y, Z, _step, arm_down, breathe, curl, direction, foot_goal, idle, pitched, pulse,
                   rest_hand, s01, standing_feet, wave)

with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "games", "island", "characters", "speeds.json")) as f:
    SPEED = json.load(f)


def V(x, y, z):
    return Vector((x, y, z))


def hand_at(p, side, s, wrist, fingers, back, pole=None):
    """Put a wrist somewhere and turn the hand: fingers and back are directions."""
    fingers = Vector(fingers).normalized()
    back = Vector(back)
    back = (back - fingers * back.dot(fingers)).normalized()
    m = Matrix((fingers.cross(back), fingers, back)).transposed()
    p.goals[side + "Hand"] = Matrix.Translation(Vector(wrist)) @ m.to_4x4()
    p.poles[side + "Elbow"] = Vector(pole) if pole else V(s * .7, .35, Vector(wrist).z - .45)
    p.hands = True


def fist(p, side, s, k=1.0):
    curl(p, side, s, 60 * k, 75 * k, 55 * k, (25 * k, 25 * k, 30 * k))


def feet(p, left, right, pitch=(0, 0), yaw=8):
    """left and right: (x outwards, y back, z up) from the rest ankle."""
    for (side, s), (dx, dy, dz), tip in zip(SIDES, (left, right), pitch):
        foot_goal(p, side, s, ANKLE[side] + V(s * dx, dy, dz), tip, 0, yaw)


# ------------------------------------------------------------------ walking and running
def gait(t, speed, frames, stance, front, strike, off, lift, back, drop, bob, lean, arm, bend, width=.075):
    p, period = Pose(), frames / FPS
    c = t / period
    for side, s, ph in (("Left", 1, 0.0), ("Right", -1, .5)):
        u = (c + ph) % 1
        fwd, z, pitch, toe = _step(u, speed, period, stance, front, strike, off, lift, back)
        foot_goal(p, side, s, V(s * width, -fwd, z), pitch, toe, 3)
        swing = math.cos(2 * math.pi * (u - .02))
        arm_down(p, side, s, 4 - arm * swing, 8 + bend * .12, bend - bend * .18 * math.cos(2 * math.pi * (u - .05)))
        if bend > 60:
            fist(p, side, s, .6)
        else:
            rest_hand(p, side, s, 1.15)
    w = 2 * math.pi * c
    airy = stance < .5
    p.hips = V(.010 * math.sin(w - .4), 0, -drop - bob * math.cos(2 * (w - math.pi * stance)) * (1 if airy else -1))
    yaw = (8.0 if airy else 5.0) * -math.cos(w)
    p.turn("Hips", Z, yaw)
    p.turn("Hips", Y, 2.4 * math.sin(w))
    p.lean(lean * .6, "Hips")
    p.lean(lean * .4, "Spine", "Chest")
    p.turn("Spine", Z, -yaw * .7)
    p.turn("Chest", Z, -yaw * .8)
    p.turn("UpperChest", Z, -yaw * .5)
    p.turn("Head", Z, yaw * .8)
    p.lean(-lean * .7, "Neck", "Head")
    return p


def walk(t):
    return gait(t, SPEED["walk"], 28, .60, .40, 17, 42, .045, 0, .050, .016, 3, 24, 22)


def run(t):
    return gait(t, SPEED["run"], 20, .28, .27, 6, 50, .12, .26, .065, .034, 12, 38, 86, .06)


def sprint(t):
    return gait(t, SPEED["sprint"], 18, .21, .27, 2, 55, .17, .36, .085, .034, 22, 58, 92, .05)


def walk_back(t):
    p = gait(28 / FPS - t, SPEED["walk_back"], 28, .58, .30, 12, 34, .045, 0, .055, .012, -2, 14, 22)
    p.lean(5, "Spine")
    return p


def strafe(t, way):
    """Side steps with a little hop; way +1 moves to the character's left."""
    p, period, stance = Pose(), 16 / FPS, .22
    travel = SPEED["strafe"] * period * stance
    c = t / period
    for side, s, ph in (("Left", 1, 0.0), ("Right", -1, .5)):
        u = (c + ph) % 1
        if u < stance:
            along, up = travel * (.5 - u / stance), 0.0
        else:
            q = (u - stance) / (1 - stance)
            along, up = travel * (-.5 + s01(0, 1, q)), .09 * math.sin(math.pi * q)
        foot_goal(p, side, s, V(s * .165 + way * along * .8, 0 if s * way > 0 else .07, .085 + up), -12 * up / .09, 0, 4)
        p.poles[side + "Knee"] = V(s * .2, -1.0, .5)
        arm_down(p, side, s, 8 + 6 * wave(t, period, ph), 16, 55)
        rest_hand(p, side, s, 1.3)
    p.hips = V(0, 0, -.115 + .030 * math.sin(4 * math.pi * (c - stance / 2)))
    p.turn("Hips", Y, way * 4)
    p.turn("Spine", Y, -way * 3)
    p.lean(10, "Hips", "Spine", "Chest")
    p.lean(-9, "Neck", "Head")
    return p


def strafe_left(t):
    return strafe(t, 1)


def strafe_right(t):
    return strafe(t, -1)


# ------------------------------------------------------------------ jumping
def bent(p, deep, arms_back=0.0, arms_out=8.0):
    """Knees and hips bent by deep (0 to 1) with both feet on the ground."""
    p.hips = V(0, .06 * deep, -.34 * deep - .008)
    p.lean(34 * deep, "Hips", "Spine")
    p.lean(-24 * deep, "Neck", "Head")
    standing_feet(p, .03)
    for side, s in SIDES:
        arm_down(p, side, s, -arms_back, arms_out, 18 + 30 * deep)
        rest_hand(p, side, s)


def jump_start(t):
    p = Pose()
    down = s01(0, .16, t) * (1 - s01(.16, .30, t))
    up = s01(.18, .34, t)
    bent(p, .6 * down, 35 * down - 60 * up, 10 + 14 * up)
    feet(p, (.02, 0, .05 * up), (.02, .03 * up, .08 * up), (-35 * up, -40 * up))
    p.hips.z += .03 * up
    return p


def fall(t):
    p = Pose()
    f = wave(t, 1.0)
    p.lean(8, "Hips", "Spine")
    for side, s in SIDES:
        arm_down(p, side, s, 18 + 5 * f * s, 42 + 4 * f, 38)
        rest_hand(p, side, s, .5)
    feet(p, (.04, -.06, .16 + .02 * f), (.03, .14, .25 - .02 * f), (-18, -35))
    p.hips = V(0, 0, -.01)
    return p


def land(t):
    p = Pose()
    deep = s01(0, .10, t) * (1 - s01(.14, .55, t))
    bent(p, .75 * deep, -14 * deep, 8 + 22 * deep)
    return p


# ------------------------------------------------------------------ crouching, lying, sliding
def crouched(p, t):
    p.hips = V(0, .05, -.34)
    p.lean(26, "Hips")
    p.lean(16, "Spine", "Chest")
    p.lean(-34, "Neck", "Head")
    for side, s in SIDES:
        arm_down(p, side, s, 38, 9, 48 + 2 * wave(t, 4, .2 * s))
        rest_hand(p, side, s, 1.2)
        p.poles[side + "Knee"] = V(s * .45, -1.0, .6)


def crouch_idle(t):
    p = Pose()
    crouched(p, t)
    breathe(p, wave(t, 4))
    p.hips.x = .012 * wave(t, 8)
    p.turn("Head", Z, 8 * wave(t, 8, .2))
    feet(p, (.075, -.10, 0), (.075, .12, .03), (0, -18), 14)
    return p


def crouch_walk(t):
    p, frames = Pose(), 24
    period = frames / FPS
    crouched(p, 0)
    c = t / period
    for side, s, ph in (("Left", 1, 0.0), ("Right", -1, .5)):
        u = (c + ph) % 1
        fwd, z, pitch, toe = _step(u, SPEED["crouch_walk"], period, .52, .36, 8, 30, .07)
        foot_goal(p, side, s, V(s * .12, -fwd + .02, z), pitch, toe, 8)
        arm_down(p, side, s, 36 - 16 * math.cos(2 * math.pi * u), 10, 55)
    p.hips.z += .02 * math.cos(4 * math.pi * c)
    p.turn("Hips", Z, -6 * math.cos(2 * math.pi * c))
    p.turn("Chest", Z, 9 * math.cos(2 * math.pi * c))
    return p


def lying(p, t, look=0.0):
    """Face down on the elbows; the hips are the origin's height above the ground."""
    p.hips = V(0, .10, -.80)
    p.turn("Hips", X, 86)
    p.lean(-22, "Spine", "Chest", "UpperChest")
    p.lean(-46, "Neck", "Head")
    p.turn("Head", Z, look)


def lying_legs(p, k=0.0):
    for side, s in SIDES:
        bend = max(0.0, k * s)
        p.turn(side + "UpperLeg", Z, s * (6 + 30 * bend))
        p.turn(side + "UpperLeg", Y, -s * 24 * bend)
        p.turn(side + "LowerLeg", Y, s * 55 * bend)
        p.turn(side + "Foot", X, 62)


def prone_hand(p, side, s, y, z):
    hand_at(p, side, s, V(s * .17, y, z), (-s * .30, -1, -.06), (s * .1, 0, 1), V(s * .75, y + .45, -.10))
    rest_hand(p, side, s, .9)


def prone_idle(t):
    p = Pose()
    lying(p, t, 9 * wave(t, 8))
    breathe(p, wave(t, 4) * .6)
    lying_legs(p)
    for side, s in SIDES:
        prone_hand(p, side, s, -.66, .045)
    return p


def prone_crawl(t):
    p, period, stance = Pose(), 36 / FPS, .68
    travel = SPEED["prone_crawl"] * period * stance
    c = t / period
    lying(p, t)
    k = math.sin(2 * math.pi * c)
    p.turn("Hips", Z, 7 * k)
    p.turn("Spine", Z, -11 * k)
    p.turn("Hips", Y, 4 * math.cos(2 * math.pi * c))
    lying_legs(p, k)
    for side, s, ph in (("Left", 1, 0.0), ("Right", -1, .5)):
        u = (c + ph) % 1
        if u < stance:
            y, z = -.76 + travel * u / stance, .045
        else:
            q = (u - stance) / (1 - stance)
            y, z = -.76 + travel * (1 - s01(0, 1, q)), .045 + .09 * math.sin(math.pi * q)
        prone_hand(p, side, s, y, z)
    return p


def slide(t):
    p = Pose()
    shake = wave(t, .2) * .4
    p.hips = V(0, .10, -.68)
    p.turn("Hips", X, -42)
    p.turn("Hips", Y, 9)
    p.lean(30, "Spine", "Chest", "UpperChest")
    p.lean(24 + shake, "Neck", "Head")
    feet(p, (.03, -.66, .03), (.07, -.22, -.015), (32, 0), 6)
    p.poles["LeftKnee"] = V(.2, -.5, 1.4)
    p.poles["RightKnee"] = V(-.9, -.5, .8)
    hand_at(p, "Left", 1, V(.38, .30, .24), (.5, .6, -.2), (0, 0, 1), V(.8, .1, .6))
    rest_hand(p, "Left", 1, .3)
    hand_at(p, "Right", -1, V(-.30, -.28, .52), (.1, -1, .1), (-1, 0, .3), V(-.8, .2, .2))
    rest_hand(p, "Right", -1, 1.0)
    return p


# ------------------------------------------------------------------ water
def swim_idle(t):
    """Treading water; the surface is about 1.40 m above the feet's origin."""
    p, T = Pose(), 2.0
    w = 2 * math.pi * t / T
    p.hips = V(0, 0, -.02 + .025 * math.sin(2 * w))
    p.lean(9, "Hips", "Spine")
    p.lean(-12, "Neck", "Head")
    for side, s in SIDES:
        a = w + (0 if s > 0 else math.pi)
        hand_at(p, side, s, V(s * (.38 + .12 * math.sin(w)), -.24 - .07 * math.cos(w), 1.18 + .03 * math.cos(2 * w)),
                (s * .8, -.7, 0), (0, .35 * math.cos(w), 1), V(s * .7, .2, .85))
        rest_hand(p, side, s, .35)
        foot_goal(p, side, s, V(s * (.17 + .09 * math.sin(a)), .05 - .15 * math.cos(a), .30 + .10 * math.sin(a)), -30 + 15 * math.sin(a), 0, 20)
        p.poles[side + "Knee"] = V(s * .8, -1.0, .8)
    return p


def swim_forward(t):
    """Crawl stroke; the body lies flat just under the surface."""
    p, T = Pose(), 42 / FPS
    c = t / T
    roll = 28 * math.sin(2 * math.pi * c)
    p.hips = V(0, .25, .30)
    p.turn("Hips", X, 82)
    p.turn("Hips", Y, roll * .35)
    p.turn("Spine", Y, roll * .25)
    p.turn("Chest", Y, roll * .25)
    p.lean(-14, "Chest", "UpperChest")
    p.lean(-52, "Neck", "Head")
    p.turn("Head", Y, -roll * .5)
    for side, s, ph in (("Left", 1, 0.0), ("Right", -1, .5)):
        u = (c + ph) % 1
        a = 2 * math.pi * u
        under = u < .55
        y = -.72 + .98 * s01(0, .55, u) if under else .26 - .98 * s01(.55, 1.0, u)
        z = 1.24 - .40 * math.sin(math.pi * u / .55) if under else 1.24 + .34 * math.sin(math.pi * (u - .55) / .45)
        x = .20 - .05 * math.sin(math.pi * u / .55) if under else .22 + .18 * math.sin(math.pi * (u - .55) / .45)
        hand_at(p, side, s, V(s * x, y, z), (0, -1, -.35 * math.sin(a)), (0, -.2, 1) if under else (s * .3, 0, 1), V(s * .9, -.3, 1.45))
        rest_hand(p, side, s, .25)
        kick = math.sin(6 * math.pi * c + (0 if s > 0 else math.pi))
        p.turn(side + "UpperLeg", X, 15 * kick)
        p.turn(side + "LowerLeg", X, 14 + 12 * math.sin(6 * math.pi * c + (0 if s > 0 else math.pi) - 1.2))
        p.turn(side + "Foot", X, 50)
    return p


def dive(t):
    p = Pose()
    over = s01(0, .7, t)
    back = s01(1.3, 2.0, t)
    k = over * (1 - back)
    p.hips = V(0, .10 * k, .10 * math.sin(math.pi * min(1, t / .7)) - .45 * k)
    p.turn("Hips", X, 150 * k)
    p.lean(-20 * k, "Neck", "Head")
    for side, s in SIDES:
        arm_down(p, side, s, 172 * s01(0, .45, t) * (1 - back), 10, 12)
        rest_hand(p, side, s, .2)
        p.turn(side + "UpperLeg", X, 34 * math.sin(math.pi * min(1, t / 1.0)) + 12 * wave(t, .5, .5 if s < 0 else 0) * k)
        p.turn(side + "Foot", X, 50 * k)
    return p


# ------------------------------------------------------------------ sitting and climbing
def sit_ground(t):
    """Cross-legged."""
    p = Pose()
    b = wave(t, 4)
    p.hips = V(0, .05, -.83)
    p.lean(6, "Hips", "Spine")
    p.lean(4, "Chest")
    breathe(p, b)
    p.turn("Head", Z, 10 * wave(t, 8))
    for side, s in SIDES:
        foot_goal(p, side, s, V(-s * .07, -.30 - (.07 if s > 0 else 0), .09 if s > 0 else .08), -10, 0, -75)
        p.poles[side + "Knee"] = V(s * 1.6, -.6, .25)
        hand_at(p, side, s, V(s * .28, -.22, .27), (-s * .35, -1, -.5), (s * .2, -.3, 1), V(s * .75, .2, .35))
        rest_hand(p, side, s, 1.0)
    return p


def sit_chair(t):
    """Seat top 0.50 m high, 0.40 m behind the origin, where stand_up begins."""
    p = Pose()
    p.hips = V(0, .40, .50 + .10 - .960)
    p.lean(-6, "Hips")
    p.lean(5, "Spine", "Chest")
    breathe(p, wave(t, 4))
    p.turn("Head", Z, 9 * wave(t, 8))
    for side, s in SIDES:
        foot_goal(p, side, s, ANKLE[side] + V(s * .03, 0, 0), 0, 0, 8)
        hand_at(p, side, s, V(s * .13, .19, .665), (-s * .1, -1, -.12), (0, 0, 1), V(s * .55, .55, .7))
        rest_hand(p, side, s, .7)
    p.blink(t, 1.1)
    return p


def climb_up(t):
    """Onto a 1.20 m ledge right in front. The game lifts the body by 1.20 m between 0.30 and 1.00 s
    (smoothstep) and then moves it forward; the hands stay on the ledge's edge."""
    p = Pose()
    lift = s01(.30, 1.00, t)
    ledge = 1.20 * (1 - lift)
    reach = s01(0, .22, t)
    free = s01(1.05, 1.45, t)
    push = s01(.45, .9, t)
    p.hips = V(0, .10 * (1 - free), -.16 * s01(.12, .28, t) * (1 - s01(.30, .5, t)) - .22 * push * (1 - free))
    p.lean((10 + 34 * push) * (1 - free) * reach, "Hips", "Spine", "Chest")
    p.lean(-20 * push * (1 - free), "Neck", "Head")
    for side, s in SIDES:
        start = V(s * .26, -.02, .88)
        edge = V(s * .24, -.34, max(ledge + .05, .90))
        end = V(s * .27, -.03, .86)
        at = start.lerp(edge, reach).lerp(end, free)
        hand_at(p, side, s, at, (0, -1, .05 if t > .2 else 1), (0, .1, 1), V(s * .75, .4, at.z + .1))
        rest_hand(p, side, s, .6)
    knee = s01(.55, .85, t) * (1 - s01(1.0, 1.35, t))
    hang = s01(.30, .50, t) * (1 - s01(.9, 1.3, t))
    feet(p, (.03, -.20 * knee, .50 * knee), (.02, .14 * hang, .10 * hang), (-10 * knee, -35 * hang))
    return p


# ------------------------------------------------------------------ weapons; only the upper body is used
def stance_under(p, t):
    breathe(p, wave(t, 4) * .5)
    feet(p, (.05, -.08, 0), (.05, .09, 0), yaw=12)
    p.hips = V(0, 0, -.025)


def grip_right(p, at, barrel, k=1.0):
    """The right hand around a pistol grip at `at`; the barrel runs along `barrel`."""
    barrel = Vector(barrel).normalized()
    side = barrel.cross(Z).normalized()
    hand_at(p, "Right", -1, Vector(at) - barrel * .070 + side * .022 - Z * .012, barrel, -X, V(-.55, .30, Vector(at).z - .35))
    curl(p, "Right", -1, (22, 62, 66, 70), (30, 80, 80, 80), (20, 45, 45, 45), (18, 16, 20))


def support_left(p, at, barrel):
    """The left hand under the fore end."""
    barrel = Vector(barrel).normalized()
    fingers = (barrel * .55 - X * .83)
    hand_at(p, "Left", 1, Vector(at) - fingers.normalized() * .068 - Z * .020, fingers, (.35, -.1, -1), V(.40, .05, Vector(at).z - .50))
    curl(p, "Left", 1, 42, 48, 30, (8, 10, 12))


def rifle(p, grip, barrel):
    barrel = Vector(barrel).normalized()
    grip_right(p, grip, barrel)
    support_left(p, Vector(grip) + barrel * .27 + Z * .025, barrel)


def rifle_aim(t):
    p = Pose()
    stance_under(p, t)
    p.turn("Chest", Z, -12)
    p.turn("UpperChest", Z, -13)
    p.turn("Neck", Z, 12)
    p.turn("Head", Z, 13)
    p.lean(7, "Spine", "Chest")
    p.lean(9, "Neck", "Head")
    p.turn("Head", Y, -9)
    p.turn("RightShoulder", Y, -10)
    rifle(p, V(-.085, -.25, 1.455 + .002 * wave(t, 4)), V(.02, -1, 0))
    return p


def rifle_idle(t):
    p = Pose()
    stance_under(p, t)
    p.turn("Chest", Z, -8)
    p.turn("Head", Z, 8 + 6 * wave(t, 8))
    rifle(p, V(-.15, -.19, 1.13 + .004 * wave(t, 4)), V(.62, -.68, -.38))
    return p


def rifle_run(t):
    p = Pose()
    stance_under(p, 0)
    b = wave(t, 20 / FPS / 2)
    p.lean(10, "Spine", "Chest")
    p.turn("Chest", Z, -10 + 5 * wave(t, 20 / FPS))
    p.lean(-7, "Neck", "Head")
    rifle(p, V(-.17, -.20 - .015 * b, 1.19 + .018 * b), V(.72, -.55, .42))
    return p


def pistol_aim(t):
    p = Pose()
    stance_under(p, t)
    p.lean(5, "Spine", "Chest")
    p.lean(3, "Neck", "Head")
    at = V(-.035, -.55, 1.50 + .002 * wave(t, 4))
    grip_right(p, at, (0, -1, 0))
    hand_at(p, "Left", 1, at + V(.052, .045, -.030), (-.62, -.78, .05), (1, 0, -.25), V(.55, -.05, 1.1))
    curl(p, "Left", 1, 45, 55, 30, (10, 12, 14))
    return p


def reload(t):
    p = Pose()
    stance_under(p, t)
    tip = s01(0, .3, t) * (1 - s01(1.7, 2.1, t))
    grip = V(-.085, -.25, 1.455).lerp(V(-.12, -.24, 1.30), tip)
    barrel = V(.02, -1, 0).lerp(V(.30, -.90, .30), tip).normalized()
    p.turn("Chest", Z, -12)
    p.turn("Head", Z, 16)
    p.lean(16 * tip, "Neck", "Head")
    rifle(p, grip, barrel)
    well = p.goals["Left" + "Hand"].translation.copy()
    pouch = V(.17, -.06, 1.00)
    mag = grip + barrel * .12 - Z * .10
    away = s01(.35, .65, t) * (1 - s01(.85, 1.15, t))
    near = s01(.20, .35, t) * (1 - s01(1.35, 1.65, t))
    at = well.lerp(mag, near).lerp(pouch, away)
    slap = pulse(t, 1.40, .10, .02, .12)
    at = at.lerp(mag + Z * .04, slap)
    hand_at(p, "Left", 1, at, (-.45, -.8, .35), (.8, -.3, -.3), V(.50, .10, .80))
    return p


def throw(t):
    p = Pose()
    stance_under(p, t)
    wind = s01(0, .40, t) * (1 - s01(.48, .62, t))
    go = s01(.46, .66, t)
    done = s01(.80, 1.25, t)
    p.turn("Chest", Z, (28 * wind - 24 * go) * (1 - done))
    p.turn("Spine", Z, (14 * wind - 12 * go) * (1 - done))
    p.lean((-12 * wind + 18 * go) * (1 - done), "Spine", "Chest")
    feet(p, (.05, -.08 - .10 * go * (1 - done), 0), (.05, .09, .03 * go * (1 - done)), (0, -14 * go * (1 - done)), 14)
    rest = V(-.27, -.04, .92)
    back = V(-.30, .34, 1.62)
    front = V(-.13, -.52, 1.36)
    at = rest.lerp(back, wind).lerp(front, go).lerp(rest, done)
    over = V(-.45, -.10, 1.86)
    at = at.lerp(over, math.sin(math.pi * s01(.46, .66, t)) * .6)
    hand_at(p, "Right", -1, at, (0, -.4 - go, 1 - go), (-.6, .7 - go, .3), V(-.85, .15, 1.15))
    fist(p, "Right", -1, 1 - go)
    aim = V(.20, -.45, 1.35)
    low = V(.27, -.04, .92)
    hand_at(p, "Left", 1, low.lerp(aim, wind * (1 - go) + .3 * go * (1 - done)), (0, -1, -.1), (1, 0, .2), V(.6, .2, .9))
    rest_hand(p, "Left", 1, .6)
    return p


def hit(t):
    p = Pose()
    k = s01(0, .07, t) * (1 - s01(.10, .50, t))
    p.hips = V(-.02 * k, .06 * k, -.04 * k)
    p.lean(-20 * k, "Spine", "Chest", "UpperChest")
    p.lean(-16 * k, "Neck", "Head")
    p.turn("Chest", Z, 14 * k)
    standing_feet(p, .03)
    for side, s in SIDES:
        arm_down(p, side, s, 2 + 30 * k, 9 + 22 * k, 16 + 48 * k)
        rest_hand(p, side, s, 1 + k)
    return p


# ------------------------------------------------------------------ falling down
def death(t, way):
    """way -1 falls backwards, +1 forwards."""
    p = Pose()
    buckle = s01(0, .35, t)
    go = s01(.20, .95, t) ** 1.6
    still = s01(.95, 1.15, t)
    bounce = math.sin(math.pi * s01(.95, 1.2, t)) * .025
    p.hips = V(0, -way * .48 * go, -.16 * buckle * (1 - go) - .835 * go + bounce)
    p.turn("Hips", X, way * 88 * go)
    p.turn("Hips", Z, way * 7 * go)
    p.lean(-way * 14 * math.sin(math.pi * go) + 10 * buckle * (1 - go), "Spine", "Chest")
    p.turn("Head", Z, 38 * still)
    p.lean(-way * 10 * math.sin(math.pi * go) - (26 if way > 0 else 4) * still, "Neck", "Head")
    for side, s in SIDES:
        arm_down(p, side, s, (30 if way < 0 else 120 * s01(.3, .9, t)) * go * (1.0 if s > 0 else .7), 10 + 38 * go * (1 if way < 0 or s > 0 else .3),
                 22 + 30 * buckle * (1 - go) + (50 * go if way > 0 else 8 * go))
        rest_hand(p, side, s, .8)
        p.turn(side + "UpperLeg", Z, s * 9 * go)
        p.turn(side + "UpperLeg", X, (-26 if way < 0 else 10) * buckle * (1 - go) - (16 if s > 0 and way < 0 else 0) * go)
        p.turn(side + "LowerLeg", X, 55 * buckle * (1 - go) + (30 if s > 0 else 6) * go * (1 if way < 0 else .3))
        p.turn(side + "Foot", X, (25 if way < 0 else 60) * go)
    return p


def death_back(t):
    return death(t, -1)


def death_front(t):
    return death(t, 1)


def death_side(t, way):
    """Knees give and the body rolls onto its side; way +1 to the character's left."""
    p = Pose()
    buckle = s01(0, .35, t)
    go = s01(.18, .92, t) ** 1.5
    still = s01(.95, 1.15, t)
    bounce = math.sin(math.pi * s01(.92, 1.18, t)) * .022
    p.hips = V(way * .42 * go, 0, -.18 * buckle * (1 - go) - .795 * go + bounce)
    p.turn("Hips", Y, way * 84 * go)
    p.turn("Hips", Z, -way * 6 * go)
    p.turn("Spine", Y, -way * 6 * math.sin(math.pi * go))
    p.turn("Head", Y, way * 16 * still)
    p.lean(14 * buckle, "Spine", "Chest", "Neck")
    for side, s in SIDES:
        under = s == way
        arm_down(p, side, s, (78 if under else 34) * go, 10 + (22 if under else -6) * go, 24 + (30 if under else 55) * go)
        rest_hand(p, side, s, .8)
        p.turn(side + "UpperLeg", X, -(30 if under else 58) * go - 22 * buckle * (1 - go))
        p.turn(side + "LowerLeg", X, (46 if under else 80) * go + 50 * buckle * (1 - go))
        p.turn(side + "Foot", X, 30 * go)
    return p


def death_left(t):
    return death_side(t, 1)


def death_right(t):
    return death_side(t, -1)


# ------------------------------------------------------------------ gestures
def around(t, end, rise=.35):
    return s01(0, rise, t) * (1 - s01(end - rise - .05, end, t))


def cheer(t):
    p = idle(t)
    k = around(t, 2.6, .3)
    pump = math.sin(2 * math.pi * 2.0 * t)
    for side, s in SIDES:
        low = V(s * .27, -.03, .88)
        high = V(s * (.34 + .02 * pump), -.08, 1.86 + .05 * pump)
        hand_at(p, side, s, low.lerp(high, k), V(0, 0, -1).lerp(V(s * .15, 0, 1), k), V(s, 0, 0).lerp(V(0, 1, 0), k), V(s * .8, .1, 1.3))
        fist(p, side, s, k)
    p.hips.z += -.035 * k * (.5 + .5 * pump)
    p.lean(-9 * k, "Spine", "Chest", "Neck", "Head")
    p.face = {}
    return p


def clap(t):
    p = idle(t)
    k = around(t, 2.4, .3)
    beat = abs(math.sin(math.pi * 2.6 * t)) ** .7
    for side, s in SIDES:
        low = V(s * .27, -.03, .88)
        high = V(s * (.035 + .11 * beat), -.30, 1.25)
        hand_at(p, side, s, low.lerp(high, k), V(0, 0, -1).lerp(V(-s * .35, -.6, .72), k), V(s, -.1, 0), V(s * .7, .1, .95))
        curl(p, side, s, 6, 8, 5, (4, 4, 4))
    p.lean(3 * beat * k, "Neck", "Head")
    return p


def laugh(t):
    p = idle(t)
    k = around(t, 2.8, .35)
    shake = math.sin(2 * math.pi * 4.2 * t) * k
    p.lean(-10 * k + 3.5 * shake, "Spine", "Chest", "UpperChest")
    p.lean(-16 * k + 3 * shake, "Neck", "Head")
    p.turn("Head", Y, 6 * k)
    for side, s in SIDES:
        p.turn(side + "Shoulder", Y, -s * (4 * shake + 3 * k))
    hand_at(p, "Right", -1, V(-.27, -.03, .88).lerp(V(-.07, -.19 - .006 * shake, 1.09), k), V(0, 0, -1).lerp(V(1, -.2, .1), k), V(-1, 0, 0).lerp(V(0, -1, .2), k),
            V(-.6, .1, .9))
    rest_hand(p, "Right", -1, .7)
    hand_at(p, "Left", 1, V(.27, -.03, .88).lerp(V(.29, -.14, 1.0), k), (.05, -.3 * k, -1), (1, 0, 0), V(.7, .3, 1.0))
    rest_hand(p, "Left", 1, .8)
    return p


def bow(t):
    p = Pose()
    k = s01(0, .7, t) * (1 - s01(1.5, 2.3, t))
    p.lean(30 * k, "Hips", "Spine")
    p.lean(10 * k, "Chest", "Neck")
    p.hips = V(0, .08 * k, -.006)
    standing_feet(p, -.02)
    for side, s in SIDES:
        arm_down(p, side, s, 2 + 26 * k, 7, 12)
        rest_hand(p, side, s, .5)
    return p


def salam(t):
    p = idle(t)
    k = around(t, 2.2, .45)
    nod = s01(.45, .8, t) * (1 - s01(1.2, 1.6, t))
    p.lean(11 * nod, "Neck", "Head")
    p.lean(5 * nod, "Spine", "Chest")
    face = V(-.115, -.155, 1.66)
    hand_at(p, "Right", -1, V(-.27, -.03, .88).lerp(face, k), V(0, 0, -1).lerp(V(.78, -.15, .62), k), V(-1, 0, 0).lerp(V(-.15, -1, .2), k), V(-.65, -.1, 1.15))
    curl(p, "Right", -1, 5, 8, 6, (10, 10, 8))
    return p


def point(t):
    p = idle(t)
    k = around(t, 2.2, .35)
    p.turn("Chest", Z, 8 * k)
    p.turn("Head", Z, -8 * k)
    hand_at(p, "Right", -1, V(-.27, -.03, .88).lerp(V(-.17, -.56, 1.40), k), V(0, 0, -1).lerp(V(.05, -1, .02), k), V(-1, 0, .2), V(-.7, .1, .9))
    curl(p, "Right", -1, (2, 72 * k, 76 * k, 80 * k), (4, 85 * k, 85 * k, 85 * k), (2, 50 * k, 50 * k, 50 * k), (20 * k, 22 * k, 25 * k))
    return p


def dance_1(t):
    """Bon odori: slow steps forwards and back, both hands drawing circles on one side and then the other, two claps."""
    p = Pose()
    beat = t / 1.0
    part = int(beat) % 4
    u = beat - int(beat)
    for side, s in SIDES:
        clapping = part in (1, 3)
        if clapping:
            tap = abs(math.sin(2 * math.pi * u)) ** .8
            open_ = V(s * (.04 + .12 * tap), -.34, 1.36)
        way = 1 if part == 0 else -1
        a = math.pi * u
        swung = V(way * .20 + s * .13 + way * .14 * math.sin(a), -.32 - .05 * math.sin(a), 1.42 + .30 * math.sin(a) + .04 * s * way)
        if clapping:
            blend = s01(0, .25, u) * (1 - s01(.75, 1.0, u))
            at = V(s * .24, -.30, 1.36).lerp(open_, blend)
            hand_at(p, side, s, at, (-s * .3, -.5, .8), (s, -.1, 0), V(s * .7, .1, 1.0))
        else:
            blend = s01(0, .3, u) * (1 - s01(.7, 1.0, u))
            at = V(s * .24, -.30, 1.36).lerp(swung, blend)
            hand_at(p, side, s, at, (way * .25, -.35, 1), (s * .2, 1, .2) if at.z > 1.5 else (s, .2, .2), V(s * .75, .1, 1.05))
        curl(p, side, s, 4, 8, 6, (8, 8, 8))
    sway = math.sin(math.pi * t / 2)
    step_ = math.sin(math.pi * t)
    p.hips = V(.045 * sway, -.02 * step_, -.035 - .018 * abs(math.cos(math.pi * t)))
    p.turn("Hips", Z, 7 * sway)
    p.turn("Chest", Z, 9 * sway)
    p.turn("Head", Z, 6 * sway)
    p.turn("Head", Y, 7 * sway)
    feet(p, (.0, -.20 * max(0, step_), .07 * max(0, step_) * abs(math.cos(math.pi * t / 2))), (.0, .18 * max(0, -step_), .07 * max(0, -step_)),
         (-8 * max(0, step_), -16 * max(0, -step_)), 10)
    return p


def dance_2(t):
    """Bangla folk: bouncing side steps, swaying hips, wrists turning beside the face."""
    p = Pose()
    w = 2 * math.pi * t / 2.0
    sway = math.sin(w)
    bounce = abs(math.sin(2 * w))
    p.hips = V(.085 * sway, 0, -.075 + .040 * bounce)
    p.turn("Hips", Y, -9 * sway)
    p.turn("Spine", Y, 6 * sway)
    p.turn("Chest", Y, 8 * sway)
    p.turn("Chest", Z, 9 * math.cos(w))
    p.turn("Head", Y, 10 * math.sin(w - .5))
    p.turn("Head", Z, -7 * math.cos(w))
    feet(p, (.09, -.04 * max(0, -sway), .11 * max(0, -sway) * bounce), (.09, -.04 * max(0, sway), .11 * max(0, sway) * bounce),
         (-18 * max(0, -sway), -18 * max(0, sway)), 18)
    for side, s in SIDES:
        high = s01(-.4, .4, sway * s)
        turn = math.sin(4 * w + (0 if s > 0 else 1.6))
        up = V(s * (.40 + .03 * turn), -.20, 1.72 + .05 * bounce)
        low = V(s * .26, -.33, 1.14 + .03 * bounce)
        at = low.lerp(up, high)
        hand_at(p, side, s, at, V(-s * .2, -.3, 1), V(s * turn, -1 + abs(turn), .2), V(s * .8, .15, at.z - .35))
        curl(p, side, s, (-4, 8, 18, 28), (4, 14, 26, 36), 8, (14, 10, 6))
    return p


CLIPS = {  # name: (function, frames, loops)
    "walk": (walk, 28, True), "run": (run, 20, True), "sprint": (sprint, 18, True), "walk_back": (walk_back, 28, True),
    "strafe_left": (strafe_left, 16, True), "strafe_right": (strafe_right, 16, True),
    "jump_start": (jump_start, 11, False), "fall": (fall, 30, True), "land": (land, 17, False),
    "crouch_idle": (crouch_idle, 240, True), "crouch_walk": (crouch_walk, 24, True),
    "prone_idle": (prone_idle, 240, True), "prone_crawl": (prone_crawl, 36, True), "slide": (slide, 12, True),
    "swim_idle": (swim_idle, 60, True), "swim_forward": (swim_forward, 42, True), "dive": (dive, 62, False),
    "sit_ground": (sit_ground, 240, True), "sit_chair": (sit_chair, 240, True), "climb_up": (climb_up, 45, False),
    "rifle_idle": (rifle_idle, 240, True), "rifle_aim": (rifle_aim, 120, True), "rifle_run": (rifle_run, 20, True), "pistol_aim": (pistol_aim, 120, True),
    "reload": (reload, 66, False), "throw": (throw, 39, False), "hit": (hit, 16, False),
    "death_back": (death_back, 40, False), "death_front": (death_front, 40, False),
    "death_left": (death_left, 40, False), "death_right": (death_right, 40, False),
    "cheer": (cheer, 78, False), "dance_1": (dance_1, 240, False), "dance_2": (dance_2, 180, False), "clap": (clap, 72, False),
    "laugh": (laugh, 84, False), "bow": (bow, 70, False), "salam": (salam, 66, False), "point": (point, 66, False),
}
