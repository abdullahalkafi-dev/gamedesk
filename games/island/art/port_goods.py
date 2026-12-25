"""What a working river port in Bangladesh has lying about: vehicles, goods, screens between the spawns,
the tea corner, the ground's wear and the cover that fills the open parts. port_dressing.py calls these."""
import json
import math
import pathlib
import random

SIGNS = json.loads((pathlib.Path(__file__).parent / "port_signs.json").read_text(encoding="utf-8"))
# The yard's own walls (built by port_yard.py): the line they stand on, where along it, how high.
YARD_WALLS = [("x", -22.0, -23.0, 35.0, 3.0), ("x", 24.0, -23.0, 35.0, 2.2), ("z", 25.0, -29.0, 29.0, 3.0)]
# Places the filler leaves empty: the yard itself, the doors of the shed and the three lanes (x0, x1, z0, z1).
CLEAR = [(-24, 26, -34, 34), (34, 43, 52, 62), (53, 62, 52, 62), (34, 43, 89, 99), (53, 62, 89, 99), (24, 34, 64, 74), (24, 34, 78, 88),
         (67, 77, 64, 74), (67, 77, 78, 88), (-44, 76, -36.5, -32.5), (-44, 76, 52, 56), (-44, -23, 20, 24), (25, 76, 20, 24),
         (-12, -3, 143, 156), (2, 22, 146, 153), (-48, -40, -22, 2)]


class At:
    """A spot with a heading: `a` runs along it, `o` out of its front, `h` up."""

    def __init__(self, kit, x, z, turn=0.0):
        self.kit, self.x, self.z, self.turn = kit, x, z, turn
        self.c, self.s = math.cos(turn), math.sin(turn)

    def pos(self, a, h, o=0.0):
        return (self.x + self.c * a + self.s * o, h, self.z - self.s * a + self.c * o)

    def box(self, mat, a, h, o, size, tilt=0.0):
        self.kit.box(mat, self.pos(a, h, o), size, self.turn + tilt)

    def beam(self, mat, p, q, width):
        self.kit.beam(mat, self.pos(*p), self.pos(*q), width)

    def collide(self, a, h, o, size, surface=None):
        self.kit.collide(self.pos(a, h, o), size, surface, self.turn)

    def sign(self, name, a, h, o, width, back=False, height=None):
        sign(self.kit, name, self.pos(a, h, o), self.turn + (math.pi if back else 0.0), width, height)


def sign(kit, name, centre, turn, width, height=None):
    """One picture of the sign atlas, facing the way `turn` points."""
    x, y, w, h = SIGNS["cells"][name]
    size = SIGNS["size"]
    height = height or width * h / w
    right = (math.cos(turn), -math.sin(turn))
    corner = lambda a, b: (centre[0] + right[0] * a * width / 2, centre[1] + b * height / 2, centre[2] + right[1] * a * width / 2)
    u0, u1, v0, v1 = x / size[0], (x + w) / size[0], y / size[1], (y + h) / size[1]
    kit.quad("signs", [corner(-1, -1), corner(1, -1), corner(1, 1), corner(-1, 1)], uv=[(u0, v1), (u1, v1), (u1, v0), (u0, v0)])


def wheel(at, a, o, radius, width=.3):
    ring = lambda r, side: [at.pos(a + r * math.cos(i * math.tau / 12), radius + r * math.sin(i * math.tau / 12), o + side * width / 2) for i in range(12)]
    for side in (-1, 1):
        outer, hub = ring(radius, side), ring(radius * .45, side * 1.08)
        for i in range(12):
            j = (i + 1) % 12
            face = [outer[i], outer[j], hub[j], hub[i]]
            at.kit.quad("rubber", face if side == 1 else face[::-1])
            cap = [hub[i], hub[j], at.pos(a, radius, o + side * width * .54), hub[i]]
            at.kit.quad("steel", cap if side == 1 else cap[::-1])
    front, back = ring(radius, 1), ring(radius, -1)
    for i in range(12):
        j = (i + 1) % 12
        at.kit.quad("rubber", [back[i], back[j], front[j], front[i]])


