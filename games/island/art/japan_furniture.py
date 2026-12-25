"""Things inside the houses. Each stands on the floor at `pos`, facing +z unless turned."""
import math

# Cells of the painted sign picture (tools are in japan_textures.py): x, y, width, height in a 1024 px square.
CELLS = {
    "scroll_a": (0, 0, 192, 512), "scroll_b": (192, 0, 192, 512), "tea": (384, 0, 256, 256), "ramen": (640, 0, 384, 256),
    "dango": (384, 256, 384, 256), "dojo": (0, 512, 512, 192), "onsen": (512, 512, 256, 256), "shrine": (768, 256, 256, 512),
    "noren_tea": (0, 704, 512, 320), "noren_ramen": (512, 768, 512, 256),
}


def picture(m, cell, centre, width, height, mat="sign"):
    """A flat painted panel facing +z."""
    x, y, w, h = CELLS[cell]
    u0, u1, v0, v1 = x / 1024, (x + w) / 1024, y / 1024, (y + h) / 1024
    cx, cy, cz = centre
    pts = [(cx - width / 2, cy - height / 2, cz), (cx + width / 2, cy - height / 2, cz),
           (cx + width / 2, cy + height / 2, cz), (cx - width / 2, cy + height / 2, cz)]
    m.face(pts, mat, [(u0, v1), (u1, v1), (u1, v0), (u0, v0)])


def art(m, name, corners, u0=0.0, u1=1.0):
    """One of the painted pictures on a flat sheet; corners run from bottom left, counter-clockwise."""
    m.face(corners, "art_" + name, [(u0, 1), (u1, 1), (u1, 0), (u0, 0)])


def framed_art(m, name, centre, width, height):
    cx, cy, cz = centre
    art(m, name, [(cx - width / 2, cy - height / 2, cz), (cx + width / 2, cy - height / 2, cz),
                  (cx + width / 2, cy + height / 2, cz), (cx - width / 2, cy + height / 2, cz)])


def folding_screen(m, pos, yaw=0.0):
    """Six hinged panels standing in a zigzag, with the cherry tree painted across them."""
    with m.at(pos, yaw):
        wide, fold = 0.42, 0.09
        for i in range(6):
            x0, x1 = -1.26 + i * wide, -1.26 + (i + 1) * wide
            z0, z1 = (0.0, fold) if i % 2 == 0 else (fold, 0.0)
            art(m, "screen_1", [(x0, 0.1, z0), (x1, 0.1, z1), (x1, 1.36, z1), (x0, 1.36, z0)], i / 6, (i + 1) / 6)
            m.face([(x1, 0.1, z1 - 0.004), (x0, 0.1, z0 - 0.004), (x0, 1.36, z0 - 0.004), (x1, 1.36, z1 - 0.004)], "fusuma")
            for y in (0.085, 1.375):
                m.beam((x0, y, z0), (x1, y, z1), 0.03, 0.03, "lacquer")
            m.beam((x0, 0.02, z0), (x0, 1.39, z0), 0.028, 0.028, "lacquer")
        m.beam((1.26, 0.02, 0.0), (1.26, 1.39, 0.0), 0.028, 0.028, "lacquer")
        m.solid((0, 0.7, fold / 2), (2.5, 1.4, 0.16))


def kimono_stand(m, pos, yaw=0.0, cloth="kimono_2"):
    """A robe spread on a lacquered rack to show its pattern."""
    with m.at(pos, yaw):
        for x in (-0.72, 0.72):
            m.box((x, 0.8, 0), (0.05, 1.6, 0.05), "lacquer", 0.008)
            m.box((x, 0.03, 0), (0.09, 0.06, 0.45), "lacquer", 0.012)
        m.box((0, 1.6, 0), (1.62, 0.05, 0.06), "lacquer", 0.012)
        for z, flip in ((0.04, False), (-0.012, True)):
            for outline in ([(-0.34, 0.18), (0.34, 0.18), (0.27, 1.56), (-0.27, 1.56)],
                            [(-0.68, 0.92), (-0.28, 0.92), (-0.25, 1.56), (-0.68, 1.56)],
                            [(0.28, 0.92), (0.68, 0.92), (0.68, 1.56), (0.25, 1.56)]):
                pts = [(x, y, z) for x, y in (outline[::-1] if flip else outline)]
                m.face(pts, "art_" + cloth, [(p[0] * 0.8, -p[1] * 0.8) for p in pts])
        m.tube([(-0.09, 1.58, 0.05), (0, 1.3, 0.055), (0.09, 1.58, 0.05)], 0.022, "cloth_white", 6)
        m.box((0, 0.93, 0.05), (0.58, 0.16, 0.012), "cloth_red")
        m.solid((0, 0.8, 0), (1.5, 1.6, 0.2))


