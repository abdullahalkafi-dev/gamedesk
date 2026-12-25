"""The shrine on the hill: torii gates in three sizes, stairs, the hall and what stands around it."""
import math

from japan_lib import Model

TORII = {"small": (2.3, 2.6), "medium": (3.6, 3.9), "large": (6.0, 6.2)}


def torii(size):
    width, height = TORII[size]
    m = Model(f"torii_{size}", "shrine", seed=30)
    r = width * 0.055
    half = width / 2
    for side in (-1, 1):
        x = side * half
        m.lathe((x, 0, 0), [(r * 1.7, 0.0), (r * 1.6, height * 0.045), (r * 1.15, height * 0.06)], "rock", 14)
        m.tube([(x * 1.04, 0.0, 0), (x * 0.97, height * 0.93, 0)], [r, r * 0.88], "vermilion", 14)
        m.lathe((x * 1.037, 0, 0), [(r * 1.12, height * 0.055), (r * 1.1, height * 0.15)], "lacquer", 14)
        m.solid((x, height / 2, 0), (r * 2, height, r * 2))
        m.box((x * 0.985, height * 0.755, 0), (r * 0.8, r * 0.8, r * 3.0), "lacquer", r * 0.1)
    m.box((0, height * 0.755, 0), (width * 1.22, height * 0.065, r * 1.1), "vermilion", r * 0.15)
    m.box((0, height * 0.835, 0), (r * 1.5, height * 0.095, r * 0.8), "lacquer", r * 0.1)
    n = 14
    wide = half * 1.42
    for part, (lift, thick, deep, mat) in enumerate(((0.92, 0.062, 1.8, "vermilion"), (0.975, 0.045, 2.3, "lacquer"))):
        reach = wide * (1.0 + part * 0.05)

        def at(t):
            return (reach * t, height * lift + height * 0.055 * abs(t) ** 2.6, 0)

        for i in range(n):
            a, b = -1 + 2 * i / n, -1 + 2 * (i + 1) / n
            m.beam(at(a), at(b), r * deep, height * thick, mat, r * 0.12)
    return m
