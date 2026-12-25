"""The island's family vehicles: an auto-rickshaw, a kei truck, an open jeep and a saloon, with wheels, doors
and a steering wheel as parts that move, under the names `vehicles/car.gd` looks for.

blender -b --factory-startup -P art/vehicles_cars.py [-- cng kei jeep sedan]

Everything is written in the game's axes: x to the vehicle's left, y up, z ahead.
"""
import sys
from math import cos, sin, pi, tau, radians
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bmesh                                                        # noqa: E402
from mathutils import Vector                                        # noqa: E402
from vehicles_parts import *                                        # noqa: E402,F403

M = {}


def V(p):
    """Game point to Blender point."""
    return (p[0], -p[2], p[1])


def paints():
    def glass():
        mat = material("GLASS", (.10, .17, .19), .04, .5)
        mat.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = .28
        mat.surface_render_method = "BLENDED"
        return mat
    M.clear()
    M.update(
        paint=material("PAINT", (.5, .5, .5), .28, .35), black=material("BLACK", (.012, .012, .013), .65),
        trim=material("TRIM", (.035, .035, .038), .45, .2), tyre=material("TYRE", (.014, .014, .013), .9),
        chrome=material("CHROME", (.66, .68, .70), .18, .9), rim=material("RIM", (.45, .47, .50), .3, .85),
        seat=material("INTERIOR_seat", (.16, .075, .035), .7), dash=material("INTERIOR_dark", (.028, .026, .025), .8),
        canvas=material("CANVAS", (.022, .022, .022), .95), cream=material("CREAM", (.72, .62, .40), .5),
        yellow=material("GOLD", (.80, .45, .03), .4, .2), white=material("LAMP_WHITE", (.85, .83, .74), .12, .3),
        red=material("LAMP_RED", (.48, .006, .004), .2), amber=material("LAMP_AMBER", (.85, .30, .005), .2),
        plate=material("PLATE", (.75, .76, .72), .4), glass=glass(), wood=material("BED_LINER", (.13, .09, .055), .8))


def solid(name, verts, faces, mat, bevel=0.0, smooth=False):
    """A closed shape with its faces turned outwards and its edges rounded."""
    obj = mesh(name, [V(v) for v in verts], faces, M[mat], smooth=smooth)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    if bevel:
        mod = obj.modifiers.new("Soft edges", "BEVEL")
        mod.width = bevel
        mod.segments = 3
        mod.limit_method = "ANGLE"
        obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
        for p in obj.data.polygons:
            p.use_smooth = True
    return obj


def prism(name, profile, x0, x1, mat, bevel=.03, narrow=None):
    """A side profile [(z, y)] pushed across from x0 to x1. `narrow(y)` leans the sides in."""
    n = len(profile)
    k = (lambda y: 1.0) if narrow is None else narrow
    verts = [(x * k(y), y, z) for x in (x0, x1) for z, y in profile]
    faces = [tuple(range(n)), tuple(range(n, 2 * n))]
    faces += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return solid(name, verts, faces, mat, bevel)


def block(name, center, size, mat, bevel=.02):
    x, y, z = center
    w, h, d = (s / 2 for s in size)
    return prism(name, [(z - d, y - h), (z + d, y - h), (z + d, y + h), (z - d, y + h)], x - w, x + w, mat,
                 min(bevel, min(size) * .4))


def pipe(name, points, radius, mat, sides=10, closed=False):
    return tube(name, [V(p) for p in points], radius, M[mat], sides, closed)


def inside(points, radius, inset=.028):
    """A dark strip on the cabin side of a painted post."""
    pipe("Inner trim", [(x - inset * (x > 0) + inset * (x < 0), y - .008, z) for x, y, z in points], radius, "dash", 8)


def ball(name, center, size, mat, segments=20, rings=10):
    return ellipsoid(name, V(center), (size[0], size[2], size[1]), M[mat], segments, rings)


def pane(name, corners, mat="glass"):
    return mesh(name, [V(c) for c in corners], [tuple(range(len(corners)))], M[mat])


def node(name, at, parts=(), parent=None):
    return pivot(name, V(at), list(parts), parent)


