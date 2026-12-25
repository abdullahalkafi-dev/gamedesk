"""The values that differ between the man and the woman. use() must run before head or body are imported."""

SEX = {
    "m": {
        "female": False,
        # body, metres
        "shoulder": .184, "hip": .092, "chest_w": 1.0, "waist_w": 1.0, "pelvis_w": 1.0, "depth": 1.0, "bust": 0.0, "arm": 1.0, "leg": 1.0,
        # head, millimetres
        "neck": 1.0, "jaw_x": 1.0, "jaw_r": 1.0, "chin": 1.0, "chin_z": 0.0, "brow": 1.0, "nose": 1.0, "lip": 1.0, "cheek": 1.0,
        "brow_thick": 1.0, "brow_up": 0.0, "lash": 1.0,
    },
    "f": {
        "female": True,
        "shoulder": .160, "hip": .094, "chest_w": .86, "waist_w": .80, "pelvis_w": 1.04, "depth": .90, "bust": 1.0, "arm": .84, "leg": .95,
        "neck": .84, "jaw_x": .91, "jaw_r": .84, "chin": .82, "chin_z": 2.0, "brow": .55, "nose": .86, "lip": 1.12, "cheek": 1.08,
        "brow_thick": .62, "brow_up": 1.8, "lash": 1.35,
    },
}

name = "m"
V = dict(SEX["m"])


def use(sex):
    global name
    name = sex
    V.clear()
    V.update(SEX[sex])