def sack(at, a, h, o, mat="sack", tilt=0.0):
    at.box(mat, a, h, o, (.74, .2, .46), tilt)
    at.box(mat, a, h, o, (.66, .29, .36), tilt)
    at.box("rope", a + .34, h, o, (.04, .24, .2), tilt)


def forklift(at, rng):
    for a, o, r in ((-.75, .55, .3), (-.75, -.55, .3), (.62, .6, .42), (.62, -.6, .42)):
        wheel(at, a, o, r, .26)
    at.box("yellow", -.1, .72, 0, (1.9, .62, 1.12))
    at.box("yellow", -1.1, .9, 0, (.42, 1.0, 1.16))
    at.box("black", -1.32, .9, 0, (.04, .5, .8))
    at.box("black", -.35, 1.16, 0, (.55, .24, .55))
    at.box("black", -.62, 1.45, 0, (.1, .5, .55))
    at.beam("steel", (.25, 1.0, 0), (.05, 1.55, 0), .06)
    for o in (-.52, .52):
        at.beam("black", (.45, 1.0, o), (.35, 2.25, o), .07)
        at.beam("black", (-.8, 1.0, o), (-.8, 2.25, o), .07)
        at.beam("black", (-.8, 2.25, o), (.35, 2.25, o), .07)
        at.box("steel", 1.02, 1.35, o * .65, (.13, 2.5, .1))
        at.box("steel", 1.65, .2, o * .5, (1.15, .07, .14))
    for h in (.4, 1.45, 2.5):
        at.box("steel", 1.02, h, 0, (.08, .12, .8))
    at.box("black", -.22, 2.29, 0, (1.3, .06, 1.1))
    at.box("orange", -.55, 2.39, 0, (.16, .14, .16))
    for i in range(3):
        at.box("wood", 1.65, .28 + i * .06, 0, (1.05, .045, .9))
    for level in range(2):
        for o in (-.24, .24):
            sack(at, 1.6, .58 + level * .28, o, "cement", rng.uniform(-.06, .06))
    at.collide(.25, 1.15, 0, (3.2, 2.3, 1.35), "metal")


def lorry(at, rng, body="teal"):
    """A painted goods lorry, its nose towards +a."""
    for a in (2.35, -1.3, -2.55):
        for o in (-1.0, 1.0):
            wheel(at, a, o, .52, .38)
    for o in (-.55, .55):
        at.box("black", -.1, .72, o, (6.6, .2, .16))
    at.box(body, 2.45, 1.85, 0, (1.75, 1.75, 2.3))
    at.box("yellow", 2.45, 2.82, 0, (1.9, .2, 2.4))
    at.box("red", 3.36, 1.25, 0, (.07, .5, 2.3))
    at.box("black", 3.4, .82, 0, (.16, .24, 2.42))
    at.box("glass", 3.34, 2.2, 0, (.04, .72, 2.0))
    at.box("steel", 3.37, 2.2, 0, (.04, .74, .08))
    front = At(at.kit, *[at.pos(3.42, 0, 0)[i] for i in (0, 2)], at.turn + math.pi / 2)
    front.sign("lorry", 0, 2.82, .012, 1.3)
    for o in (-.85, .85):
        at.box("glow", 3.42, 1.22, o, (.06, .18, .28))
    for o in (-1.16, 1.16):
        at.box("glass", 2.6, 2.2, o, (1.0, .68, .03))
    at.box("wood", -1.0, 1.02, 0, (4.9, .16, 2.4))
    for o in (-1.17, 1.17):
        at.box(body, -1.0, 1.55, o, (4.9, .92, .09))
        for h, mat in ((1.18, "red"), (1.9, "yellow")):
            at.box(mat, -1.0, h, o * 1.045, (4.9, .14, .02))
        for i in range(7):
            at.box("yellow" if i % 2 else "red", -3.1 + i * .7, 1.55, o * 1.042, (.09, .9, .02))
    for side in (1, -1):
        at.sign("lorry" if side > 0 else "horn", -1.0, 1.55, 1.235 * side, 2.3, side < 0)
    at.box(body, -3.42, 1.55, 0, (.09, .92, 2.4))
    tail = At(at.kit, *[at.pos(-3.48, 0, 0)[i] for i in (0, 2)], at.turn - math.pi / 2)
    tail.sign("horn", 0, 1.55, .012, 1.9)
    for i in range(5):
        for o in (-.62, 0, .62):
            for level in range(2):
                sack(at, -3.0 + i * .84, 1.25 + level * .28 + rng.uniform(0, .04), o, "sack", rng.uniform(-.1, .1))
    tarp(at, -1.6, 0, 2.4, 2.1, 1.75, 2.2, "tarp_blue")
    at.collide(2.45, 1.65, 0, (1.95, 2.7, 2.4), "metal")
    at.collide(-1.0, 1.25, 0, (5.0, 1.9, 2.45), "metal")