def around(name, x, y, z, profile, mat, segments=36):
    """A shape of turned rings about the axle: profile is [(across, radius)]."""
    verts, faces = [], []
    for i in range(segments):
        a = tau * i / segments
        verts += [(x + u, y + r * cos(a), z + r * sin(a)) for u, r in profile]
    n = len(profile)
    for i in range(segments):
        j = (i + 1) % segments
        faces += [(i * n + k, j * n + k, j * n + k + 1, i * n + k + 1) for k in range(n - 1)]
    return solid(name, verts, faces, mat, smooth=True)


def wheel(x, y, z, width, spokes=8, knobs=0):
    """Tyre, rim and hub cap, the outer face away from the body."""
    r, w, s = y, width / 2, 1 if x > 0 else -1
    parts = [around("Tyre", x, y, z, [(-w * .8, r * .62), (-w, r * .72), (-w, r * .9), (-w * .72, r * .99), (-w * .2, r),
                                      (w * .2, r), (w * .72, r * .99), (w, r * .9), (w, r * .72), (w * .8, r * .62)], "tyre"),
             around("Barrel", x, y, z, [(-w * .8, r * .62), (w * .8, r * .62)], "trim"),
             around("Lip", x + s * w * .82, y, z, [(-.012, r * .56), (.012, r * .62), (.014, r * .66), (-.012, r * .66)], "rim"),
             around("Dish", x + s * w * .30, y, z, [(0, .001), (0, r * .58)], "black"),
             around("Cap", x + s * w * .6, y, z, [(-s * .06, r * .24), (s * .01, r * .2), (s * .04, .001)][::1], "chrome", 20)]
    for i in range(spokes):
        a = tau * i / spokes
        u = x + s * w * .66
        parts.append(pipe("Spoke", [(u, y + r * .18 * cos(a), z + r * .18 * sin(a)),
                                    (u - s * w * .1, y + r * .58 * cos(a), z + r * .58 * sin(a))], r * .055, "rim", 6))
    for i in range(knobs):
        a = tau * i / knobs
        for side in (-.5, .5):
            tread = block("Knob", (x + side * w, y + r * cos(a), z + r * sin(a)), (w * .7, .035, .06), "tyre", .008)
            turn = tread.data
            c = Vector(V((x + side * w, y + r * cos(a), z + r * sin(a))))
            for v in turn.vertices:
                p = v.co - c
                v.co = c + Vector((p.x, p.y * cos(a) - p.z * sin(a), p.y * sin(a) + p.z * cos(a)))
            parts.append(tread)
    return parts


def wheels(hubs, width, spokes=8, knobs=0):
    for key, hub in hubs.items():
        hub_node = node("HUB_" + key, hub, wheel(*hub, width, spokes, knobs))
        if key[0] == "F":
            node("STEER_" + key, hub, [hub_node])


def steering(at, radius, tilt, bar=False):
    """`tilt` is how far the column points up from level, in degrees."""
    t = radians(tilt)
    up = (0, cos(t), sin(t))                       # towards the top of the wheel
    axis = (0, sin(t), -cos(t))
    x, y, z = at
    def on(a, r=radius, lift=0.0):
        return (x - r * cos(a), y + up[1] * r * sin(a) + axis[1] * lift, z + up[2] * r * sin(a) + axis[2] * lift)
    parts = []
    if bar:
        parts.append(pipe("Bar", [(x - radius - .05, y, z), (x - radius * .5, y + .02, z + .03), (x + radius * .5, y + .02, z + .03),
                                  (x + radius + .05, y, z)], .018, "chrome"))
        for s in (-1, 1):
            parts.append(pipe("Grip", [(x + s * (radius - .07), y + .002, z + .005), (x + s * (radius + .06), y, z)], .027, "black"))
    else:
        parts.append(pipe("Rim", [on(tau * i / 32) for i in range(32)], .02, "black", 8, True))
        for a in (0, pi, pi * 1.5):
            parts.append(pipe("Arm", [at, on(a)], .014, "trim", 6))
    parts.append(ball("Boss", at, (.05, .035, .05), "dash"))
    spin = node("CABIN_steering_spin", at, parts)
    frame = node("CABIN_steering_axis", at, [])
    # its own axes are what the hands are placed by: x to the right, y along the column
    frame.rotation_euler = (radians(90) - t, 0, pi)
    bpy.context.view_layer.update()
    world = spin.matrix_world.copy()
    spin.parent = frame
    spin.matrix_world = world
    spin.rotation_euler = (0, 0, 0)
    pipe("Column", [at, (x, y - axis[1] * .28, z - axis[2] * .28)], .022, "trim", 8)


