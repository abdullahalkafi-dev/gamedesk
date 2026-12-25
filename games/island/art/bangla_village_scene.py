"""Composes zones/bangla/bangla.tscn from the layout."""
import math, random

import bangla_tscn as T
import bangla_layout as L

FLOOR = 0.45
#            width, depth, where the door is, and the clear places on the back wall for the calendar and a poster
ROOMS = {"house_a": (6.4, 4.4, 0.0, -1.3, 2.3), "house_b": (6.0, 4.2, -0.6, -1.25, 2.15), "house_c": (6.6, 4.6, 0.5, -1.35, 2.35),
         "house_brick": (7.2, 5.0, 0.0, -2.75, 2.75), "house_pucca": (8.0, 6.0, -1.6, -3.3, 3.3)}
# how much ground a building takes, to keep trees off it
FOOTPRINT = {"house_a": 5.6, "house_b": 5.4, "house_c": 5.8, "house_d": 4.8, "house_e": 4.6, "house_f": 5.0, "house_g": 4.6, "kitchen": 3.0,
             "mosque": 9.0, "school": 10.5, "house_brick": 6.0, "house_pucca": 6.5, "tea_stall": 3.2}


class Village:
    def __init__(self):
        self.s = T.Scene("Bangla", title='"Bangladeshi village"')
        self.rng = random.Random(9)
        self.taken = []  # (x, z, radius)

    def put(self, model, x, z, yaw=0.0, parent="Buildings", **kw):
        self.taken.append((x, z, FOOTPRINT.get(model, 0.8)))
        self.s.place(model, x, z, yaw, parent, **kw)

    def prop(self, model, x, z, yaw=None, far=60.0, **kw):
        self.put(model, x, z, self.rng.uniform(0, 360) if yaw is None else yaw, "Near/Props", far=far, **kw)

    def local(self, x, z, yaw, lx, lz):
        a = math.radians(yaw)
        return x + lx * math.cos(a) + lz * math.sin(a), z - lx * math.sin(a) + lz * math.cos(a)

    def furnish(self, model, x, z, yaw, floor, variant):
        w, d, door, calendar_x, poster_x = ROOMS[model]
        hw, hd = w / 2, d / 2
        bed_x = -hw + 1.2 if variant % 2 == 0 else hw - 1.2
        other = -1 if bed_x > 0 else 1
        items = [("furn_bed" if variant % 2 else "furn_bed_b", bed_x, -hd + 0.85, 0 if bed_x < 0 else 180),
                 ("furn_alna", other * (hw - 0.75), -hd + 0.33, 0),
                 ("furn_almirah", other * 0.35, -hd + 0.4, 0),
                 ("furn_showcase", -hw + 0.36, 0.75, 90),
                 ("furn_table", hw - 0.45, 0.55, -90),
                 ("furn_trunk", bed_x, hd - 0.45, 180),
                 ("furn_mat", 0.0, 0.25, 8 * variant),
                 ("furn_calendar", calendar_x, -hd + 0.14, 0),
                 (f"furn_poster_{1 + variant % 3}", poster_x, -hd + 0.14, 0)]
        for name, lx, lz, turn in items:
            if name == "furn_trunk" and abs(lx - door) < 1.2:
                continue
            px, pz = self.local(x, z, yaw, lx, lz)
            self.s.place(name, px, pz, yaw + turn, "Near/Furniture", y=floor + (1.55 if name == "furn_calendar" else 1.75 if "poster" in name else 0.0), far=40.0)

    def homesteads(self):
        furnished = {}
        for key, (cx, cz, r, homes) in L.BARIS.items():
            for model, bearing, dist in homes:
                x, z = L.polar(cx, cz, bearing, dist)
                yaw = L.facing(x, z, cx, cz) + self.rng.uniform(-6, 6)
                self.put(model, x, z, yaw)
                if model in ROOMS:
                    furnished[model] = furnished.get(model, 0) + 1
                    self.furnish(model, x, z, yaw, FLOOR, furnished[model])
                elif model != "kitchen":
                    lx, lz = self.local(x, z, yaw, -1.2, 2.6)
                    self.s.place("lantern", lx, lz, 0, "Near/Props", y=FLOOR, far=30.0, solid=False)
            self.yard_life(key, cx, cz, r)

    def yard_life(self, key, cx, cz, r):
        bearings = [b for _, b, _ in L.BARIS[key][3]]
        gaps = sorted(range(0, 360, 15), key=lambda b: -min(min(abs(b - h) % 360, 360 - abs(b - h) % 360) for h in bearings))
        free = []
        for b in gaps:
            if all(min(abs(b - f) % 360, 360 - abs(b - f) % 360) >= 40 for f in free):
                free.append(b)
        at = lambda i, dist: L.polar(cx, cz, free[i % len(free)] + self.rng.uniform(-6, 6), dist)
        self.prop("haystack", *at(0, r + 2.0), far=0.0)
        self.prop("cowshed" if key in ("north", "middle", "south", "east") else "haystack", *(p := at(1, r + 2.5)), yaw=L.facing(*p, cx, cz), far=0.0)
        self.tubewell(*at(2, r - 2.0), cx, cz)
        self.prop("clothesline", *(p := at(3, r - 2.5)), yaw=L.facing(*p, cx, cz))
        self.prop("kolshi_stack", *at(2, r + 0.5))
        self.prop("charpoy", cx + self.rng.uniform(-3, 3), cz + self.rng.uniform(-3, 3))
        for i in range(3):
            self.prop("chair", cx + 2.2 + math.sin(i * 2.1) * 0.9, cz - 1.5 + math.cos(i * 2.1) * 0.9, yaw=i * 126 + self.rng.uniform(-20, 20), far=40.0)
        extra = {"north": "rice_yard", "west": "jute", "middle": "rice_yard", "south": "net_rack", "pond": "net_rack", "east": "jute"}[key]
        self.prop(extra, *(p := at(1 if extra == "jute" else 3, r + (5.0 if extra == "rice_yard" else 1.0))), yaw=L.facing(*p, cx, cz) + 90, far=90.0)

    def tubewell(self, x, z, tx, tz):
        yaw = L.facing(x, z, tx, tz)
        s = self.s
        name = s.name("TubeWell")
        root = s.node(name, s.group("Buildings"), "Node3D", transform=T.transform((x, 0, z), math.radians(yaw)), script=s.resource("res://zones/bangla/pump.gd", "Script"))
        inst = lambda model: s.resource(T.model_path(model), "PackedScene")
        s.node("Pump", root, instance=inst("tubewell"))
        s.node("Handle", root, instance=inst("tubewell_handle"), transform=T.transform((0, 1.31, -0.09), math.pi))
        s.node("Water", root, instance=inst("tubewell_water"))
        s.body(f"{name}_body", "Buildings", T.meta("tubewell")["colliders"], (x, 0, z), math.radians(yaw))
        s.use("Use", root, (0, 1.0, 0), (0.9, 1.2, 0.9), "Work the pump")
        self.taken.append((x, z, 1.0))

    def places(self):
        s = self.s
        x, z, yaw = L.SCHOOL
        self.put("school", x, z, yaw)
        fx, fz, fw, fd = L.FIELD
        self.put("flagpole", x - 12.5, z + 7.0)
        self.put("goal_post", fx - fw / 2 + 2, fz, 90)
        self.put("goal_post", fx + fw / 2 - 2, fz, -90)
        s.marker("Field", (fx, 0, fz))
        self.put("mosque", *L.MOSQUE)
        self.put("tea_stall", *L.TEA_STALL)
        tx, tz = self.local(*L.TEA_STALL, 0, 1.6)
        s.use("TeaStall", s.group("Buildings"), (tx, 1.2, tz), (2.0, 1.2, 0.8), "Ask for tea", yaw=math.radians(L.TEA_STALL[2]))
        for k, (model, (x, z, yaw)) in enumerate((("house_brick", L.BRICK_HOUSE), ("house_pucca", L.PUCCA_HOUSE))):
            self.put(model, x, z, yaw)
            self.furnish(model, x, z, yaw, 0.5 if model == "house_brick" else 0.45, k + 1)
            self.tubewell(*self.local(x, z, yaw, -6.5, 3.0), x, z)
        for x, z, yaw in ((48, 118, 0), (-66, 112, 0), (-12, 66, 0)):
            self.prop("haystack", x, z, yaw, far=0.0)

    def water(self):
        (ax, az, ar), (bx, bz, br), (cx, cz, cr) = L.PONDS
        for (px, pz, r), bearing in (((ax, az, ar), 80), ((ax, az, ar), 285), ((bx, bz, br), 305), ((cx, cz, cr), 62)):
            x, z = L.polar(px, pz, bearing, r + 0.3)
            self.put("ghat", x, z, L.facing(x, z, px, pz))
        self.put("shako", cx, cz, 150)
        for (px, pz, r), bearing in (((ax, az, ar), 20), ((bx, bz, br), 215), ((bx, bz, br), 345), ((cx, cz, cr), 105)):
            x, z = L.polar(px, pz, bearing, r + 2.2)
            self.prop("nouka", x, z, bearing + 90 + self.rng.uniform(-20, 20), far=150.0)
        for px, pz, r, bearing in ((ax, az, ar, 130), (bx, bz, br, 250), (cx, cz, cr, 285)):
            self.prop("net_rack", *L.polar(px, pz, bearing, r + 3.5), bearing, far=90.0)

    def free(self, x, z, clear):
        if math.hypot(x, z) > 147:
            return False
        if any(math.hypot(x - px, z - pz) < r + 1.0 for px, pz, r in L.PONDS):
            return False
        if any(math.hypot(x - tx, z - tz) < r + clear for tx, tz, r in self.taken):
            return False
        fx, fz, fw, fd = L.FIELD
        if abs(x - fx) < fw / 2 and abs(z - fz) < fd / 2:
            return False
        for width, pts in L.LANES + L.PATHS:
            for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
                t = max(0, min(1, ((x - x0) * (x1 - x0) + (z - z0) * (z1 - z0)) / ((x1 - x0) ** 2 + (z1 - z0) ** 2)))
                if math.hypot(x - x0 - t * (x1 - x0), z - z0 - t * (z1 - z0)) < width / 2 + 1.0:
                    return False
        return True

    def plant(self, kind, count, spot, clear, gap=1.6):
        placed, tries = 0, 0
        while placed < count and tries < count * 40:
            tries += 1
            x, z = spot()
            if self.free(x, z, clear):
                self.taken.append((x, z, gap / 2))
                self.s.marker(self.s.name(f"Tree_{kind}"), (x, 0, z), self.rng.uniform(0, math.tau))
                placed += 1

    def plants(self):
        rng = self.rng
        for cx, cz, r, _ in L.BARIS.values():
            ring = lambda lo, hi: lambda: L.polar(cx, cz, rng.uniform(0, 360), rng.uniform(r + lo, r + hi))
            self.plant("banana", 9, ring(6, 11), 1.0)
            self.plant("mango", 3, ring(3, 12), 2.5, 5.0)
            self.plant("betel", 7, ring(5, 10), 0.8, 1.8)
            self.plant("coconut", 4, ring(5, 14), 1.2, 3.5)
        for px, pz, r in L.PONDS:
            self.plant("coconut", int(r * 0.7), lambda: L.polar(px, pz, rng.uniform(0, 360), rng.uniform(r + 2.5, r + 8)), 1.2, 3.5)
        for bx, bz in ((-128, 30), (-60, -130), (30, 136), (-76, 112), (128, -52), (-132, -62), (60, 34)):
            self.plant("bamboo", 6, lambda: (bx + rng.uniform(-9, 9), bz + rng.uniform(-9, 9)), 1.5, 2.6)
        self.plant("mango", 12, lambda: (rng.uniform(-140, 140), rng.uniform(-140, 140)), 4.0, 7.0)
        self.plant("coconut", 25, lambda: (rng.uniform(-140, 140), rng.uniform(-140, 140)), 3.0, 4.0)


def write():
    v = Village()
    s = v.s
    s.place("village_ground", 0, 0, 0, "Ground", solid=False)
    s.place("village_fences", 0, 0, 0, "Near/Props", far=110.0)
    v.homesteads()
    v.places()
    v.water()
    v.plants()
    s.save("zones/bangla/bangla.tscn")
    print("bangla.tscn:", len(s.nodes), "nodes")