def van_gari(at, rng, load="sack"):
    """The pedal van: a flat wooden bed on two wheels behind the rider."""
    wheel(at, .95, 0, .33, .08)
    for o in (-.55, .55):
        wheel(at, -.75, o, .33, .08)
    at.box("wood", -.55, .72, 0, (1.55, .09, 1.15))
    for o in (-.56, .56):
        at.box("teal", -.55, .82, o, (1.55, .14, .05))
    at.beam("red", (.2, .7, 0), (.95, .66, 0), .07)
    at.beam("red", (.95, .33, 0), (.78, 1.05, 0), .06)
    at.beam("steel", (.78, 1.07, -.3), (.78, 1.07, .3), .05)
    at.beam("red", (.45, .7, 0), (.38, .98, 0), .06)
    at.box("black", .38, 1.02, 0, (.3, .07, .2))
    for o in (-.2, .25):
        sack(at, -.55, .92, o, load, rng.uniform(-.2, .2))
    sack(at, -.6, 1.18, .02, load, rng.uniform(-.3, .3))
    at.collide(0, .6, 0, (2.3, 1.2, 1.2), "wood")


def tea_crates(at, rng):
    for a, levels in ((-.68, 3), (0, 2), (.68, 1)):
        for level in range(levels):
            turn = rng.uniform(-.08, .08)
            h = .42 + level * .62
            at.box("wood", a, h, 0, (.62, .6, .62), turn)
            for da in (-.31, .31):
                for o in (-.31, .31):
                    at.box("steel", a + da, h, o, (.035, .61, .035), turn)
            for side in (1, -1):
                at.sign("crate", a, h, .318 * side, .5, side < 0)
    at.collide(-.34, 1.0, 0, (1.35, 1.85, .68), "wood")
    at.collide(.68, .42, 0, (.66, .62, .68), "wood")


def tarp(at, a, o, width, depth, low, high, mat):
    """A sheet thrown over a pile: a ridge along the middle, sagging between its folds."""
    xs, zs = 6, 4

    def point(i, j):
        u, v = i / xs * 2 - 1, j / zs * 2 - 1
        h = low + (high - low) * (1 - abs(v) ** 2) * (1 - .25 * abs(u) ** 3) + (.05 if (i + j) % 2 else -.04)
        return at.pos(a + u * width / 2, h, o + v * depth / 2)

    for i in range(xs):
        for j in range(zs):
            at.kit.quad(mat, [point(i, j), point(i, j + 1), point(i + 1, j + 1), point(i + 1, j)])


def covered(at, rng):
    mat = rng.choice(("tarp_blue", "tarp_green", "tarp_orange"))
    at.box("sack", 0, .55, 0, (2.3, .9, 1.15))
    tarp(at, 0, 0, 2.7, 1.65, .28, 1.45, mat)
    for a in (-.9, .9):
        at.beam("rope", (a, .3, -.84), (a, 1.42, 0), .04)
        at.beam("rope", (a, 1.42, 0), (a, .3, .84), .04)
    at.collide(0, .7, 0, (2.6, 1.3, 1.45), "cloth")