def seat(x, y, z, width=.46, back=.55, mat="seat"):
    """`y` is where the sitter's hips are."""
    block("Cushion", (x, y - .13, z + .08), (width, .12, .46), mat, .05)
    prism("Back", [(z - .22, y - .1), (z - .11, y - .1), (z - .19, y + back), (z - .29, y + back)], x - width / 2, x + width / 2, mat, .05)


def lamp(x, y, z, radius, mat="white", ahead=1):
    around_z = [(x + radius * cos(tau * i / 24), y + radius * sin(tau * i / 24), z) for i in range(24)]
    pipe("Bezel", around_z, radius * .18, "chrome", 8, True)
    ball("Lens", (x, y, z - ahead * radius * .1), (radius * .9, radius * .9, radius * .45), mat)


def arch(z, r, y0, steps=8):
    """The bottom edge of a side panel rising over a wheel, front to back."""
    return [(z + r * cos(pi * i / steps), y0 + r * sin(pi * i / steps)) for i in range(steps + 1)]


def fender(x0, x1, z, r, y, mat="trim", thick=.05):
    outer = [(z + (r + thick) * cos(pi * i / 14), y + (r + thick) * sin(pi * i / 14)) for i in range(1, 14)]
    inner = [(z + r * cos(pi * i / 14), y + r * sin(pi * i / 14)) for i in range(13, 0, -1)]
    prism("Fender", outer + inner, x0, x1, mat, .014)


def mirror(x, y, z):
    s = 1 if x > 0 else -1
    pipe("Stalk", [(x, y, z), (x + s * .12, y + .05, z + .02)], .014, "trim", 6)
    block("Mirror", (x + s * .15, y + .08, z + .02), (.09, .12, .06), "paint", .025)
    pane("Mirror glass", [(x + s * (.15 + a * .035), y + .08 + b * .045, z - .012) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], "chrome")


def plate(y, z, ahead=1):
    block("Plate", (0, y, z), (.36, .12, .015), "plate", .004)
    for i in range(5):
        block("Mark", (-.11 + i * .055, y, z + ahead * .011), (.026, .055, .006), "black", .002)


def doors(half, z_back, z_front, y0, y1, top=None, mat="paint"):
    """Front hinged side doors. `top` adds a window frame: (z_back, z_front, y, half width there)."""
    for side, s in (("L", 1), ("R", -1)):
        parts = [prism("Door", [(z_back, y0), (z_front, y0), (z_front, y1), (z_back, y1)], s * half - .03, s * half + .012, mat, .025),
                 block("Handle", (s * (half + .024), y1 - .09, z_back + .12), (.02, .03, .12), "chrome", .008),
                 block("Lining", (s * (half - .042), (y0 + y1) / 2, (z_back + z_front) / 2), (.02, (y1 - y0) * .85, (z_front - z_back) * .9), "dash", .008)]
        if top:
            t_back, t_front, ty, th = top
            a, b, c, d = (s * half, y1, z_front), (s * th, ty, t_front), (s * th, ty, t_back), (s * half, y1, z_back)
            parts.append(pipe("Frame", [a, b, c, d], .026, mat, 8))
            parts.append(pipe("Inner trim", [(x - s * .024, y, z) for x, y, z in (a, b, c, d)], .022, "dash", 8))
            parts.append(pane("Door glass", [a, b, c, d]))
        node("HINGE_door_" + side, (s * half, y0, z_front), parts)


