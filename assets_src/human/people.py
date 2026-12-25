"""Who the people are: the faces of each sex, the face moves and which MakeHuman parts they wear."""

# Every face: a relaxed brow and the start of a smile.
NEUTRAL = {"mouth/mouth-angles-up": .35, "eyes/*-eye-height2-incr": .15}
SMILE = {"mouth-corner-puller": .10}

SOUTH_ASIAN = {"caucasian": .55, "african": .17, "asian": .28}
BENGALI = {"caucasian": .42, "african": .23, "asian": .35}
JAPANESE = {"asian": .92, "caucasian": .08}

# (shares of the three base looks, face targets); the first is the base the others are shapes of.
FACES = {
    "m": [
        (SOUTH_ASIAN, {"head/head-oval": .5, "chin/chin-width-incr": .2}),
        (JAPANESE, {"head/head-oval": .3, "eyes/*-eye-epicanthus-in": .5, "nose/nose-scale-horiz-decr": .2}),
        (BENGALI, {"head/head-round": .5, "cheek/*-cheek-volume-incr": .3, "mouth/mouth-lowerlip-volume-incr": .4, "nose/nose-scale-horiz-incr": .25}),
        ({"asian": .8, "caucasian": .2}, {"head/head-square": .55, "chin/chin-width-incr": .5, "cheek/*-cheek-bones-incr": .4, "nose/nose-scale-vert-incr": .2}),
        ({"caucasian": .7, "african": .12, "asian": .18}, {"head/head-rectangular": .45, "nose/nose-scale-vert-incr": .4, "nose/nose-curve-convex": .3, "chin/chin-height-incr": .25}),
        ({"asian": .55, "caucasian": .45}, {"head/head-invertedtriangular": .35, "eyes/*-eye-scale-incr": .2, "mouth/mouth-scale-horiz-incr": .3, "head/head-fat-decr": .35}),
    ],
    "f": [
        (SOUTH_ASIAN, {"head/head-oval": .6, "eyes/*-eye-scale-incr": .25, "mouth/mouth-upperlip-volume-incr": .25, "nose/nose-scale-horiz-decr": .2}),
        (JAPANESE, {"head/head-oval": .4, "eyes/*-eye-epicanthus-in": .35, "eyes/*-eye-scale-incr": .3, "nose/nose-scale-horiz-decr": .3, "chin/chin-width-decr": .25}),
        (BENGALI, {"head/head-round": .45, "cheek/*-cheek-volume-incr": .3, "mouth/mouth-lowerlip-volume-incr": .4, "eyes/*-eye-scale-incr": .2}),
        ({"asian": .85, "caucasian": .15}, {"head/head-round": .3, "head/head-invertedtriangular": .3, "eyes/*-eye-scale-incr": .2, "nose/nose-point-up": .35, "mouth/mouth-scale-horiz-incr": .2}),
        ({"caucasian": .68, "african": .12, "asian": .2}, {"head/head-diamond": .35, "cheek/*-cheek-bones-incr": .35, "nose/nose-scale-vert-incr": .25, "eyes/*-eye-corner2-up": .3}),
        ({"asian": .5, "caucasian": .5}, {"head/head-invertedtriangular": .45, "chin/chin-width-decr": .3, "nose/nose-volume-decr": .35, "eyes/*-eye-scale-incr": .25}),
        # the made-up face of the tactical woman: slim jaw, small chin and nose, large almond eyes, full lips
        ({"asian": .78, "caucasian": .22}, {"head/head-oval": .4, "head/head-round": .18, "head/head-invertedtriangular": .25,
             "cheek/*-cheek-volume-incr": .38, "chin/chin-width-decr": .65, "eyes/*-eye-scale-incr": .55, "eyes/*-eye-height2-incr": .5,
             "eyes/*-eye-corner2-up": .5, "eyes/*-eye-epicanthus-in": .25, "nose/nose-scale-horiz-decr": .65, "nose/nose-volume-decr": .65,
             "nose/nose-scale-vert-incr": -.3, "mouth/mouth-upperlip-volume-incr": .35,
             "mouth/mouth-lowerlip-volume-incr": .35, "mouth/mouth-scale-horiz-incr": -.3, "mouth/mouth-angles-up": .18}),
    ],
}
# The face with make-up, by sex: its place in FACES. It is drawn slimmer than the targets reach and does not smile.
MADE_UP = {"f": 6}
# Its resting look, in expression units: the upper lids low, the lower a little raised, the lips closed.
MADE_UP_LOOK = {"eye-left-slit": .12, "eye-right-slit": .12, "mouth-compression": .2}


def _both(*names):
    return {n.replace("*", side): k for n, k in names for side in ("left", "right")}


def _mouth(**units):
    return {"mouth-" + n.replace("_", "-"): k for n, k in units.items()}


# Face shapes of the game: the MakeHuman expression units they are mixed from, and a side ("l", "r" or both).
EXPRESSIONS = {
    "eyeBlinkLeft": ({"eye-left-closure": 1.0}, ""), "eyeBlinkRight": ({"eye-right-closure": 1.0}, ""),
    "eyeSquintLeft": ({"eye-left-slit": 1.0}, ""), "eyeSquintRight": ({"eye-right-slit": 1.0}, ""),
    "eyeWideLeft": ({"eye-left-opened-up": 1.0}, ""), "eyeWideRight": ({"eye-right-opened-up": 1.0}, ""),
    "browInnerUp": (_both(("eyebrows-*-inner-up", 1.0)), ""),
    "browOuterUpLeft": ({"eyebrows-left-extern-up": 1.0}, ""), "browOuterUpRight": ({"eyebrows-right-extern-up": 1.0}, ""),
    "browDownLeft": ({"eyebrows-left-down": 1.0}, ""), "browDownRight": ({"eyebrows-right-down": 1.0}, ""),
    "jawOpen": (_mouth(open=.75), ""),
    "mouthSmileLeft": (_mouth(corner_puller=.7), "l"), "mouthSmileRight": (_mouth(corner_puller=.7), "r"),
    "mouthFrownLeft": (_mouth(depression=.8), "l"), "mouthFrownRight": (_mouth(depression=.8), "r"),
    "mouthPucker": (_mouth(pursing=.9), ""), "mouthFunnel": (_mouth(protusion=.8, open=.2), ""),
    "cheekPuff": (_mouth(compression=.5), ""),
    "noseSneer": ({"nose-left-elevation": 1.0, "nose-right-elevation": 1.0}, ""),
    "viseme_rest": ({}, ""), "viseme_A": (_mouth(open=.55, retraction=.1), ""), "viseme_E": (_mouth(open=.24, retraction=.45), ""),
    "viseme_I": (_mouth(open=.13, retraction=.6), ""), "viseme_O": (_mouth(open=.38, pursing=.45), ""),
    "viseme_U": (_mouth(open=.12, pursing=.75), ""), "viseme_MBP": (_mouth(compression=.7), ""),
    "viseme_FV": (_mouth(open=.1, upward_retraction=.45), ""), "viseme_L": (_mouth(open=.3, part_later=.5), ""),
}

# hair name the game uses: MakeHuman mesh
HAIR = {"m": {"short": "short01", "side": "short04", "messy": "short02", "undercut": "short03"},
        "f": {"long": "long01", "pony": "ponytail01", "bun": "braid01", "bob": "bob02"}}
BROWS = {"m": "eyebrow012", "f": "eyebrow001"}
LASHES = {"m": "eyelashes01", "f": "eyelashes02"}
SKIN = {"m": "young_asian_male/young_lightskinned_male_diffuse3", "f": "young_asian_female/young_lightskinned_female_diffuse3"}