def sack_wall(at, rng, length=6.1, high=7, mat="sack"):
    for level in range(high):
        count = int(length / .76)
        for i in range(count):
            a = -length / 2 + (i + .5) * length / count + (.18 if level % 2 else -.18) * (0 < i < count - 1)
            for o in (-.23, .23):
                sack(at, a, .26 + level * .31, o, mat if (level + i // 3) % 5 else "cement", rng.uniform(-.06, .06))
    at.collide(0, high * .155 + .1, 0, (length, high * .31, .92), "cloth")


def tin_wall(at, rng, length=6.1):
    count = 7
    width = length / count
    for i in range(count):
        a = -length / 2 + (i + .5) * width
        mat = rng.choice(("roof", "roof", "rust", "teal"))
        h = 2.35 + rng.uniform(-.08, .08)
        at.box(mat, a, h / 2 + .1, 0, (width - .02, h, .05))
        for k in range(4):
            at.box(mat, a - width / 2 + (k + .5) * width / 4, h / 2 + .1, 0, (.07, h - .02, .11))
    for i in range(4):
        at.box("wood", -length / 2 + i * length / 3, 1.3, 0, (.14, 2.45, .2))
    for side in (1, -1):
        at.box("wood", 0, 1.9, .09 * side, (length, .1, .05))
        at.sign(rng.choice(("entry", "danger", "smoke", "jetty")), rng.uniform(-1.4, 1.4), 1.45, .125 * side, 1.9, side < 0)
    at.collide(0, 1.3, 0, (length, 2.4, .4), "metal")


def brick_wall(at, rng, length=6.1):
    at.box("brick", 0, 1.22, 0, (length, 2.25, .38))
    at.box("concrete", 0, 2.4, 0, (length + .1, .14, .5))
    for i in range(3):
        at.box("brick", -length / 2 + .25 + i * (length - .5) / 2, 1.27, 0, (.5, 2.35, .48))
    for side in (1, -1):
        board = rng.choice(("rest", "godown", "port", "smoke", "entry"))
        at.sign(board, -1.35 * side, 1.65, .2 * side, 2.0, side < 0)
        for k in range(rng.randrange(3, 5)):
            a = (.35 + k * .62) * side
            at.sign(f"poster_{rng.randrange(4)}", a, 1.3 + rng.uniform(-.12, .2), (.201 + k * .002) * side, .58, side < 0)
    at.collide(0, 1.25, 0, (length, 2.4, .44))


def box_wall(at, rng, color, length=6.1, depth=1.2, level=0.0):
    """A short container used as a wall."""
    at.box(color, 0, level + 1.4, 0, (length - .12, 2.45, depth - .14))
    for side in (1, -1):
        for i in range(int(length / .3) - 1):
            at.box(color, -length / 2 + .3 + i * .3, level + 1.4, (depth / 2 - .06) * side, (.09, 2.3, .06))
        for h in (.16, 2.64):
            at.box("steel", 0, level + h, (depth / 2 - .05) * side, (length, .14, .12))
        for a in (-length / 2 + .08, length / 2 - .08):
            at.box(color, a, level + 1.4, (depth / 2 - .05) * side, (.16, 2.6, .12))
        owner = rng.randrange(6)
        at.sign(f"owner_{owner}", -.8 * side, level + 1.75, (depth / 2 + .002) * side, 2.9, side < 0)
        at.sign(f"number_{rng.randrange(8)}", 1.9 * side, level + 2.25, (depth / 2 + .002) * side, 1.2, side < 0)
    at.collide(0, level + 1.4, 0, (length, 2.62, depth), "metal")


def tea_corner(kit, x, z, turn):
    """Where the dock workers drink tea: a stall, two benches, a table and a bicycle leaning by."""
    at = At(kit, x, z, turn)
    kit.prop("bangla/tea_stall", at.pos(0, .12, 0), turn)
    at.collide(0, 1.3, -.3, (3.2, 2.4, 1.9), "wood")
    at.sign("tea", 0, 3.25, 1.3, 2.6)
    for a in (-2.6, 2.6):
        kit.prop("japan/bench", at.pos(a, .12, 1.3), turn + math.pi / 2)
    kit.prop("bangla/furn_table", at.pos(3.4, .12, 3.0), turn)
    for a in (2.6, 4.2):
        kit.prop("bangla/chair", at.pos(a, .12, 3.0), turn + (math.pi / 2 if a < 3 else -math.pi / 2))
    kit.prop("japan/bicycle", at.pos(-2.9, .12, -.6), turn + 1.5)
    kit.prop("bangla/kolshi_stack", at.pos(2.5, .12, -.8), turn)
    for a in (-1.2, 1.2):
        at.box("glow", a, 2.45, 1.15, (.16, .22, .16))
    kit.lamp(at.pos(0, 2.5, 2.0), 2.6, 10)


def yard_walls(kit, rng):
    """Paint, posters and boards on the long bare walls round the middle yard."""
    for axis, line, start, end, high in YARD_WALLS:
        length = end - start
        mid = (start + end) / 2
        # they hide the whole middle yard from eye height, so it need not be drawn behind them
        kit.occlude((line, high / 2, mid) if axis == "x" else (mid, high / 2, line), (length, high - .2, .2), math.pi / 2 if axis == "x" else 0.0)
        for side in (1, -1):
            at = At(kit, line, mid, math.pi / 2 * side) if axis == "x" else At(kit, mid, line, 0.0 if side > 0 else math.pi)
            at.box("brick", 0, .5, .14, (length, .8, .02))
            a = -length / 2 + 2.0
            while a < length / 2 - 1.5:
                world = at.pos(a, 0, 0)
                along = world[2] if axis == "x" else world[0]
                stair = abs(along - 5) < 2.2 if axis == "x" else min(abs(along + 13), abs(along - 11)) < 2.2
                if not stair:
                    kind = rng.choice(("board", "posters", "posters", "drip", "board"))
                    if kind == "board":
                        at.sign(rng.choice(("port", "godown", "danger", "jetty", "entry", "smoke", "scale")), a, 1.65, .145, 2.3)
                    elif kind == "posters":
                        for k in range(3):
                            at.sign(f"poster_{rng.randrange(4)}", a - .7 + k * .68, 1.45 + rng.uniform(-.15, .15), .145 + k * .002, .6)
                    else:
                        at.box("rust", a, high - .5, .132, (.35, .9, .006))
                        at.box("rust", a + .5, high - .35, .132, (.12, .6, .006))
                a += 3.4
            for k in range(int(length / 6) + 1):
                p = -length / 2 + k * length / int(length / 6)
                world = at.pos(p, 0, 0)
                along = world[2] if axis == "x" else world[0]
                if not (abs(along - 5) < 2.0 if axis == "x" else min(abs(along + 13), abs(along - 11)) < 2.0):
                    at.box("brick", p, high / 2 + .1, .17, (.32, high, .1))


def ground_wear(kit, rng):
    """Patched concrete, cracks with grass, tyre marks and drains."""
    def spot():
        while True:
            x, z = rng.uniform(-42, 73), rng.uniform(-57, 147)
            if not (-31 < x < 31 and -31 < z < 31) and not (z < -40 and x < -44):
                return x, z

    kit.group("Wear")
    for i in range(70):
        x, z = spot()
        At(kit, x, z, rng.choice((0, 0, math.pi / 2, .2))).box(rng.choice(("patch", "patch", "road")), 0, .1045 + i * .0001, 0, (rng.uniform(1.2, 4.2), .012, rng.uniform(.8, 2.6)))
    for i in range(110):
        x, z = spot()
        heading = rng.uniform(0, math.tau)
        for _ in range(rng.randrange(3, 8)):
            step = rng.uniform(.35, .8)
            nx, nz = x + math.cos(heading) * step, z + math.sin(heading) * step
            kit.beam("black", (x, .116, z), (nx, .116, nz), .018)
            if rng.random() < .4:
                tuft(kit, rng, nx, nz)
            x, z = nx, nz
            heading += rng.uniform(-.8, .8)
    for i in range(16):
        x, z = spot()
        heading, bend = rng.uniform(0, math.tau), rng.uniform(-.07, .07)
        for _ in range(rng.randrange(8, 18)):
            nx, nz = x + math.cos(heading) * .9, z + math.sin(heading) * .9
            for side in (-.75, .75):
                ox, oz = -math.sin(heading) * side, math.cos(heading) * side
                a, b = (x + ox, .148, z + oz), (nx + ox, .148, nz + oz)
                w = (-math.sin(heading) * .13, math.cos(heading) * .13)
                kit.quad("stain", [(a[0] - w[0], a[1], a[2] - w[1]), (a[0] + w[0], a[1], a[2] + w[1]), (b[0] + w[0], b[1], b[2] + w[1]), (b[0] - w[0], b[1], b[2] - w[1])],
                         uv=[(-.4, -.3), (.4, -.3), (.4, .3), (-.4, .3)])
            x, z = nx, nz
            heading += bend
    for z in (-37.5, 51.0, 97.0, 146.0):
        x0, x1 = (-36, 74) if z > 90 else (-42, 74)
        kit.box("black", ((x0 + x1) / 2, .108, z), (x1 - x0, .012, .42))
        x = x0
        while x < x1:
            kit.box("steel", (x, .122, z), (.07, .02, .44))
            x += .32 if int(x * 3) % 29 else 1.1
    for _ in range(260):
        side = rng.randrange(3)
        x, z = ((rng.uniform(-43, -42), rng.uniform(-38, 98)), (rng.uniform(74.5, 75.6), rng.uniform(-38, 108)), (rng.uniform(-42, 74), rng.uniform(-39.4, -38.4)))[side]
        tuft(kit, rng, x, z)


def tuft(kit, rng, x, z):
    for _ in range(5):
        a, r = rng.uniform(0, math.tau), rng.uniform(.02, .12)
        base = (x + math.cos(a) * r, .1, z + math.sin(a) * r)
        tip = (base[0] + math.cos(a) * .09, .1 + rng.uniform(.1, .28), base[2] + math.sin(a) * .09)
        wide = (-math.sin(a) * .025, math.cos(a) * .025)
        kit.quad("weed", [(base[0] - wide[0], .1, base[2] - wide[1]), (base[0] + wide[0], .1, base[2] + wide[1]), tip, tip])


PIECES = ("forklift", "crates", "covered", "van", "sacks", "tin", "covered", "crates", "brick", "boxes", "van", "drum", "nets", "pallets")


def fill(kit, rng, others):
    """Cover every few metres wherever nothing solid stands. `others` builds the kinds port_dressing knows."""
    places = []
    order = 0
    z = -29.0
    row = 0
    while z < 150:
        x = -37.0 + (row % 2) * 3.6
        while x < 74:
            px, pz = x + rng.uniform(-.8, .8), z + rng.uniform(-.8, .8)
            x += 7.2
            if pz > 99 and px < -36 or any(a < px < b and c < pz < d for a, b, c, d in CLEAR) or not kit.free(px, pz, 1.9, 1.3, 1.5):
                continue
            kind = PIECES[order % len(PIECES)]
            order += 1
            turn = rng.choice((0.0, 0.0, math.pi)) + rng.uniform(-.2, .2)
            at = At(kit, px, pz, turn)
            if kind == "forklift":
                forklift(at, rng)
            elif kind == "crates":
                tea_crates(at, rng)
            elif kind == "covered":
                covered(at, rng)
            elif kind == "van":
                van_gari(at, rng, rng.choice(("sack", "cement", "wood")))
            elif kind == "sacks":
                sack_wall(at, rng, 3.1, 4)
            elif kind == "tin":
                tin_wall(at, rng, 3.6)
            elif kind == "brick":
                brick_wall(at, rng, 4.0)
            elif kind == "boxes":
                box_wall(at, rng, rng.choice(("red", "green", "orange", "blue", "rust")), 3.4, 1.5)
            else:
                others[kind](kit, px, pz, rng)
            places.append((px, pz))
        z += 7.0
        row += 1
    return places