# ---------------------------------------------------------------- the four vehicles
def sedan():
    hubs = {"FL": (.76, .32, 1.38), "FR": (-.76, .32, 1.38), "RL": (.76, .32, -1.32), "RR": (-.76, .32, -1.32)}
    wheels(hubs, .22, 10)
    r = .40
    # nose, bonnet, boot and the two side bodies, open between for the people
    prism("Nose", [(1.82, .36), (2.14, .42), (2.16, .66), (2.06, .80), (1.82, .84)], -.82, .82, "paint", .07)
    prism("Bonnet", [(.72, .60), (1.90, .60), (1.90, .83), (.80, .95), (.72, .95)], -.60, .60, "paint", .05)
    prism("Boot", [(-2.08, .50), (-1.30, .50), (-1.30, .98), (-2.02, .94), (-2.12, .82)], -.62, .62, "paint", .06)
    for s in (-1, 1):
        x0, x1 = sorted((s * .60, s * .84))
        prism("Front wing", [(.72, .34)] + arch(1.38, r, .34)[::-1] + [(1.90, .34), (1.90, .84), (.72, .94)], x0, x1, "paint", .05)
        prism("Rear wing", [(-2.10, .42)] + arch(-1.32, r, .34)[::-1] + [(-.50, .34), (-.50, .95), (-2.05, .96), (-2.14, .80)], x0, x1, "paint", .05)
        pipe("Waist line", [(s * .852, .70, -2.05), (s * .852, .70, -.52)], .012, "chrome", 6)
        pipe("Waist line front", [(s * .852, .70, .72), (s * .852, .70, 1.95)], .012, "chrome", 6)
        block("Sill", (s * .78, .31, 0), (.10, .10, 2.0), "trim", .03)
        fender(*sorted((s * .76, s * .865)), 1.38, r, .32, "trim", .035)
        fender(*sorted((s * .76, s * .865)), -1.32, r, .32, "trim", .035)
    block("Floor", (0, .33, -.10), (1.62, .08, 1.85), "dash")
    block("Front wheel well", (0, .52, 1.38), (1.2, .2, .9), "black", .0)
    block("Rear wheel well", (0, .52, -1.32), (1.2, .2, .8), "black", .0)
    doors(.83, -.50, .72, .36, .95, (-.46, .34, 1.50, .66))
    # greenhouse: screen, pillars, roof, rear window
    roof = [(-.98, 1.50), (-.70, 1.575), (.02, 1.60), (.36, 1.53), (.34, 1.49), (-.96, 1.47)]
    prism("Roof", roof, -.69, .69, "cream", .035)
    pane("Screen", [(-.73, .95, .80), (.73, .95, .80), (.65, 1.50, .35), (-.65, 1.50, .35)])
    pane("Rear window", [(-.71, .98, -1.38), (.71, .98, -1.38), (.64, 1.49, -.97), (-.64, 1.49, -.97)])
    for s in (-1, 1):
        pipe("A pillar", [(s * .77, .93, .81), (s * .66, 1.51, .35)], .04, "paint")
        inside([(s * .77, .93, .81), (s * .66, 1.51, .35)], .034)
        inside([(s * .665, 1.50, .35), (s * .665, 1.50, -.97)], .026)
        inside([(s * .77, .96, -1.38), (s * .65, 1.49, -.97)], .056, .032)
        pipe("B pillar", [(s * .815, .93, -.50), (s * .665, 1.50, -.47)], .038, "trim")
        pipe("C pillar", [(s * .77, .96, -1.38), (s * .65, 1.49, -.97)], .065, "paint")
        pipe("Roof edge", [(s * .665, 1.50, .35), (s * .665, 1.50, -.97)], .03, "paint")
        pipe("Belt", [(s * .835, .955, -.50), (s * .80, .96, -1.40)], .016, "chrome", 6)
        side = [(s * .815, .96, -.56), (s * .66, 1.47, -.53), (s * .66, 1.47, -.94), (s * .775, .99, -1.30)]
        pane("Rear side glass", side)
        block("Rear door", (s * .835, .66, -.86), (.03, .55, .66), "paint", .012)
        block("Rear handle", (s * .862, .84, -1.06), (.016, .03, .11), "chrome", .006)
        mirror(s * .80, 1.0, .66)
        lamp(s * .58, .66, 2.14, .095)
        block("Indicator", (s * .58, .50, 2.145), (.18, .06, .03), "amber", .01)
        block("Tail lamp", (s * .62, .76, -2.115), (.26, .16, .05), "red", .03)
        block("Reverse lamp", (s * .42, .76, -2.115), (.09, .12, .045), "white", .02)
    block("Grille", (0, .64, 2.145), (.70, .20, .04), "black", .02)
    for i in range(5):
        block("Bar", (0, .57 + i * .036, 2.17), (.66, .012, .012), "chrome", .003)
    for z, ahead in ((2.17, 1), (-2.15, -1)):
        block("Bumper", (0, .45, z - ahead * .02), (1.70, .14, .12), "chrome", .05)
        plate(.47, z + ahead * .05, ahead)
    block("Roof sign", (0, 1.68, -.25), (.46, .15, .17), "yellow", .05)
    block("Sign foot", (0, 1.60, -.25), (.34, .05, .12), "black", .01)
    block("Dashboard", (0, .86, .70), (1.50, .18, .24), "dash", .07)
    steering((-.38, .93, .46), .17, 28)
    seat(-.38, .62, -.06)
    seat(.38, .62, -.06)
    block("Rear cushion", (0, .50, -.86), (1.44, .14, .50), "seat", .05)
    prism("Rear back", [(-1.16, .52), (-1.04, .52), (-1.20, 1.14), (-1.31, 1.14)], -.72, .72, "seat", .05)
    pipe("Exhaust", [(-.45, .33, -1.9), (-.45, .31, -2.18)], .032, "chrome")


