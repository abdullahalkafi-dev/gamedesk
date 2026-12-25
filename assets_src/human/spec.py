"""The values that differ between the man and the woman. use() must run before head or body are imported."""

SEX = {
    "m": {
        "female": False,
        # body, metres
        "shoulder": .184, "hip": .092, "chest_w": 1.0, "waist_w": 1.0, "pelvis_w": 1.0, "depth": 1.0, "bust": 0.0, "arm": 1.0, "leg": 1.0,
        "neck": 1.0,
    },
    "f": {
        "female": True,
        "shoulder": .160, "hip": .094, "chest_w": .86, "waist_w": .80, "pelvis_w": 1.04, "depth": .90, "bust": 1.0, "arm": .84, "leg": .95,
        "neck": .82,
    },
}

name = "m"
V = dict(SEX["m"])


def use(sex):
    global name
    name = sex
    V.clear()
    V.update(SEX[sex])