def scroll(m, pos, yaw=0.0, cell="scroll_a"):
    with m.at(pos, yaw):
        if cell in CELLS:
            picture(m, cell, (0, 1.45, 0.02), 0.45, 1.2)
        else:
            framed_art(m, cell, (0, 1.45, 0.02), 0.56, 1.12)
        for y in (0.82, 2.07):
            m.tube([(-0.26, y, 0.035), (0.26, y, 0.035)], 0.022, "lacquer", 8)


def vase(m, pos, flower="flower"):
    with m.at(pos):
        m.lathe((0, 0, 0), [(0.0, 0.0), (0.07, 0.0), (0.11, 0.09), (0.1, 0.18), (0.045, 0.26), (0.06, 0.31)], "ceramic", 12)
        for i in range(5):
            a = i * 2.4
            tip = (0.13 * math.cos(a), 0.52 + 0.05 * (i % 3), 0.13 * math.sin(a))
            m.tube([(0, 0.25, 0), (tip[0] * 0.5, 0.42, tip[2] * 0.5), tip], 0.006, "bamboo", 5, False)
            m.rock(tip, (0.07, 0.05, 0.07), flower, 0, 0.3)


def tokonoma(m, pos, yaw=0.0, width=1.7, cell="scroll_1"):
    """The alcove: a raised plank, a corner post, a scroll and flowers. Its back is at z = 0."""
    with m.at(pos, yaw):
        m.box((0, 0.07, 0.33), (width, 0.14, 0.62), "hinoki", 0.012, grain=0, solid=True)
        m.box((0, 2.3, 0.33), (width, 0.14, 0.62), "timber", 0.01)
        m.box((width / 2, 1.2, 0.62), (0.13, 2.3, 0.13), "timber", 0.02, grain=1, solid=True)
        m.box((0, 1.2, 0.02), (width, 2.2, 0.03), "earth")
        scroll(m, (-width * 0.12, 0, 0.03), 0, cell)
        vase(m, (width * 0.28, 0.14, 0.34))


def low_table(m, pos, yaw=0.0, cups=True):
    with m.at(pos, yaw):
        m.box((0, 0.34, 0), (1.25, 0.055, 0.82), "lacquer", 0.014)
        for x in (-0.54, 0.54):
            for z in (-0.33, 0.33):
                m.box((x, 0.155, z), (0.07, 0.31, 0.07), "lacquer", 0.008)
        m.solid((0, 0.18, 0), (1.25, 0.37, 0.82))
        if not cups:
            return
        m.lathe((0.1, 0.37, 0.0), [(0.0, 0.0), (0.09, 0.0), (0.11, 0.06), (0.07, 0.12), (0.02, 0.13), (0.025, 0.16), (0.0, 0.17)], "iron", 12)
        m.tube([(0.19, 0.42, 0), (0.27, 0.49, 0)], [0.022, 0.012], "iron", 6)
        for x, z in ((-0.35, -0.2), (-0.32, 0.22), (0.4, 0.18)):
            m.lathe((x, 0.37, z), [(0.0, 0.0), (0.028, 0.0), (0.042, 0.07), (0.036, 0.07), (0.026, 0.012)], "ceramic", 10)


def cushion(m, pos, yaw=0.0, mat="cloth_indigo"):
    with m.at(pos, yaw):
        m.box((0, 0.05, 0), (0.55, 0.09, 0.55), mat, 0.04)
        m.box((0, 0.098, 0), (0.05, 0.01, 0.05), "cloth_white")