def jeep():
    hubs = {"FL": (.86, .43, 1.28), "FR": (-.86, .43, 1.28), "RL": (.86, .43, -1.22), "RR": (-.86, .43, -1.22)}
    wheels(hubs, .32, 6, 16)
    prism("Bonnet", [(.66, .72), (1.72, .72), (1.72, 1.04), (.66, 1.14)], -.52, .52, "paint", .06)
    block("Grille panel", (0, .83, 1.73), (1.06, .50, .10), "paint", .035)
    for i in range(7):
        block("Slot", (-.24 + i * .08, .86, 1.785), (.035, .30, .02), "black", .006)
    block("Floor", (0, .58, -.35), (1.56, .09, 2.3), "dash")
    block("Chassis", (0, .48, 0), (.80, .16, 3.3), "black", .03)
    for s in (-1, 1):
        x0, x1 = sorted((s * .70, s * .86))
        prism("Scuttle", [(.56, .56), (.88, .56), (.88, 1.10), (.56, 1.14)], x0, x1, "paint", .04)
        prism("Tub", [(-1.86, .66)] + arch(-1.22, .52, .50)[::-1] + [(-.42, .56), (-.42, 1.12), (-1.86, 1.12)], x0, x1, "paint", .045)
        fender(*sorted((s * .50, s * 1.05)), 1.28, .53, .44, "black", .06)
        fender(*sorted((s * .72, s * 1.05)), -1.22, .53, .44, "black", .06)
        block("Step", (s * .93, .46, .05), (.20, .06, 1.15), "trim", .02)
        lamp(s * .37, .93, 1.80, .10)
        block("Indicator", (s * .70, .80, 1.62), (.12, .09, .06), "amber", .02)
        block("Tail lamp", (s * .70, .92, -1.875), (.14, .20, .04), "red", .02)
        pipe("Screen post", [(s * .74, 1.10, .70), (s * .70, 1.74, .50)], .035, "trim")
        pipe("Roll bar side", [(s * .70, 1.0, -.52), (s * .66, 1.90, -.52), (s * .66, 1.90, -1.10), (s * .72, 1.10, -1.78)], .048, "trim")
        pipe("Roof rail", [(s * .70, 1.74, .50), (s * .66, 1.90, -.52)], .03, "trim")
        mirror(s * .78, 1.25, .66)
    doors(.83, -.42, .56, .56, 1.04)
    block("Tail gate", (0, .90, -1.84), (1.50, .46, .08), "paint", .025)
    pipe("Screen top", [(-.70, 1.74, .50), (.70, 1.74, .50)], .035, "trim")
    pipe("Screen foot", [(-.74, 1.12, .70), (.74, 1.12, .70)], .03, "trim")
    pane("Screen", [(-.72, 1.14, .69), (.72, 1.14, .69), (.69, 1.72, .51), (-.69, 1.72, .51)])
    for z in (-.52, -1.10):
        pipe("Roll bar", [(-.66, 1.90, z), (.66, 1.90, z)], .048, "trim")
    block("Lamp bar", (0, 1.99, -.52), (.9, .07, .09), "black", .02)
    for x in (-.30, -.10, .10, .30):
        ball("Roof lamp", (x, 1.99, -.47), (.06, .045, .02), "white", 12, 6)
    for z, ahead in ((1.90, 1), (-1.95, -1)):
        block("Bumper", (0, .55, z), (1.70, .14, .14), "black", .04)
        plate(.56, z + ahead * .08, ahead)
    pipe("Bull bar", [(-.5, .55, 1.95), (-.46, .98, 1.94), (.46, .98, 1.94), (.5, .55, 1.95)], .035, "chrome")
    spare = [around("Spare", 0, 0, 0, [(-.11, .27), (-.14, .34), (-.10, .42), (.10, .42), (.14, .34), (.11, .27)], "tyre"),
             around("Spare face", 0, 0, 0, [(-.08, .001), (-.09, .27)], "rim")]
    for part in spare:                                  # turned to hang flat on the tail gate
        for v in part.data.vertices:
            x, y, z = v.co.x, v.co.y, v.co.z
            v.co = Vector(V((0, 1.02, -2.02))) + Vector((y, x, z))
    block("Dashboard", (0, 1.02, .60), (1.46, .16, .16), "dash", .05)
    steering((-.42, 1.18, .42), .17, 30)
    for x in (-.42, .42):
        seat(x, .92, -.08, .50, .55, "canvas")
        seat(x, .92, -.98, .56, .50, "canvas")
        block("Seat box", (x, .70, -.04), (.44, .18, .36), "black", .02)
        block("Seat box rear", (x, .70, -.94), (.50, .18, .36), "black", .02)


