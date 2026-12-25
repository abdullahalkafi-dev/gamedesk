"""The buildings of the military camp, one function each. A building stands on its origin, its front to +z."""
import math

from mathutils import Vector

from camp_things import *

W = 1.45          # door openings; the leaf is 1.3 wide
WIN = (1.3, 1.0, 2.25)


def win(u, w=1.3, low=1.0, high=2.25):
    return (u, w, low, high, "window")


def door(u, kind="door_wood"):
    return (u, W, 0.0, 2.3, kind)


def house(m, x0, x1, z0, z1, height, mat, south=(), east=(), north=(), west=(), base=0.0, inner="plaster_in", thick=0.26):
    """Four walls. Openings are given as distance from the left end of each side, seen from outside."""
    for a, b, openings in (((x0, z1), (x1, z1), south), ((x1, z1), (x1, z0), east),
                           ((x1, z0), (x0, z0), north), ((x0, z0), (x0, z1), west)):
        m.wall(a, b, height, mat, inner, base, thick, openings)
    for x in (x0, x1):
        for z in (z0, z1):
            m.box((x, base + height / 2, z), (thick + 0.05, height, thick + 0.05), mat, 0.02)


def plinth(m, x0, x1, z0, z1, mat="floor"):
    m.box(((x0 + x1) / 2, 0.06, (z0 + z1) / 2), (x1 - x0 + 0.5, 0.12, z1 - z0 + 0.5), "concrete", 0.03, solid=True)
    m.box(((x0 + x1) / 2, 0.118, (z0 + z1) / 2), (x1 - x0 - 0.2, 0.014, z1 - z0 - 0.2), mat)


def step(m, x, z, width=2.0, yaw=0.0):
    with m.at((x, 0, z), yaw):
        m.box((0, 0.05, 0.3), (width, 0.1, 0.5), "concrete", 0.02, solid=True)


def plate(m, name, pos, yaw=0.0, width=1.5):
    m.sign(pos, width, width * 0.3, RECTS[name], yaw)


def aircon(m, pos, yaw=0.0):
    m.prop("aircon", pos, yaw, inside=False)