def seats(m, pos, mat="cloth_indigo"):
    """A table with four cushions."""
    x, y, z = pos
    low_table(m, pos)
    cushion(m, (x - 0.9, y, z), 8, mat)
    cushion(m, (x + 0.9, y, z), -6, mat)
    cushion(m, (x - 0.15, y, z - 0.72), 3, mat)
    cushion(m, (x + 0.2, y, z + 0.72), -12, mat)


def irori(m, pos):
    """The sunken hearth with its hanging kettle."""
    with m.at(pos):
        m.box((0, 0.02, 0), (1.0, 0.03, 1.0), "ash")
        for s in (-1, 1):
            m.box((0, 0.08, s * 0.56), (1.26, 0.16, 0.13), "timber", 0.015)
            m.box((s * 0.56, 0.08, 0), (0.13, 0.16, 1.0), "timber", 0.015)
        m.solid((0, 0.08, 0), (1.25, 0.16, 1.25))
        for i in range(7):
            a = i * 0.9
            m.rock((0.13 * math.cos(a), 0.055, 0.13 * math.sin(a)), (0.11, 0.07, 0.09), "glow" if i % 2 else "iron", 0, 0.3)
        for i in range(3):
            a = i * math.tau / 3
            m.tube([(0.38 * math.cos(a), 0.06, 0.38 * math.sin(a)), (0.08 * math.cos(a), 0.07, 0.08 * math.sin(a))], 0.035, "timber", 6)
        m.tube([(0, 0.6, 0), (0, 2.75, 0)], 0.018, "bamboo", 6)
        m.tube([(-0.2, 1.35, 0), (0.22, 1.22, 0)], 0.028, "timber", 6)
        m.tube([(-0.13, 0.54, 0), (-0.1, 0.62, 0), (0, 0.66, 0), (0.1, 0.62, 0), (0.13, 0.54, 0)], 0.008, "iron", 5)
        m.lathe((0, 0.28, 0), [(0.0, 0.0), (0.12, 0.01), (0.19, 0.11), (0.17, 0.22), (0.09, 0.27), (0.02, 0.29), (0.03, 0.32), (0.0, 0.33)], "iron", 14)
        m.lamp((0, 0.5, 0), 0.7, 5.0)


def andon(m, pos, light=True):
    """A standing paper lamp."""
    with m.at(pos):
        m.box((0, 0.36, 0), (0.24, 0.42, 0.24), "lantern_white")
        for x in (-0.125, 0.125):
            for z in (-0.125, 0.125):
                m.box((x, 0.31, z), (0.022, 0.62, 0.022), "lacquer")
        for y in (0.13, 0.59):
            m.box((0, y, 0), (0.3, 0.025, 0.3), "lacquer", skip="y")
        if light:
            m.lamp((0, 0.75, 0), 0.8, 5.5)


def futon(m, pos, yaw=0.0, mat="cloth_red"):
    with m.at(pos, yaw):
        m.box((0, 0.055, 0), (1.0, 0.11, 2.0), "cloth_white", 0.045)
        m.box((0, 0.13, 0.25), (1.06, 0.1, 1.45), mat, 0.045)
        m.box((0, 0.185, -0.42), (1.07, 0.04, 0.18), "cloth_white", 0.015)
        m.box((0, 0.16, -0.76), (0.48, 0.11, 0.3), "cloth_white", 0.05)


def tansu(m, pos, yaw=0.0):
    """A chest of drawers with iron fittings. Its back is at z = 0."""
    with m.at(pos, yaw):
        m.box((0, 0.52, 0.23), (1.05, 1.0, 0.45), "timber", 0.012, solid=True)
        for row, y in enumerate((0.17, 0.41, 0.65, 0.89)):
            parts = 1 if row < 2 else 2
            for i in range(parts):
                w = 0.98 / parts
                x = -0.49 + w * (i + 0.5)
                m.box((x, y, 0.462), (w - 0.02, 0.21, 0.02), "boards", 0.006)
                m.tube([(x - 0.07, y, 0.48), (x + 0.07, y, 0.48)], 0.011, "iron", 6)
        m.lathe((0.3, 1.02, 0.22), [(0.0, 0.0), (0.1, 0.0), (0.13, 0.07), (0.06, 0.15), (0.08, 0.17)], "ceramic", 10)
        m.box((-0.25, 1.07, 0.22), (0.32, 0.1, 0.22), "lacquer", 0.02)