def kei():
    hubs = {"FL": (.64, .29, 1.22), "FR": (-.64, .29, 1.22), "RL": (.64, .29, -1.02), "RR": (-.64, .29, -1.02)}
    wheels(hubs, .18, 8)
    block("Chassis", (0, .40, -.10), (.86, .14, 3.0), "black", .02)
    # the flat fronted cab
    prism("Nose", [(1.52, .42), (1.74, .48), (1.76, 1.10), (1.66, 1.18), (1.52, 1.18)], -.72, .72, "paint", .06)
    block("Cab floor", (0, .52, 1.0), (1.40, .09, 1.15), "dash")
    block("Cab back", (0, .84, .43), (1.42, .68, .08), "paint", .03)
    for s in (-1, 1):
        x0, x1 = sorted((s * .60, s * .73))
        prism("Cab foot", [(.40, .52), (.62, .52), (.62, 1.18), (.40, 1.18)], x0, x1, "paint", .025)
        prism("Cab front", [(1.42, .52)] + [(1.56, .62), (1.70, .46), (1.70, 1.18), (1.42, 1.18)], x0, x1, "paint", .035)
        fender(*sorted((s * .62, s * .755)), 1.22, .36, .29, "black", .04)
        pipe("A pillar", [(s * .70, 1.17, 1.70), (s * .66, 1.86, 1.50)], .038, "paint")
        inside([(s * .70, 1.17, 1.70), (s * .66, 1.86, 1.50)], .032)
        inside([(s * .70, 1.17, .46), (s * .66, 1.86, .48)], .034)
        pipe("B pillar", [(s * .70, 1.17, .46), (s * .66, 1.86, .48)], .042, "paint")
        pipe("Roof edge", [(s * .66, 1.86, 1.50), (s * .66, 1.86, .48)], .032, "paint")
        mirror(s * .73, 1.30, 1.58)
        lamp(s * .50, .82, 1.765, .085)
        block("Indicator", (s * .50, .66, 1.765), (.17, .06, .03), "amber", .01)
    doors(.72, .62, 1.42, .54, 1.18, (.64, 1.42, 1.80, .665))
    prism("Roof", [(.42, 1.84), (1.52, 1.84), (1.50, 1.93), (1.30, 1.96), (.48, 1.95)], -.69, .69, "paint", .045)
    pane("Screen", [(-.68, 1.19, 1.70), (.68, 1.19, 1.70), (.64, 1.83, 1.51), (-.64, 1.83, 1.51)])
    pane("Back window", [(-.62, 1.22, .45), (.62, 1.22, .45), (.60, 1.80, .47), (-.60, 1.80, .47)])
    for x in (-.35, .35):
        pipe("Wiper", [(x, 1.22, 1.725), (x + .24, 1.42, 1.67)], .008, "black", 5)
    block("Front panel", (0, .98, 1.77), (.80, .12, .025), "black", .008)
    for i in range(4):
        block("Vent", (-.24 + i * .16, .98, 1.79), (.10, .03, .012), "chrome", .003)
    block("Front bumper", (0, .47, 1.76), (1.46, .15, .14), "black", .045)
    plate(.49, 1.84)
    block("Dashboard", (0, 1.08, 1.52), (1.28, .16, .20), "dash", .06)
    steering((-.34, 1.17, 1.30), .16, 40)
    for x in (-.34, .34):
        seat(x, .90, .80, .46, .50)
    # the bed, with a low wall all round and benches for the friends
    block("Bed floor", (0, .66, -.70), (1.42, .08, 2.14), "wood", .012)
    for i in range(7):
        block("Rib", (-.54 + i * .18, .705, -.70), (.05, .015, 2.06), "trim", .004)
    for s in (-1, 1):
        block("Bed side", (s * .73, .84, -.70), (.055, .32, 2.16), "paint", .022)
        block("Side rib", (s * .762, .84, -.70), (.012, .05, 2.06), "trim", .004)
        pipe("Hand rail", [(s * .73, 1.0, .30), (s * .73, 1.14, .22), (s * .73, 1.14, -1.66), (s * .73, 1.0, -1.74)], .022, "chrome", 8)
        block("Mud flap", (s * .66, .30, -1.45), (.20, .28, .02), "black", .006)
        block("Tail lamp", (s * .56, .52, -1.785), (.20, .10, .03), "red", .015)
        block("Bench", (s * .50, .80, -.82), (.34, .10, 1.55), "canvas", .035)
        fender(*sorted((s * .66, s * .73)), -1.02, .36, .29, "black", .03)
    block("Tail gate", (0, .84, -1.78), (1.46, .32, .05), "paint", .02)
    block("Gate rib", (0, .84, -1.81), (1.30, .06, .012), "trim", .004)
    pipe("Guard frame", [(-.66, .72, .34), (-.66, 1.96, .34), (.66, 1.96, .34), (.66, .72, .34)], .028, "trim", 8)
    plate(.50, -1.80, -1)