# ---------------------------------------------------------------- headquarters
def hq(m):
    x0, x1, z0, z1 = -11.0, 11.0, -6.0, 6.0
    mid, roof = 3.52, 6.92
    plinth(m, x0, x1, z0, z1)
    # ground floor and upper floor
    house(m, x0, x1, z0, z1, mid - 0.12, "plaster_green", base=0.12,
          south=[win(2.5), win(5.5), door(11.0), win(16.5), win(19.5)],
          east=[win(3.0), win(8.5)], north=[win(3.0), door(5.0), win(15.0), win(19.0)],
          west=[win(2.5), door(8.5, "door_steel")], thick=0.3)
    house(m, x0, x1, z0, z1, roof - mid, "plaster_green", base=mid,
          south=[win(2.5), win(5.5), win(9.4), win(12.6), win(16.5), win(19.5)],
          east=[win(2.0), win(10.0)], north=[win(3.0), win(7.5), win(19.0)], west=[win(3.0), win(9.0)], thick=0.3)
    m.slab(x0, x1, z0, z1, mid, "planks", 0.22, holes=[(-2.4, 1.7, -5.85, -4.1)])
    m.flat_roof(x0, x1, z0, z1, roof + 0.1, holes=[(9.15, 10.85, -1.8, 2.3)], mat="plaster_green")
    for y in (mid - 0.05, roof - 0.1):
        for z, d in ((z1 + 0.17, 1), (z0 - 0.17, -1)):
            m.box((0, y, z), (22.6, 0.18, 0.12), "concrete", 0.02)
        for x in (x0 - 0.17, x1 + 0.17):
            m.box((x, y, 0), (0.12, 0.18, 12.4), "concrete", 0.02)
    # inside walls, ground floor: lobby in the middle
    for x in (-4.5, 4.5):
        m.wall((x, z0), (x, z1), mid - 0.34, "plaster_in", base=0.12, thick=0.16, openings=[(6.3, 1.5, 0.0, 2.3, "open")])
    # upper floor: office, map room, records
    for x in (-4.5, 4.5):
        m.wall((x, z0), (x, z1), roof - mid - 0.2, "plaster_in", base=mid, thick=0.16, openings=[(7.6, 1.5, 0.0, 2.3, "open")])
    m.stairs((-3.5, 0.12, -4.95), (1.7, mid, -4.95), 1.45, "planks", rails=(True, False), solid_under=True)
    m.rail((-2.4, -4.1), (1.7, -4.1), mid)
    m.rail((-2.4, -5.85), (-2.4, -4.1), mid)
    # to the roof, along the east wall
    m.stairs((10.0, mid, 3.6), (10.0, roof + 0.1, -1.8), 1.45, "planks", rails=(False, True))
    m.rail((9.15, -1.2), (9.15, 2.3), roof + 0.1)
    m.rail((9.15, 2.3), (10.85, 2.3), roof + 0.1)
    for a, b in (((9.0, 2.6), (10.95, 2.6)), ((9.0, -1.6), (9.0, 2.6))):
        m.wall(a, b, 2.25, "corrugated", "corrugated", roof + 0.1, 0.1)
    m.box((9.95, roof + 2.42, 0.4), (2.4, 0.1, 4.8), "roof", 0.02, solid=True)
    m.marker("Post_hq_roof", (-6, roof + 0.1, 3))
    m.marker("Cover_hq_roof", (0, roof + 0.1, 4.6))
    # roof things
    for x, z in ((-7, -3), (-3, -3.5)):
        m.box((x, roof + 0.55, z), (1.4, 0.9, 1.1), "corrugated", 0.05, solid=True)
    m.cyl((4, roof + 0.1, -4), 0.05, 4.0, "steel", 7)
    for y in (2.6, 3.3, 4.0):
        m.tube([(3.4, roof + y, -4), (4.6, roof + y, -4)], 0.015, "steel", 5)
    for a, b in (((-4.0, 5.3), (-1.0, 5.3)), ((1.5, 5.3), (4.5, 5.3))):
        sandbags(m, (a[0], a[1]), (b[0], b[1]), 0, False)
    # porch
    m.box((0, 2.95, 7.1), (4.6, 0.18, 2.3), "concrete", 0.04)
    for x in (-2.1, 2.1):
        m.box((x, 1.45, 8.05), (0.24, 2.9, 0.24), "concrete", 0.03, solid=True)
    step(m, 0, z1 + 0.25, 3.0)
    step(m, -4.0, z0 - 0.25, 2.0, 180)
    step(m, x0 - 0.25, 2.5, 2.0, -90)
    plate(m, "hq", (0, 3.3, z1 + 0.19), width=3.0)
    m.wall_lamp((-1.3, 2.6, z1 + 0.15), light=True)
    m.wall_lamp((x0 - 0.15, 2.6, 4.0), -90)
    for x in (x0 + 0.5, x1 - 0.5):
        m.downpipe(x, z1 + 0.2, roof)
        m.downpipe(x, z0 - 0.35, roof)
    for x, y in ((-7.0, 3.95), (7.5, 0.6), (8.5, 3.95)):
        aircon(m, (x, y, z0 - 0.16), 180)
    # ---- furnishing
    with m.inside():
        # lobby
        table(m, (-2.6, 0.12, 1.5), 1.6, 0.8, 90)
        chair(m, (-3.4, 0.12, 1.5), 90)
        computer(m, (-2.6, 0.88, 1.2), 90)
        wall_map(m, (4.4, 1.7, -2.2), -90, kind="map")
        m.sign((-4.4, 1.7, -2.6), 0.6, 0.84, RECTS["poster"], 90)
        bench(m, (2.6, 0.12, 5.4), 2.6)
        extinguisher(m, (4.25, 0.12, 4.2))
        # east: watch room with the camera console
        for z in (-3.0, -1.0, 1.0):
            table(m, (10.3, 0.12, z), 1.7, 0.8, 90, mat="metal_green")
            computer(m, (10.35, 0.88, z - 0.3), -90)
            computer(m, (10.35, 0.88, z + 0.35), -90)
            chair(m, (9.3, 0.12, z), 90)
        for k in range(6):
            x, y = 9.0 + (k % 3) * 0.55 - 2.5, 1.5 + (k // 3) * 0.45
            m.box((x, y, -5.8), (0.5, 0.4, 0.08), "black", 0.01)
            m.quad((x - 0.22, y - 0.17, -5.75), (x + 0.22, y - 0.17, -5.75), (x + 0.22, y + 0.17, -5.75), (x - 0.22, y + 0.17, -5.75), "screen")
        m.use("Job_cameras", (10.2, 1.1, -1.0), (1.0, 1.2, 1.6), "Cut the camera feed")
        cabinet(m, (5.0, 0.12, -5.4))
        cabinet(m, (5.5, 0.12, -5.4))
        lockers(m, (7.5, 0.12, 5.6), 5, 180)
        # west: offices
        for x, z in ((-8.5, -3.0), (-8.5, 0.5)):
            table(m, (x, 0.12, z), 1.8, 0.9)
            chair(m, (x, 0.12, z + 0.8), 180)
            papers(m, (x, 0.88, z), 5)
            computer(m, (x + 0.5, 0.88, z - 0.15), 0, False)
        shelves(m, (-8.0, 0.12, -5.5), 3.0)
        cabinet(m, (-10.6, 0.12, -1.3), 90)
        cabinet(m, (-10.6, 0.12, -0.8), 90)
        # upstairs: commander (west) with the safe, map room, records
        table(m, (-8.0, mid, -0.5), 2.0, 1.0, 90)
        chair(m, (-9.1, mid, -0.5), 90)
        chair(m, (-6.8, mid, 0.1), -90)
        papers(m, (-8.0, mid + 0.76, -0.2), 4, 0.3)
        radio(m, (-8.0, mid + 0.76, -1.25), 90)
        safe(m, (-10.4, mid, -4.6), 90)
        m.marker("Secret_1", (-10.35, mid + 0.55, -4.6), 90)
        shelves(m, (-7.0, mid, -5.5), 2.6)
        wall_map(m, (-10.8, mid + 1.7, 0.0), 90, kind="plan")
        lockers(m, (-6.0, mid, 5.55), 4, 180)
        table(m, (0, mid, 1.2), 3.6, 1.7)
        m.quad((-1.6, mid + 0.765, 1.9), (1.6, mid + 0.765, 1.9), (1.6, mid + 0.765, 0.5), (-1.6, mid + 0.765, 0.5), "signs", RECTS["map"])
        for x in (-1.1, 0.2, 1.3):
            chair(m, (x, mid, 2.5), 180)
        for x in (-0.6, 0.9):
            chair(m, (x, mid, -0.1))
        wall_map(m, (4.4, mid + 1.7, -1.5), -90, 2.6, 1.6)
        wall_map(m, (-4.4, mid + 1.7, -1.0), 90, 2.0, 1.3, "plan")
        for x in (5.3, 5.85, 6.4, 6.95):
            cabinet(m, (x, mid, -5.45))
        table(m, (6.6, mid, 0.3), 1.6, 0.85, 90)
        chair(m, (5.7, mid, 0.3), 90)
        computer(m, (6.65, mid + 0.76, 0.0), -90)
        papers(m, (6.6, mid + 0.76, 0.8), 3, 0.2)
        shelves(m, (7.2, mid, 5.45), 3.0, 180)
        for x in (-7.8, 0.0, 7.0):
            m.ceiling_lamp(x, mid - 0.2, 0.0, 1.5, 8.0)
        for x in (-7.8, 0.0, 7.5):
            m.ceiling_lamp(x, roof - 0.15, 0.0, 1.4, 7.5)
        m.marker("Patrol_hq_1", (0, 0.12, 4))
        m.marker("Patrol_hq_2", (-7, 0.12, 2.5))
        m.marker("Patrol_hq_3", (-3.9, mid, 2.0))
        m.marker("Patrol_hq_4", (6.0, mid, 2.5))
        m.marker("Patrol_hq_5", (7.0, 0.12, 2.5))
        m.marker("Cover_hq_in", (-4.0, mid, -3.0))
    m.marker("Post_hq_door", (1.6, 0.1, 9.0))


# ---------------------------------------------------------------- barracks
def barracks(m, sign_name):
    x0, x1, z0, z1 = -10.0, 10.0, -4.0, 4.0
    plinth(m, x0, x1, z0, z1, "planks")
    house(m, x0, x1, z0, z1, 2.9, "brick", base=0.12,
          south=[win(2.0), door(5.0), win(8.0), win(12.0), door(15.0), win(18.0)],
          east=[door(4.0)], north=[win(2.0), win(6.0), win(10.0), win(14.0), win(18.0)], west=[win(4.0)])
    m.gable_roof(x0, x1, z0, z1, 3.04, 1.7)
    for x in (-9.0, -4.0, 1.0, 6.0, 9.7):
        for z, d in ((z1 + 0.18, 1), (z0 - 0.18, -1)):
            m.box((x, 1.5, z), (0.32, 2.8, 0.14), "brick", 0.02)
    for x in (-5.0, 5.0):
        step(m, x, z1 + 0.25)
        m.wall_lamp((x + 1.0, 2.55, z1 + 0.13))
        m.box((x, 2.62, z1 + 0.55), (2.1, 0.06, 0.95), "roof", 0.01)
        for s in (-0.95, 0.95):
            m.tube([(x + s, 2.25, z1 + 0.14), (x + s, 2.6, z1 + 0.95)], 0.02, "metal_dark", 5)
    step(m, x1 + 0.25, 0.0, 2.0, 90)
    plate(m, sign_name, (0, 2.45, z1 + 0.19), width=1.8)
    for x in (x0 + 0.3, x1 - 0.3):
        m.downpipe(x, z1 + 0.2, 2.9)
        m.downpipe(x, z0 - 0.33, 2.9)
    m.prop("barrel_green", (-10.6, 0, 3.4), 0)
    m.prop("bin", (8.6, 0, 4.6), 20)
    with m.inside():
        for x in (-8.6, -6.2, -1.4, 1.0, 3.4, 8.4):
            bunk(m, (x, 0.12, -3.3))
        for x in (-8.4, 8.4):
            bunk(m, (x, 0.12, 3.3), 180)
        lockers(m, (-3.8, 0.12, -3.55), 5)
        lockers(m, (5.9, 0.12, -3.55), 5)
        lockers(m, (-1.6, 0.12, 3.55), 6, 180)
        table(m, (0.8, 0.12, 0.6), 2.2, 0.9)
        bench(m, (0.8, 0.12, 1.4), 2.0)
        bench(m, (0.8, 0.12, -0.2), 2.0)
        mug(m, (0.3, 0.88, 0.5))
        mug(m, (1.4, 0.88, 0.75))
        radio(m, (1.5, 0.88, 0.45), 200)
        papers(m, (0.5, 0.88, 0.7), 3, 0.25)
        for x in (-7.0, 6.0):
            m.prop("crate", (x, 0.12, -1.9), 8)
        m.sign((-9.85, 1.6, -1.6), 0.6, 0.84, RECTS["poster"], 90)
        m.sign((9.85, 1.6, 2.2), 1.2, 0.77, RECTS["map"], -90)
        for x in (-5.0, 5.0):
            m.ceiling_lamp(x, 3.0, 0.0, 1.3, 7.0)
        for x in (-6.0, -2.0, 2.0, 6.0):
            m.beam((x, 3.02, z0), (x, 3.02, z1), 0.12, 0.14, "wood")
        m.marker("Patrol_%s_1" % sign_name, (-7.0, 0.12, 0.2))
        m.marker("Patrol_%s_2" % sign_name, (6.5, 0.12, 0.2))
        for i, (x, z) in enumerate(((-6.5, 0.8), (-3.0, -1.2), (3.5, -1.2), (7.0, 0.8))):
            m.marker("Guard_%s_%d" % (sign_name, i + 1), (x, 0.12, z))


# ---------------------------------------------------------------- armoury
def armoury(m):
    x0, x1, z0, z1 = -5.0, 5.0, -4.0, 4.0
    plinth(m, x0, x1, z0, z1)
    slit = lambda u: (u, 0.9, 1.9, 2.25, "bars")
    house(m, x0, x1, z0, z1, 3.1, "concrete", base=0.12, thick=0.4, inner="concrete",
          south=[slit(2.0), door(5.0, "door_steel"), slit(8.0)], east=[slit(4.0)], west=[door(4.0, "door_steel")], north=[slit(2.5), slit(7.5)])
    m.slab(x0 - 0.45, x1 + 0.45, z0 - 0.45, z1 + 0.45, 3.56, "roof_flat", 0.34, "concrete")
    for x in (-3.0, 3.0):
        m.box((x, 3.75, 0), (0.8, 0.38, 0.8), "corrugated", 0.05)
    plate(m, "armoury", (0, 2.75, z1 + 0.22))
    plate(m, "danger", (2.9, 1.5, z1 + 0.22), width=0.9)
    step(m, 0, z1 + 0.35)
    step(m, x0 - 0.35, 0, 2.0, -90)
    m.wall_lamp((-1.3, 2.5, z1 + 0.2))
    sandbags(m, (1.7, 5.6), (4.8, 5.6), 6)
    sandbags(m, (-4.8, 5.6), (-1.7, 5.6), 6)
    with m.inside():
        for x in (-3.6, -2.0):
            rifle_rack(m, (x, 0.12, -3.5))
        rifle_rack(m, (4.45, 0.12, -1.4), -90)
        shelves(m, (2.4, 0.12, -3.45), 3.2, load="ammo")
        shelves(m, (4.4, 0.12, 1.9), 2.4, -90, "ammo")
        crates(m, (-3.6, 0.12, 2.7), 0, ((0, 0, 0), (0, 1, 0), (1.15, 0, 0.1), (0.55, 2, 0)))
        crates(m, (2.0, 0.12, 2.9), 10)
        table(m, (0.4, 0.12, -0.2), 1.9, 1.0)
        m.prop("crate", (0.0, 0.88, -0.2), 4, 0.6)
        papers(m, (1.0, 0.88, -0.1), 2, 0.15)
        m.marker("Secret_2", (0.95, 0.95, -0.35))
        for x in (-2.5, 2.5):
            m.ceiling_lamp(x, 3.2, 0.0, 1.4, 7.0)
        m.marker("Patrol_armoury_1", (-2.0, 0.12, 1.0))
    m.marker("Post_armoury_door", (1.2, 0.1, 6.8))


# ---------------------------------------------------------------- signals hut
def comms(m):
    x0, x1, z0, z1 = -4.0, 4.0, -3.0, 3.0
    plinth(m, x0, x1, z0, z1, "planks")
    house(m, x0, x1, z0, z1, 2.7, "corrugated", base=0.12, inner="planks", thick=0.18,
          south=[win(1.8), door(4.0), win(6.2)], east=[win(3.0)], west=[door(3.0)], north=[win(2.0), win(6.0)])
    m.gable_roof(x0, x1, z0, z1, 2.84, 1.0)
    plate(m, "comms", (0, 2.6, z1 + 0.15), width=1.2)
    step(m, 0, z1 + 0.25)
    step(m, x0 - 0.25, 0, 1.8, -90)
    m.wall_lamp((-1.1, 2.3, z1 + 0.09))
    # the antenna mast beside the hut
    mx, mz = 5.6, -1.5
    top = 15.0
    for k in range(3):
        a = math.tau * k / 3
        foot = (mx + math.cos(a) * 0.55, 0, mz + math.sin(a) * 0.55)
        head = (mx + math.cos(a) * 0.14, top, mz + math.sin(a) * 0.14)
        m.tube([foot, head], 0.035, "steel", 6)
    y = 0.4
    while y < top - 0.8:
        r = 0.55 - 0.41 * y / top
        pts = [(mx + math.cos(math.tau * k / 3) * r, y, mz + math.sin(math.tau * k / 3) * r) for k in range(4)]
        m.tube(pts, 0.012, "steel", 4, False)
        for k in range(3):
            m.tube([pts[k], (pts[k + 1][0], y + 0.8, pts[k + 1][2])], 0.01, "steel", 4, False)
        y += 0.8
    for h, w in ((15.0, 1.6), (14.0, 1.2), (12.6, 0.9)):
        m.tube([(mx - w / 2, h, mz), (mx + w / 2, h, mz)], 0.02, "steel", 5)
    m.box((mx, top + 0.3, mz), (0.1, 0.1, 0.1), "red_glow", 0.03)
    for dx, dz in ((3.5, 2.5), (-1.0, -5.0), (5.0, -3.5)):
        m.tube([(mx, 11.0, mz), (mx + dx, 0.05, mz + dz)], 0.006, "black", 3, False)
    m.tube([(mx, 3.0, mz), (4.1, 2.7, -1.0)], 0.012, "black", 4, False)
    m.solid((mx, 1.0, mz), (0.9, 2.0, 0.9))
    with m.inside():
        for x in (-2.2, 0.0, 2.2):
            table(m, (x, 0.12, -2.45), 1.9, 0.8)
            chair(m, (x, 0.12, -1.6), 180)
        radio(m, (-2.6, 0.88, -2.55))
        radio(m, (-1.9, 0.88, -2.55))
        radio(m, (-2.2, 1.16, -2.6))
        computer(m, (0.2, 0.88, -2.55))
        radio(m, (2.5, 0.88, -2.55))
        papers(m, (1.8, 0.88, -2.3), 4, 0.25)
        m.marker("Secret_3", (1.75, 0.95, -2.3))
        shelves(m, (-3.65, 0.12, 1.9), 1.6, 90)
        cabinet(m, (3.6, 0.12, 2.4), -90)
        m.sign((3.85, 1.6, -1.2), 1.0, 0.65, RECTS["plan"], -90)
        m.ceiling_lamp(0, 2.82, -0.5, 1.2, 6.0)
        m.marker("Patrol_comms_1", (0.0, 0.12, 0.5))


# ---------------------------------------------------------------- radar station
def radar(m):
    x0, x1, z0, z1 = -5.0, 5.0, -4.0, 4.0
    plinth(m, x0, x1, z0, z1)
    house(m, x0, x1, z0, z1, 3.2, "concrete", base=0.12, thick=0.3,
          south=[win(2.0, 2.0), door(5.0, "door_steel"), win(8.0, 2.0)], west=[door(4.0, "door_steel")],
          north=[win(5.0, 2.0)], east=[win(4.0)])
    m.slab(x0 - 0.35, x1 + 0.35, z0 - 0.35, z1 + 0.35, 3.62, "roof_flat", 0.3)
    for x, z in ((-3, -2), (-1.3, -2), (2.5, 1.5)):
        m.box((x, 4.0, z), (1.3, 0.75, 1.0), "corrugated", 0.06)
    m.tube([(3.2, 3.62, -2.5), (3.2, 6.5, -2.5)], 0.04, "steel", 6)
    plate(m, "radar", (0, 2.85, z1 + 0.18), width=1.7)
    step(m, 0, z1 + 0.25)
    step(m, x0 - 0.25, 0, 2.0, -90)
    m.wall_lamp((1.2, 2.55, z1 + 0.15))
    m.wall_lamp((x0 - 0.15, 2.55, 1.2), -90)
    aircon(m, (-3.4, 0.5, z1 + 0.16))
    with m.inside():
        for x in (-3.2, -1.4, 0.4):
            table(m, (x, 0.12, -3.3), 1.7, 0.9, mat="metal_green")
            computer(m, (x, 0.88, -3.45))
            chair(m, (x, 0.12, -2.4), 180)
        for x in (2.6, 3.4, 4.2):
            m.box((x, 1.12, -3.45), (0.72, 2.0, 0.7), "beige", 0.02)
            for y in (0.6, 0.95, 1.3, 1.65):
                m.box((x, y, -3.08), (0.6, 0.26, 0.03), "metal_dark", 0.008)
                for k in range(4):
                    m.box((x - 0.2 + k * 0.1, y, -3.06), (0.03, 0.03, 0.015), m.rng.choice(["red_glow", "black", "lamp_glow"]))
        m.solid((3.4, 1.12, -3.45), (2.4, 2.0, 0.7))
        table(m, (2.4, 0.12, 0.6), 1.5, 1.5)
        m.cyl((2.4, 0.88, 0.6), 0.55, 0.06, "metal_dark", 24)
        m.cyl((2.4, 0.941, 0.6), 0.48, 0.005, "screen", 24)
        shelves(m, (-4.6, 0.12, 2.6), 2.0, 90)
        cabinet(m, (4.6, 0.12, 2.8), -90)
        cabinet(m, (4.6, 0.12, 2.3), -90)
        papers(m, (-1.4, 0.88, -3.05), 3, 0.25)
        m.marker("Secret_4", (-2.3, 0.95, -3.1))
        m.use("Job_radar", (-1.4, 1.1, -3.2), (1.6, 1.0, 0.9), "Shut down the radar")
        for x in (-2.5, 2.5):
            m.ceiling_lamp(x, 3.32, 0.0, 1.3, 7.0)
        m.marker("Patrol_radar_1", (-1.0, 0.12, 0.8))
    m.marker("Post_radar_door", (-6.6, 0.1, 0.8))


def radar_tower(m):
    """Four legs, cross bracing and a deck for the dish 8 m up."""
    for x in (-1, 1):
        for z in (-1, 1):
            m.box((x * 2.1, 0.2, z * 2.1), (0.8, 0.4, 0.8), "concrete", 0.05)
            m.beam((x * 2.1, 0.3, z * 2.1), (x * 1.2, 8.0, z * 1.2), 0.18, 0.18, "metal_dark")
    m.solid((0, 4.0, 0), (3.4, 8.0, 3.4))
    for k in range(3):
        y0, y1 = 0.6 + k * 2.45, 0.6 + (k + 1) * 2.45
        r0, r1 = 2.1 - 0.9 * y0 / 8, 2.1 - 0.9 * y1 / 8
        c0 = [(-r0, y0, r0), (r0, y0, r0), (r0, y0, -r0), (-r0, y0, -r0)]
        c1 = [(-r1, y1, r1), (r1, y1, r1), (r1, y1, -r1), (-r1, y1, -r1)]
        for i in range(4):
            j = (i + 1) % 4
            m.tube([c0[i], c1[j]], 0.035, "steel", 5, False)
            m.tube([c0[j], c1[i]], 0.035, "steel", 5, False)
            m.tube([c1[i], c1[j]], 0.05, "steel", 5, False)
    m.box((0, 8.05, 0), (3.2, 0.16, 3.2), "metal_dark", 0.03)
    for a, b in (((-1.6, -1.6), (1.6, -1.6)), ((1.6, -1.6), (1.6, 1.6)), ((1.6, 1.6), (-1.6, 1.6)), ((-1.6, 1.6), (-1.6, -1.6))):
        for y in (8.6, 9.05):
            m.tube([(a[0], y, a[1]), (b[0], y, b[1])], 0.025, "paint_yellow", 5)
        for t in (0.0, 0.5):
            m.cyl((a[0] + (b[0] - a[0]) * t, 8.1, a[1] + (b[1] - a[1]) * t), 0.025, 0.95, "paint_yellow", 5)
    m.cyl((0, 8.1, 0), 0.45, 0.9, "metal_green", 14)


def radar_dish(m):
    """The part that turns; its origin is the top of the tower's post."""
    m.cyl((0, 0, 0), 0.55, 0.3, "metal_dark", 16)
    for x in (-0.55, 0.55):
        m.beam((x * 0.6, 0.25, 0), (x, 1.9, 0.1), 0.14, 0.2, "metal_green")
    with m.at((0, 1.95, 0.35), 0, -12):
        rows = []
        for j in range(9):
            y = -1.25 + 2.5 * j / 8
            row = []
            for i in range(25):
                x = -2.6 + 5.2 * i / 24
                row.append((x, y * (1.0 - 0.28 * (x / 2.6) ** 2), (x / 2.6) ** 2 * 0.75 + (y / 1.25) ** 2 * 0.4))
            rows.append(row)
        m.grid(rows, "paint_white", smooth=True, flip=True)
        m.grid([[(x, y, z - 0.03) for x, y, z in row] for row in rows], "metal_green", smooth=True)
        for row in (rows[0], rows[4], rows[8]):
            m.tube(row, 0.04, "steel", 6)
        for i in range(0, 25, 4):
            m.tube([(r[i][0], r[i][1], r[i][2] - 0.08) for r in rows], 0.035, "steel", 5)
        for p in (rows[0][4], rows[0][20], (0, 1.25, 0.4)):
            m.tube([p, (0, 0, 1.75)], 0.025, "steel", 5)
        m.box((0, 0, 1.8), (0.34, 0.24, 0.3), "paint_red", 0.06)
        m.box((0, 0, -0.3), (0.7, 0.55, 0.45), "metal_green", 0.06)


# ---------------------------------------------------------------- power house
def power(m):
    x0, x1, z0, z1 = -4.5, 4.5, -3.8, 3.8
    plinth(m, x0, x1, z0, z1)
    house(m, x0, x1, z0, z1, 3.4, "brick", base=0.12, inner="concrete",
          south=[win(1.8), door(4.5, "door_steel"), win(7.4)], west=[door(3.8, "door_steel")], north=[win(2.0), win(7.0)], east=[])
    m.gable_roof(x0, x1, z0, z1, 3.54, 1.2)
    plate(m, "power", (0, 2.9, z1 + 0.16))
    plate(m, "danger", (-1.75, 1.6, z1 + 0.16), width=0.8)
    step(m, 0, z1 + 0.25)
    step(m, x0 - 0.25, 0, 2.0, -90)
    m.wall_lamp((1.3, 2.6, z1 + 0.13))
    # exhaust, transformer behind a little fence, cables to the nearest pole
    m.tube([(3.0, 1.6, 0.0), (4.9, 1.6, 0.0), (5.0, 1.75, 0.0), (5.0, 5.8, 0.0)], 0.14, "rust", 10)
    m.cyl((5.0, 5.8, 0), 0.2, 0.1, "metal_dark", 10)
    m.box((5.9, 0.9, -2.2), (1.3, 1.6, 1.2), "metal_green", 0.06, solid=True)
    for k in range(8):
        m.box((6.6, 0.9, -2.65 + k * 0.13), (0.1, 1.2, 0.04), "metal_dark")
    for k in range(3):
        m.cyl((5.5 + k * 0.4, 1.7, -2.2), 0.06, 0.32, "brick", 8)
    m.prop("barrel_red", (5.3, 0, 2.3), 0)
    with m.inside():
        # the big set: engine, alternator, radiator on a steel frame
        for z in (-0.55, 0.55):
            m.box((0.6, 0.28, z), (4.4, 0.2, 0.14), "rust", 0.02)
        m.box((0.0, 0.85, 0), (1.9, 0.9, 0.85), "paint_yellow", 0.08)
        for k in range(6):
            m.cyl((-0.75 + k * 0.3, 1.3, 0), 0.11, 0.24, "metal_dark", 10)
            m.tube([(-0.75 + k * 0.3, 1.45, 0), (-0.75 + k * 0.3, 1.65, -0.3), (-0.75 + k * 0.3, 1.6, -0.45)], 0.05, "rust", 7)
        m.tube([(-0.9, 1.6, -0.45), (1.0, 1.6, -0.45), (1.6, 1.6, 0.0), (3.0, 1.6, 0.0)], 0.1, "rust", 9)
        m.tube([(1.0, 0.85, 0), (2.3, 0.85, 0)], 0.48, "paint_olive", 18)
        for x in (1.1, 1.35, 2.0, 2.2):
            m.tube([(x, 0.85, 0), (x + 0.06, 0.85, 0)], 0.52, "metal_dark", 18)
        m.box((-1.45, 1.0, 0), (0.28, 1.25, 1.05), "metal_dark", 0.04)
        for k in range(9):
            m.box((-1.62, 1.0, -0.42 + k * 0.105), (0.03, 1.0, 0.03), "black")
        m.solid((0.6, 0.9, 0), (4.4, 1.6, 1.15))
        m.marker("Job_spot_generator", (-0.3, 0.12, 1.4))
        m.use("Job_generator", (0.2, 1.1, 0.75), (2.4, 1.2, 0.5), "Stop the generator")
        for x in (-3.4, -2.3, -1.2):
            m.box((x, 1.3, -3.55), (0.95, 1.9, 0.26), "beige", 0.02)
            for y in (1.95, 1.6):
                for k in (-0.25, 0.05, 0.3):
                    m.cyl((x + k, y, -3.42), 0.001, 0.001, "black", 4)
                    m.box((x + k, y, -3.41), (0.14, 0.14, 0.04), "black", 0.02)
            m.box((x, 1.0, -3.4), (0.3, 0.3, 0.03), "red_glow" if x > -2 else "metal_dark", 0.01)
        m.solid((-2.3, 1.3, -3.55), (3.2, 2.0, 0.3))
        for x, z in ((3.7, 2.9), (3.0, 3.0)):
            m.prop("barrel_green", (x, 0.12, z), 0)
        m.prop("generator", (-3.4, 0.12, 2.6), 30)
        for x in (-3.9, -3.5):
            jerrycan(m, (x, 0.12, -1.8), 90, "paint_red")
        extinguisher(m, (-4.2, 0.12, 1.4))
        table(m, (3.6, 0.12, -2.9), 1.3, 0.7, mat="metal_green")
        for k in range(5):
            m.box((3.2 + k * 0.2, 0.79, -2.9 + (k % 2) * 0.1), (0.04, 0.03, 0.3), "steel", 0.008)
        m.ceiling_lamp(-2.0, 3.55, 1.2, 1.3, 7.0)
        m.ceiling_lamp(2.0, 3.55, -1.2, 1.3, 7.0)
        m.marker("Patrol_power_1", (-2.6, 0.12, 1.0))
    m.marker("Post_power_door", (-1.4, 0.1, 5.6))


# ---------------------------------------------------------------- mess hall
def mess(m):
    x0, x1, z0, z1 = -8.0, 8.0, -5.0, 5.0
    plinth(m, x0, x1, z0, z1)
    house(m, x0, x1, z0, z1, 3.1, "plaster_cream", base=0.12,
          south=[win(2.0, 1.6), win(5.0, 1.6), door(8.0), win(11.0, 1.6), win(14.0, 1.6)],
          east=[win(2.5), door(7.0)], north=[win(2.5), win(6.0), door(13.0)], west=[win(3.0), win(7.0)])
    m.gable_roof(x0, x1, z0, z1, 3.24, 2.0, "roof_red", 0.6, "planks")
    for x in (-7.8, -2.0, 2.0, 7.8):
        m.box((x, 1.6, z1 + 0.18), (0.18, 3.0, 0.16), "wood", 0.02)
    plate(m, "mess", (0, 2.75, z1 + 0.16))
    step(m, 0, z1 + 0.25)
    step(m, x1 + 0.25, -2.0, 2.0, 90)
    step(m, -5.0, z0 - 0.25, 2.0, 180)
    m.wall_lamp((-1.3, 2.5, z1 + 0.13))
    m.tube([(-7.0, 2.6, -4.0), (-7.0, 6.0, -4.0)], 0.2, "rust", 10)
    m.cyl((-7.0, 6.0, -4.0), 0.3, 0.12, "metal_dark", 10)
    with m.inside():
        for x in (-2.6, 1.6, 5.4):
            for z in (-1.9, 1.9):
                table(m, (x, 0.12, z), 2.8, 0.85)
                bench(m, (x, 0.12, z - 0.7), 2.6)
                bench(m, (x, 0.12, z + 0.7), 2.6)
                for k in range(3):
                    px = x - 0.9 + k * 0.9 + m.rng.uniform(-0.15, 0.15)
                    m.cyl((px, 0.88, z + 0.15), 0.12, 0.015, "steel", 12)
                    mug(m, (px + 0.2, 0.88, z - 0.1))
        # kitchen along the west end
        m.box((-5.6, 0.62, -0.6), (0.7, 1.0, 5.4), "planks", 0.02, solid=True)
        m.box((-5.6, 1.14, -0.6), (0.85, 0.06, 5.5), "steel", 0.015)
        for z in (-2.6, -1.4, 0.4):
            m.cyl((-5.6, 1.17, z), 0.24, 0.3, "steel", 14)
            m.cyl((-5.6, 1.47, z), 0.25, 0.03, "metal_dark", 14)
        m.box((-7.3, 0.6, -3.7), (1.0, 0.96, 1.6), "metal_dark", 0.05, solid=True)
        shelves(m, (-7.55, 0.12, 1.4), 2.4, 90)
        crates(m, (-7.1, 0.12, 4.2), 0, ((0, 0, 0), (0.1, 1, 0)))
        table(m, (6.9, 0.12, -4.3), 1.6, 0.75)
        radio(m, (6.6, 0.88, -4.45))
        papers(m, (7.2, 0.88, -4.25), 3, 0.2)
        m.marker("Secret_8", (7.2, 0.95, -4.2))
        m.sign((7.85, 1.7, 0.4), 0.6, 0.84, RECTS["poster"], -90)
        for x in (-6.0, -0.6, 4.6):
            m.ceiling_lamp(x, 3.25, 0.0, 1.5, 8.0)
        for x in (-4.0, 0.0, 4.0):
            m.beam((x, 3.2, z0), (x, 3.2, z1), 0.14, 0.18, "wood")
        m.marker("Patrol_mess_1", (-0.4, 0.12, 0.0))
        m.marker("Patrol_mess_2", (6.4, 0.12, 0.0))


# ---------------------------------------------------------------- hangar
def hangar(m):
    """A tin vehicle hall, 20 wide and 17 deep, open to +z between half open sliding doors."""
    half, back, front = 10.0, -8.5, 8.5
    m.box((0, 0.025, 0), (20.6, 0.05, 17.4), "floor")
    spring, rise = 4.4, 2.8
    arc = [(-half * math.cos(math.pi * i / 24), spring + rise * math.sin(math.pi * i / 24)) for i in range(25)]
    for i in range(24):
        (xa, ya), (xb, yb) = arc[i], arc[i + 1]
        for k in range(6):
            za, zb = back + (front - back) * k / 6, back + (front - back) * (k + 1) / 6
            m.face([(xa, ya, zb), (xb, yb, zb), (xb, yb, za), (xa, ya, za)], "corrugated",
                   [(zb, i * 0.85), (zb, (i + 1) * 0.85), (za, (i + 1) * 0.85), (za, i * 0.85)])
            m.face([(xa, ya - 0.04, za), (xb, yb - 0.04, za), (xb, yb - 0.04, zb), (xa, ya - 0.04, zb)], "roof_under",
                   [(za, i * 0.85), (za, (i + 1) * 0.85), (zb, (i + 1) * 0.85), (zb, i * 0.85)])
    for i in range(0, 24, 4):
        (xa, ya), (xb, yb) = arc[i], arc[i + 4]
        m.solid(((xa + xb) / 2, (ya + yb) / 2, 0), (0.15, 0.15, front - back))
    for k in range(5):
        z = back + 0.12 + (front - back - 0.24) * k / 4
        m.tube([(x, y - 0.14, z) for x, y in arc], 0.08, "metal_dark", 6)
        m.tube([(-half, spring, z), (half, spring, z)], 0.06, "metal_dark", 6)
        for i in range(3, 24, 3):
            m.tube([(arc[i][0], spring, z), (arc[i][0], arc[i][1] - 0.14, z)], 0.035, "metal_dark", 4, False)
        for x in (-half + 0.18, half - 0.18):
            m.box((x, spring / 2, z), (0.22, spring, 0.18), "metal_dark", 0.02)
    m.wall((-half, back), (-half, front), spring, "corrugated", "corrugated", 0, 0.14,
           [(u, 1.8, 2.4, 3.5, "window") for u in (3.0, 8.5, 14.0)])
    m.wall((half, front), (half, back), spring, "corrugated", "corrugated", 0, 0.14,
           [(u, 1.8, 2.4, 3.5, "window") for u in (3.0, 14.0)] + [door(8.5, "door_steel")])
    m.wall((half, back), (-half, back), spring, "corrugated", "corrugated", 0, 0.14, [door(3.0, "door_steel"), door(17.0, "door_steel")])
    for z, turn in ((back, -1), (front - 0.05, 1)):
        for i in range(24):
            pts = [(arc[i][0], spring, z), (arc[i + 1][0], spring, z), (arc[i + 1][0], arc[i + 1][1], z), (arc[i][0], arc[i][1], z)]
            m.face(pts if turn > 0 else pts[::-1], "corrugated")
            m.face(pts[::-1] if turn > 0 else pts, "roof_under")
    # the sliding doors, pushed aside
    m.tube([(-half - 0.4, spring, front + 0.18), (half + 0.4, spring, front + 0.18)], 0.09, "metal_dark", 8)
    for x in (-7.6, 7.6):
        m.box((x, 2.2, front + 0.18), (4.8, 4.35, 0.12), "metal_green", 0.02, solid=True)
        for k in range(7):
            m.box((x - 2.1 + k * 0.7, 2.2, front + 0.26), (0.09, 4.2, 0.05), "metal_green", 0.008)
        for y in (0.5, 2.2, 4.0):
            m.box((x, y, front + 0.27), (4.7, 0.11, 0.05), "rust", 0.008)
        m.sign((x, 1.25, front + 0.31), 4.0, 0.22, RECTS["hazard"], board=False)
    plate(m, "hangar", (0, 5.4, front + 0.02), width=3.4)
    m.wall_lamp((-4.0, 4.75, front + 0.02), light=True, energy=2.4, reach=13.0)
    with m.inside():
        # work bench, tool chest, engine on a stand, spares
        for x in (-3.8, -0.8):
            table(m, (x, 0.03, back + 0.75), 3.0, 0.9, mat="metal_green", h=0.92)
        for k in range(16):
            x = -5.1 + k * 0.4
            m.box((x, 0.97, back + 0.6 + (k % 3) * 0.14), (0.07, 0.05, 0.3 + (k % 2) * 0.1), m.rng.choice(["steel", "rust", "paint_red"]), 0.01)
        m.box((-3.4, 1.75, back + 0.12), (3.4, 1.1, 0.06), "planks", 0.01)
        for k in range(14):
            x = -4.9 + k * 0.23
            m.box((x, 1.7 + (k % 3) * 0.08, back + 0.17), (0.045, 0.35 + (k % 4) * 0.08, 0.03), "steel", 0.008)
        papers(m, (-2.0, 0.95, back + 0.8), 3, 0.3)
        m.marker("Secret_5", (-2.0, 1.05, back + 0.85))
        m.box((1.4, 0.55, back + 0.7), (1.1, 1.0, 0.6), "paint_red", 0.05, solid=True)
        for y in (0.3, 0.5, 0.7, 0.9):
            m.box((1.4, y, back + 1.01), (0.9, 0.03, 0.03), "steel", 0.008)
        # engine stand
        with m.at((6.4, 0.03, -5.0), 30):
            for x in (-0.5, 0.5):
                m.box((x, 0.08, 0), (0.1, 0.12, 1.3), "paint_yellow", 0.02)
                m.box((x, 0.5, 0), (0.08, 0.8, 0.08), "paint_yellow", 0.02)
            m.box((0, 1.05, 0), (1.3, 0.55, 0.65), "metal_dark", 0.1)
            for k in range(4):
                m.cyl((-0.45 + k * 0.3, 1.32, 0), 0.12, 0.2, "steel", 10)
                m.tube([(-0.45 + k * 0.3, 1.2, 0.3), (-0.45 + k * 0.3, 1.0, 0.55)], 0.05, "rust", 7)
            m.solid((0, 0.7, 0), (1.4, 1.4, 0.9))
        for x, z, yaw in ((8.6, -7.4, 0), (8.7, -6.3, 20), (-8.8, 5.5, 0)):
            m.prop("tyre_stack", (x, 0.03, z), yaw)
        for x, z in ((-8.9, -3.0), (-8.9, -2.2), (8.9, 3.4), (8.3, 3.9)):
            m.prop("barrel_green", (x, 0.03, z), x * 40)
        crates(m, (-8.6, 0.03, 1.0), 90, kind="crate_wood")
        crates(m, (8.4, 0.03, -1.6), -90)
        shelves(m, (4.2, 0.03, back + 0.45), 2.8)
        for k in range(4):
            jerrycan(m, (-9.4, 0.03, -0.9 + k * 0.4), 90)
        for x, z in ((-4.0, -2.0), (4.0, -2.0), (0, 4.0)):
            m.ceiling_lamp(x, 6.1, z, 2.2, 11.0)
        m.marker("Patrol_hangar_1", (-6.0, 0.05, 4.0))
        m.marker("Patrol_hangar_2", (-5.0, 0.05, -5.0))
        m.marker("Patrol_hangar_3", (7.0, 0.05, -2.5))
        m.marker("Cover_hangar_1", (-7.5, 0.05, 1.0))
        m.marker("Cover_hangar_2", (7.2, 0.05, -1.6))
    m.marker("Post_hangar_door", (4.0, 0.05, 10.0))


# ---------------------------------------------------------------- fuel store
def fuel(m):
    """Two lying tanks in a low wall, a pump shed and red barrels."""
    m.box((0, 0.03, 0), (11.0, 0.06, 10.0), "floor")
    for a, b in (((-5.5, -5), (5.5, -5)), ((5.5, -5), (5.5, 5)), ((-5.5, 5), (-5.5, -5)), ((-5.5, 5), (-1.2, 5)), ((1.2, 5), (5.5, 5))):
        length, yaw, _ = along(a, b)
        with m.at((a[0], 0, a[1]), yaw):
            m.box((length / 2, 0.35, 0), (length, 0.7, 0.25), "concrete", 0.04, solid=True)
    for x in (-2.9, 0.3):
        for z in (-2.9, 1.5):
            m.box((x, 0.45, z), (2.3, 0.9, 0.35), "concrete", 0.04)
        m.tube([(x, 1.85, -3.9), (x, 1.85, -3.75), (x, 1.85, 2.35), (x, 1.85, 2.5)], [0.6, 1.1, 1.1, 0.6], "paint_sand", 24)
        for z in (-2.9, -0.7, 1.5):
            m.tube([(x, 1.85, z - 0.04), (x, 1.85, z + 0.04)], 1.125, "metal_dark", 24, False)
        m.cyl((x, 2.9, -0.7), 0.25, 0.2, "metal_dark", 12)
        m.tube([(x, 0.85, 2.3), (x, 0.3, 2.7), (x, 0.3, 3.4)], 0.07, "rust", 8)
        m.solid((x, 1.6, -0.7), (2.2, 2.6, 6.4))
    m.tube([(-2.9, 0.3, 3.4), (3.6, 0.3, 3.4)], 0.07, "rust", 8)
    for x in (-2.9, 0.3):
        with m.at((x, 0.3, 3.2)):
            m.tube([(0.22 * math.cos(k * math.tau / 10), 0.28, 0.22 * math.sin(k * math.tau / 10)) for k in range(11)], 0.022, "paint_red", 6, False)
            m.cyl((0, 0, 0), 0.02, 0.28, "metal_dark", 6)
    m.box((3.9, 0.6, 3.2), (0.9, 1.2, 0.6), "paint_red", 0.08, solid=True)
    m.tube([(3.9, 1.0, 3.5), (4.3, 0.5, 4.0), (3.6, 0.08, 4.2), (3.0, 0.08, 4.0)], 0.025, "black", 6)
    plate(m, "nosmoking", (-3.4, 0.45, 5.15), width=1.1)
    plate(m, "fuel", (3.4, 0.45, 5.15), width=1.5)
    for x, z in ((4.6, -4.2), (4.0, -4.3), (4.6, -3.5), (3.2, -1.0), (4.7, 0.9)):
        m.prop("barrel_red", (x, 0.06, z), x * 70)
    for k in range(3):
        jerrycan(m, (-5.0, 0.06, 3.0 + k * 0.45), 90, "paint_red")
    m.marker("Cover_fuel_1", (-4.8, 0.05, 2.0))


# ---------------------------------------------------------------- guard house
def guard_house(m):
    x0, x1, z0, z1 = -2.0, 2.0, -1.7, 1.7
    plinth(m, x0, x1, z0, z1, "planks")
    house(m, x0, x1, z0, z1, 2.6, "plaster_green", base=0.12, thick=0.2,
          south=[win(2.0, 2.2, 0.95, 2.1)], east=[door(1.7)], north=[win(2.0, 1.2)], west=[win(1.7)])
    m.slab(x0 - 0.6, x1 + 0.6, z0 - 0.6, z1 + 0.6, 2.9, "roof_flat", 0.18)
    m.box((0, 3.02, 0), (4.0, 0.12, 3.2), "roof", 0.03)
    plate(m, "guard", (0, 2.45, z1 + 0.13), width=1.2)
    step(m, x1 + 0.25, 0, 1.8, 90)
    m.wall_lamp((x1 + 0.1, 2.45, 1.1), 90, 2.2, 10.0, True)
    with m.inside():
        table(m, (-0.3, 0.12, 1.15), 2.0, 0.65)
        chair(m, (-0.5, 0.12, 0.35))
        computer(m, (0.3, 0.88, 1.2), 180)
        mug(m, (-0.6, 0.88, 1.1))
        papers(m, (-0.9, 0.88, 1.15), 2, 0.12)
        lockers(m, (-1.2, 0.12, -1.35), 3)
        m.sign((-1.85, 1.6, 0.0), 0.9, 0.58, RECTS["plan"], 90)
        m.ceiling_lamp(0, 2.7, 0, 0.9, 4.5)
        m.marker("Post_guardhouse", (0.6, 0.12, -0.2))
