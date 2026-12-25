"""Composes zones/bazaar/bazaar.tscn from the layout."""
import math, random

import bangla_tscn as T
import bangla_layout as L

GATE_X = 22.0


def write():
    s = T.Scene("Bazaar", title='"Bazaar"')
    rng = random.Random(3)

    def prop(model, x, z, yaw=0.0, far=80.0, **kw):
        s.place(model, x, z, yaw, "Near/Props", far=far, **kw)

    def use(name, x, y, z, size, prompt, yaw=0.0):
        s.use(name, s.group("Things"), (x, y, z), size, prompt, yaw=math.radians(yaw))

    s.place("bazaar_ground", 0, 0, 0, "Ground", solid=False)
    for i, (name, (x, z, yaw)) in enumerate(L.SHOPS.items()):  # every second front has a real lamp, the rest only glow
        s.place(f"shop_{name}", x, z, yaw, "Shops", lamps=i % 2 == 0 or name in ("ramen", "tailor", "studio", "wardrobe"))
    s.place("gate", GATE_X, 0, -90)
    s.place("stage", 0, -23, 0)
    s.place("clock_tower", 16.5, -15.5, -45)
    s.place("banyan_seat", -10.5, -10.5, 0)
    s.marker("Tree_banyan", (-10.5, 0.35, -10.5))
    s.place("promenade", 0, 0, 0)
    s.place("strings", 0, 0, 0)
    s.place("rickshaw", 12.5, 8, 125, "Props")
    s.place("rickshaw_b", -23.5, -2.4, -90, "Props")
    s.place("cng", -15, 6.5, 60, "Props")
    prop("carrom_table", -11, 11.5, 20)
    prop("ludo_table", -6, 15, -15)
    s.place("notice_board", 11, -10.5, -40, "Props")
    use("NoticeBoard", 10.55, 1.3, -9.95, (2.3, 1.5, 0.6), "Read the notices", -40)
    # the wardrobe stands in the mirror shop: its front is turned to the north
    x, z, _ = L.SHOPS["wardrobe"]
    use("Wardrobe", x - 1.75, 1.2, z + 2.05, (1.9, 2.1, 0.7), "Change clothes", 180)
    for x, z, yaw in ((-16, -14, 40), (15, 13.5, -130), (-9, 20, 165), (-4, -14, 0), (103, -14, -90), (103, -20, -90), (103, 10, -90), (103, 27, -90),
                      (64, -5.5, 0), (64, 5.5, 180), (-72, -5.5, 0), (-76, 5.5, 180)):
        prop("bench_park", x, z, yaw)
    for x, z, yaw in ((-22.5, -6.5, 0), (-22.5, 6, 0), (18, -8.5, 180), (18, 8.5, 180), (-68, 5, 90), (-84, -5, 90), (30, -12.5, 0), (58, -5.5, 90), (58, 5.5, -90),
                      (76, -5.5, 90), (76, 5.5, -90), (92, 5.5, -90), (104, -8, 180), (104, 8, 180), (104, 29, 180), (-27, 44, 45), (-6, -19, 30), (6, -19, 150)):
        s.place("lamp_post", x, z, yaw, "Props", lamps=int(x + z) % 2 == 0 or abs(x) < 23)
    for x in (-62.3, -49.1, -37.5, -24.6, 30.3, 36.6, 48.6, 56.8):
        prop("planter", x, -5.0 - rng.random() * 0.4, rng.uniform(0, 360), 50.0)
    for x in (-63.3, -49.9, -30.4, -24.6, 36.7, 49.4, 57.8):
        prop("planter", x, 5.0 + rng.random() * 0.4, rng.uniform(0, 360), 50.0)
    for x, z in ((-7, -20), (7, -20), (-19, 9), (21, 7), (21, -7)):
        prop("planter", x, z)
    for model, x, z, yaw in (("kolshi_stack", -62.6, 6.4, 0), ("chair", -57.5, 4.2, 20), ("chair", -60.4, 4.0, -30), ("kolshi_stack", 30.2, 7.4, 0),
                             ("chair", 3.5, 18, 150), ("chair", 5, 18.3, 200), ("chair", 10, 17.5, 170), ("charpoy", -17, -8, 65),
                             ("jute", -23.6, 11.5, 0), ("lantern", -10.2, 10.5, 0), ("haystack", -24, -20, 0)):
        prop(model, x, z, yaw, 60.0)
    for x, z, yaw in ((112, 27, 75), (110, -15, 100), (121, 24.5, 0)):
        s.place("nouka", x, z, yaw, "Near/Props", y=L.WATER - 0.15, solid=False, far=200.0)
    # eight places to appear, looking at the welcome gate (their -Z points east)
    for i in range(8):
        s.marker(f"Spawn_{i + 1}", (6.0 + (i // 4) * 2.4, 0.1, -3.6 + (i % 4) * 2.4), -math.pi / 2)
    s.marker("Stage", (0, 0.9, -23), 0.0)
    for x, z, r in ((-17, -24, 0), (22, -27, 0), (-27, 27, 0), (25, 18, 0), (-80, -18, 0), (-58, -20, 0), (-36, -18, 0), (-66, 20, 0), (-44, 24, 0),
                    (48, -20, 0), (66, -18, 0), (44, 22, 0), (70, 16, 0), (90, -22, 0), (90, 34, 0), (-10, 40, 0), (4, 44, 0), (-52, 40, 0)):
        kind = rng.choice(("mango", "coconut", "sakura", "banana", "bamboo"))
        s.marker(s.name(f"Tree_{kind}"), (x, 0, z), rng.uniform(0, math.tau))
    s.save("zones/bazaar/bazaar.tscn")
    print("bazaar.tscn:", len(s.nodes), "nodes")