def cng():
    hubs = {"FL": (.075, .24, 1.12), "FR": (-.075, .24, 1.12), "RL": (.66, .26, -.78), "RR": (-.66, .26, -.78)}
    for key, hub in hubs.items():
        hub_node = node("HUB_" + key, hub, wheel(*hub, .12 if key[0] == "F" else .15, 6))
        if key[0] == "F":
            node("STEER_" + key, hub, [hub_node])
    # the rounded snout over the single front wheel
    prism("Snout", [(.98, .54), (1.30, .56), (1.44, .70), (1.40, 1.00), (1.20, 1.14), (.98, 1.16)], -.40, .40, "paint", .14,
          lambda y: 1.25 - y * .3)
    fender(-.17, .17, 1.12, .29, .24, "paint", .05)
    for s in (-1, 1):
        pipe("Fork", [(s * .17, .24, 1.12), (s * .13, .66, 1.08)], .03, "trim", 8)
        pipe("A pillar", [(s * .46, 1.10, 1.02), (s * .52, 1.72, .86)], .034, "paint")
        pipe("Mid pillar", [(s * .64, .46, .05), (s * .62, 1.80, .05)], .032, "paint")
        pipe("Rear pillar", [(s * .64, .80, -1.14), (s * .60, 1.72, -1.10)], .034, "paint")
        pipe("Roof edge", [(s * .52, 1.74, .86), (s * .62, 1.82, .05), (s * .60, 1.76, -1.10)], .034, "paint")
        x0, x1 = sorted((s * .58, s * .68))
        prism("Rear side", [(-1.20, .36), (-1.09, .36)] + arch(-.78, .33, .24, 6)[::-1][1:-1] + [(-.40, .36), (-.34, .84), (-1.20, .86)], x0, x1, "paint", .04)
        fender(*sorted((s * .60, s * .73)), -.78, .33, .26, "paint", .045)
        # grab bars across the open sides
        pipe("Side bar", [(s * .66, .84, -.34), (s * .66, .84, .05)], .022, "chrome", 8)
        mirror(s * .47, 1.20, 1.02)
        lamp(s * .22, .92, 1.40, .07)
        block("Indicator", (s * .36, .86, 1.30), (.09, .06, .07), "amber", .02)
        block("Tail lamp", (s * .50, .66, -1.215), (.14, .18, .03), "red", .015)
    for s in (-1, 1):                                    # the little gates of the passengers' compartment
        side = "L" if s > 0 else "R"
        x = s * .655
        parts = [block("Gate", (x, .56, .05 - .02), (.035, .34, .05), "paint", .012),
                 pipe("Gate rail", [(x, .72, .04), (x, .72, -.33), (x, .46, -.33), (x, .46, .04)], .02, "chrome", 8),
                 block("Gate panel", (x, .56, -.15), (.025, .20, .34), "paint", .01)]
        node("HINGE_door_" + side, (x, .46, .05), parts)
    block("Floor", (0, .38, -.04), (1.24, .08, 2.10), "dash")
    block("Toe board", (0, .44, .96), (.92, .10, .20), "paint", .04)
    block("Front apron", (0, .76, .98), (.90, .66, .09), "paint", .05)
    block("Back wall", (0, .68, -1.16), (1.30, .60, .09), "paint", .05)
    block("Engine cover", (0, .50, -1.0), (1.10, .24, .28), "black", .04)
    pane("Screen", [(-.45, 1.12, 1.03), (.45, 1.12, 1.03), (.50, 1.68, .88), (-.50, 1.68, .88)])
    pipe("Screen foot", [(-.46, 1.10, 1.03), (.46, 1.10, 1.03)], .028, "paint", 8)
    pipe("Screen top", [(-.52, 1.72, .86), (.52, 1.72, .86)], .028, "paint", 8)
    pipe("Wiper", [(0, 1.66, .91), (.20, 1.40, .97)], .008, "black", 5)
    prism("Hood", [(-1.20, 1.70), (-1.10, 1.83), (-.30, 1.93), (.55, 1.90), (.92, 1.75), (.86, 1.72), (.05, 1.82), (-1.12, 1.74)],
          -.64, .64, "canvas", .05)
    prism("Rear hood", [(-1.20, 1.28), (-1.13, 1.28), (-1.08, 1.76), (-1.18, 1.73)], -.61, .61, "canvas", .03)
    pane("Rear window", [(-.30, 1.42, -1.215), (.30, 1.42, -1.215), (.30, 1.64, -1.19), (-.30, 1.64, -1.19)])
    for x in (-.46, .46):
        pipe("Hood stripe", [(x, 1.90, -1.0), (x, 1.955, -.30), (x, 1.92, .55)], .012, "yellow", 6)
    block("Front band", (0, 1.70, .91), (1.0, .09, .03), "yellow", .012)
    block("Snout band", (0, .76, 1.435), (.44, .06, .03), "cream", .012)
    plate(.62, 1.40)
    plate(.56, -1.22, -1)
    block("Bumper", (0, .40, -1.21), (1.32, .09, .08), "chrome", .03)
    steering((0, 1.06, .82), .28, 75, True)
    block("Meter box", (.26, 1.16, .94), (.14, .12, .09), "trim", .02)
    block("Meter face", (.26, 1.17, .89), (.09, .06, .012), "plate", .004)
    seat(0, .72, .34, .44, .42, "canvas")
    block("Driver stand", (0, .50, .36), (.34, .22, .30), "black", .03)
    pipe("Divider", [(-.62, .96, .05), (.62, .96, .05)], .024, "chrome", 8)
    for x in (-.38, 0, .38):
        pipe("Divider rail", [(x, .42, .05), (x, .96, .05)], .016, "chrome", 6)
    block("Bench", (0, .59, -.62), (1.20, .14, .46), "seat", .05)
    block("Bench box", (0, .46, -.66), (1.14, .18, .36), "black", .02)
    prism("Bench back", [(-1.08, .62), (-.96, .62), (-1.06, 1.22), (-1.16, 1.22)], -.60, .60, "seat", .05)


MODELS = {"cng": cng, "kei": kei, "jeep": jeep, "sedan": sedan}


def build(name):
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)
    paints()
    MODELS[name]()
    export(name)


if __name__ == "__main__":
    for wanted in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(MODELS)):
        build(wanted)