def shelf(m, pos, yaw=0.0, width=1.4):
    """Open shelves with jars and bowls. Its back is at z = 0."""
    with m.at(pos, yaw):
        for x in (-width / 2, width / 2):
            m.box((x, 0.85, 0.18), (0.05, 1.7, 0.34), "timber", 0.008)
        for level, y in enumerate((0.45, 0.95, 1.45)):
            m.box((0, y, 0.18), (width, 0.04, 0.36), "boards", 0.006, grain=0)
            x = -width / 2 + 0.18
            while x < width / 2 - 0.12:
                kind = m.rng.randrange(3)
                if kind == 0:
                    m.lathe((x, y + 0.02, 0.18), [(0.0, 0.0), (0.07, 0.0), (0.1, 0.1), (0.05, 0.2), (0.065, 0.23)], "ceramic", 10)
                elif kind == 1:
                    m.lathe((x, y + 0.02, 0.18), [(0.0, 0.0), (0.05, 0.0), (0.1, 0.07), (0.09, 0.07), (0.04, 0.015)], "lacquer", 10)
                else:
                    m.box((x, y + 0.11, 0.18), (0.16, 0.18, 0.2), "boards", 0.015)
                x += 0.24 + m.rng.random() * 0.08
        m.solid((0, 0.85, 0.18), (width, 1.7, 0.36))


def kitchen(m, pos, yaw=0.0):
    """A clay stove with pots, a counter and a water jar. 2.4 m wide; its back is at z = 0."""
    with m.at(pos, yaw):
        m.box((-0.55, 0.34, 0.34), (1.15, 0.68, 0.66), "earth", 0.09, solid=True)
        for x in (-0.85, -0.3):
            m.box((x, 0.2, 0.672), (0.24, 0.22, 0.02), "lacquer", 0.008)
            m.box((x, 0.14, 0.682), (0.16, 0.06, 0.012), "glow")
            m.lathe((x, 0.66, 0.34), [(0.0, 0.0), (0.16, 0.0), (0.21, 0.12), (0.2, 0.18)], "iron", 14)
            m.lathe((x, 0.84, 0.34), [(0.23, 0.0), (0.22, 0.035), (0.0, 0.05)], "boards", 14)
            m.box((x, 0.92, 0.34), (0.24, 0.035, 0.05), "timber", 0.008)
        m.box((0.65, 0.78, 0.33), (1.1, 0.07, 0.64), "hinoki", 0.012, grain=0)
        for x in (0.14, 1.16):
            m.box((x, 0.37, 0.33), (0.08, 0.74, 0.58), "timber", 0.008)
        m.box((0.65, 0.3, 0.33), (1.0, 0.04, 0.56), "boards", grain=0)
        m.solid((0.65, 0.4, 0.33), (1.1, 0.8, 0.64))
        m.box((0.45, 0.825, 0.35), (0.42, 0.03, 0.26), "boards", 0.008)
        m.lathe((0.9, 0.815, 0.3), [(0.0, 0.0), (0.09, 0.0), (0.15, 0.1), (0.14, 0.1), (0.08, 0.02)], "ceramic", 12)
        for i in range(3):
            m.rock((0.82 + i * 0.07, 0.9, 0.3 + (i % 2) * 0.04), (0.07, 0.06, 0.07), "flower" if i else "leaf", 0, 0.2)
        m.lathe((0.45, 0.32, 0.33), [(0.0, 0.0), (0.17, 0.0), (0.24, 0.16), (0.18, 0.34), (0.2, 0.36)], "ceramic", 14)
        for i in range(4):
            x = -0.95 + i * 0.3
            m.tube([(x, 1.75, 0.08), (x, 1.45, 0.09)], 0.008, "iron", 5)
            m.lathe((x, 1.33, 0.09), [(0.0, 0.0), (0.09, 0.02), (0.11, 0.1), (0.0, 0.11)], "iron", 10)
        m.box((-0.5, 1.78, 0.07), (1.3, 0.05, 0.1), "timber", 0.008)
