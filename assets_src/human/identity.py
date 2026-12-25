"""Features that make one face differ from another. Each is a small push on the head's surface, exported as a
face shape named id_*, so the game mixes them freely. Millimetres in the head's frame; negative values are fine."""
import numpy as np
from head import lips_weight, side
from sdf import A, length, step


def _near(q, at, size):
    return np.exp(-length((q - A(at, float)) / A(size, float)) ** 2)


def _move(p, x=0, f=0, z=0, mirror=True):
    """x is outwards on both sides when mirror is set."""
    sg = np.where(p[:, 0] < 0, -1.0, 1.0) if mirror else 1.0
    zero = np.zeros(len(p))
    return np.stack([sg * x + zero, f + zero, z + zero], 1)


def jaw(p):
    q = side(p)
    w = step(-28, -68, q[:, 2]) * step(-150, -108, q[:, 2]) * step(-30, 15, q[:, 1])
    return _move(p, x=q[:, 0] * .11 * w)


def chin(p):
    w = _near(side(p), (0, 76, -102), (24, 30, 18))
    return _move(p, f=2.5 * w, z=-6.0 * w)


def cheekbone(p):
    w = _near(side(p), (54, 45, -22), (18, 28, 17))
    return _move(p, x=4.0 * w, f=1.5 * w)


def cheek(p):
    w = _near(side(p), (40, 56, -55), (19, 26, 21))
    return _move(p, x=3.6 * w, f=2.6 * w)


def nose_width(p):
    q = side(p)
    w = _near(q, (0, 95, -36), (18, 18, 16))
    return _move(p, x=q[:, 0] * .26 * w)


def nose_length(p):
    w = _near(side(p), (0, 100, -34), (14, 17, 14))
    return _move(p, f=2.6 * w, z=-3.4 * w)


def nose_bridge(p):
    w = _near(side(p), (0, 90, -8), (9, 14, 17))
    return _move(p, f=3.0 * w)


def lips(p):
    up, lo, _ = lips_weight(p, 5.0)
    return _move(p, f=1.1 * (up + lo), z=1.3 * up - 1.5 * lo)


def mouth(p):
    q = side(p)
    w = _near(q, (0, 82, -68), (40, 26, 16))
    return _move(p, x=q[:, 0] * .11 * w)


def brow(p):
    w = _near(side(p), (26, 82, 17), (24, 18, 10))
    return _move(p, f=2.8 * w, z=-2.0 * w)


def eye_tilt(p):
    q = side(p)
    w = _near(q, (46, 74, 1), (11, 15, 9))
    return _move(p, z=1.8 * w)


FEATURES = {"jaw": jaw, "chin": chin, "cheekbone": cheekbone, "cheek": cheek, "nose_width": nose_width, "nose_length": nose_length,
            "nose_bridge": nose_bridge, "lips": lips, "mouth": mouth, "brow": brow, "eye_tilt": eye_tilt}
