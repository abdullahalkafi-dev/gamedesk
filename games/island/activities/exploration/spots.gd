class_name ExplorationSpots
extends RefCounted
## Where the 42 relics hide, the clues that lead from one to the next, the puzzles, lookouts and rewards.

## at: where the relic stands. puzzle: hidden until solved. night: shows only in the dark. needs: locked until that relic is found.
const SPOTS: Dictionary = {
	"maneki_neko": {"at": Vector3(-98.5, 5.08, 18.5), "area": "Bazaar", "clue": "A cat waves beside the noodle shop at the west end of the bazaar."},
	"fan": {"at": Vector3(-40, 5.87, 2), "area": "Bazaar", "clue": "The dancers left something open on the bazaar stage."},
	"betel_box": {"at": Vector3(-99, 5.0, 31), "area": "Bazaar", "clue": "Guests are offered paan at the Bengali tea shop across the street from the noodles."},
	"dotara": {"at": Vector3(-50.5, 5.52, 16.5), "area": "Bazaar", "clue": "A singer rests under the big banyan tree of the bazaar."},
	"rickshaw_bell": {"at": Vector3(-27.5, 5.0, 34.5), "area": "Bazaar", "clue": "Ring ring! Look beside the rickshaw that waits near the gate."},
	"ghungroo": {"at": Vector3(82.7, 0.44, 44), "area": "River and sea", "clue": "A dancer washed their feet at the end of the jetty east of the bazaar."},
	"conch": {"at": Vector3(104, -5.27, 100), "area": "River and sea", "puzzle": "dive", "clue": "A shell sleeps on the bed of the great river, south of the port road. Dive."},

	"daruma": {"at": Vector3(-290.5, 34.55, -368.5), "area": "Japanese village", "clue": "A round red friend watches the stage in the Japanese village."},
	"tea_bowl": {"at": Vector3(-280, 34.42, -349), "area": "Japanese village", "puzzle": "lamps", "clue": "At the teahouse three lamps wait: two lights, then four, then one."},
	"lantern": {"at": Vector3(-274, 34.0, -333), "area": "Japanese village", "night": true, "clue": "A paper light shows itself by the koi pond only after dark."},
	"paddle": {"at": Vector3(-310.5, 34.0, -291), "area": "Japanese village", "clue": "A New Year toy leans by the woodpile at the south end of the village."},
	"kokeshi": {"at": Vector3(-364, 35.4, -419), "area": "Japanese village", "clue": "A wooden child waits at the big house on the west terrace."},
	"katana": {"at": Vector3(-252, 35.62, -455), "area": "Japanese village", "clue": "The sword rests where students train."},
	"noh_mask": {"at": Vector3(-252, 35.62, -450), "area": "Japanese village", "clue": "An actor's face was left on the training hall floor, near the sword."},
	"koinobori": {"at": Vector3(-215, 17.6, -205), "area": "Japanese village", "clue": "Carp love to swim up. Look on the rice terraces below the village."},

	"bell": {"at": Vector3(-420, 84.3, -619), "area": "Shrine and north", "puzzle": "bells", "clue": "Before the shrine hall ring gold first, then green, then red."},
	"omamori": {"at": Vector3(-412, 84.3, -618), "area": "Shrine and north", "clue": "Wishes hang on wooden boards at the shrine. A charm is near them."},
	"kitsune_mask": {"at": Vector3(-413, 81.14, -567), "area": "Shrine and north", "night": true, "clue": "The fox comes to the red gate below the shrine only at night."},
	"tetsubin": {"at": Vector3(380, 62.9, -566), "area": "Shrine and north", "clue": "After a hot bath there is tea. Search the hot spring."},
	"incense_burner": {"at": Vector3(270, 48.0, -292), "area": "Shrine and north", "clue": "Sweet smoke rises at the foot of the tall pagoda."},
	"compass": {"at": Vector3(395, 62.0, -590), "area": "Shrine and north", "puzzle": "scope_shrine", "clue": "From the shrine hill, point the spyglass to the rising sun."},

	"kolshi": {"at": Vector3(-317.5, 1.8, 377.8), "area": "Bangladeshi village", "puzzle": "pots", "clue": "By the northern tube well tap the big pot, then the small one, then the middle one."},
	"shika": {"at": Vector3(-317.8, 2.05, 390), "area": "Bangladeshi village", "clue": "Something hangs ready in the kitchen near the well."},
	"pati": {"at": Vector3(-324, 2.4, 449), "area": "Bangladeshi village", "clue": "A cool mat lies in the yard of the mosque."},
	"ektara": {"at": Vector3(-351, 1.8, 431.7), "area": "Bangladeshi village", "clue": "One string sings on the steps down to the pond."},
	"hurricane": {"at": Vector3(-310, 1.8, 502.5), "area": "Bangladeshi village", "clue": "The tea seller keeps a lamp for late talk."},
	"kantha": {"at": Vector3(-278, 1.8, 481.5), "area": "Bangladeshi village", "clue": "Grandmother sewed beside the brick house east of the tea stall."},
	"plate": {"at": Vector3(-266, 2.3, 599), "area": "Bangladeshi village", "clue": "Flowers are painted for guests at the southern brick house."},
	"horse": {"at": Vector3(-240.5, 1.8, 402.5), "area": "Bangladeshi village", "clue": "A clay horse stands under the school flag."},
	"dhol": {"at": Vector3(-228, 1.8, 424), "area": "Bangladeshi village", "puzzle": "gongs", "clue": "Strike both gongs of the school field, one soon after the other."},
	"boat": {"at": Vector3(-408, -3.0, 560), "area": "River and sea", "puzzle": "dive", "clue": "A little boat sank in the pond by the old boat shed."},
	"keys": {"at": Vector3(-372, -3.0, 428), "area": "River and sea", "puzzle": "dive", "clue": "Keys slipped from a sari end into the western village pond."},

	"torch": {"at": Vector3(-665, 15.94, 58), "area": "Forest and mansion", "night": true, "clue": "At night a flame burns where the forest path meets the mansion."},
	"oil_lamp": {"at": Vector3(-740, 16.0, 97), "area": "Forest and mansion", "night": true, "clue": "A lamp is lit at the mansion gate when the sun is gone."},
	"photo": {"at": Vector3(-751, 16.12, 67.5), "area": "Forest and mansion", "clue": "Inside the mansion somebody still remembers a family."},
	"doll": {"at": Vector3(-700, 16.28, -20), "area": "Forest and mansion", "clue": "Among the trees north of the mansion a child lost a friend."},
	"diary": {"at": Vector3(-600, 9.92, 150), "area": "Forest and mansion", "clue": "A traveller stopped to write beside the path to the swamp."},

	"letter": {"at": Vector3(690, 97.16, -694), "area": "Hills and islands", "needs": "diary", "clue": "The diary says: a letter waits on the north east summit."},
	"beads": {"at": Vector3(78, 147.96, -798), "area": "Hills and islands", "clue": "Climb to the highest place of the island and keep count of your steps."},
	"key": {"at": Vector3(925, 13.0, -120), "area": "Hills and islands", "clue": "An iron key rusts on the small island east of the port."},
	"chest": {"at": Vector3(500, 5.22, 725), "area": "Hills and islands", "needs": "key", "clue": "A locked chest was washed up on the south coast."},
	"music_box": {"at": Vector3(-860, 9.0, 790), "area": "Hills and islands", "puzzle": "scope_bangla", "clue": "Behind the village a spyglass looks over the water. A tune comes from the sunset side."},
}

## Finding a relic tells the clue of the next one in its row. The first of each row is known from the start.
const TRAILS: Array[Array] = [
	["maneki_neko", "fan", "betel_box", "dotara", "rickshaw_bell", "ghungroo", "conch"],
	["daruma", "tea_bowl", "lantern", "paddle", "kokeshi", "katana", "noh_mask", "koinobori"],
	["omamori", "bell", "kitsune_mask", "compass", "tetsubin", "incense_burner"],
	["shika", "kolshi", "pati", "ektara", "keys", "boat", "music_box"],
	["hurricane", "kantha", "plate", "horse", "dhol"],
	["photo", "oil_lamp", "torch", "doll", "diary", "letter", "beads", "key", "chest"],
]

## Puzzle props. kind "order": use them in the order of `answer`; "lamps"/"scope": turn each to its answer; "both": all within `seconds`.
const PUZZLES: Dictionary = {
	"bells": {"kind": "order", "prop": "bell", "answer": [1, 2, 0], "at": [Vector3(-423, 84.3, -618), Vector3(-421.5, 84.3, -616.5), Vector3(-416.5, 84.3, -618)]},
	"pots": {"kind": "order", "prop": "pot", "answer": [0, 2, 1], "at": [Vector3(-320, 1.8, 379.5), Vector3(-320, 1.8, 374.5), Vector3(-317, 1.8, 373.5)]},
	"lamps": {"kind": "lamps", "prop": "lamp", "answer": [1, 3, 0], "at": [Vector3(-282.5, 34.0, -346), Vector3(-280.5, 34.0, -346), Vector3(-278.5, 34.0, -346)]},
	"gongs": {"kind": "both", "prop": "gong", "seconds": 15.0, "at": [Vector3(-240, 1.8, 430), Vector3(-214, 1.8, 412)]},
	"scope_shrine": {"kind": "scope", "prop": "scope", "answer": [2], "at": [Vector3(-412, 82.0, -601)]},
	"scope_bangla": {"kind": "scope", "prop": "scope", "answer": [6], "at": [Vector3(-420, 2.89, 650)]},
}

## Where one can wait for the night or the morning.
const NIGHT_STONES: Array[Vector3] = [
	Vector3(-44, 5.0, 8), Vector3(-270, 34.0, -329), Vector3(-409, 78.76, -565), Vector3(-668, 16.0, 54), Vector3(-736, 16.0, 101),
]

## Standing at `at` (not below it) uncovers the map within `reveal` metres. A `tower` gets a wooden platform of that height.
const LOOKOUTS: Dictionary = {
	"shrine": {"name": "Shrine hill", "at": Vector3(-420, 82.0, -601), "reveal": 420.0},
	"north_peak": {"name": "Highest peak", "at": Vector3(78, 148.0, -798), "reveal": 620.0},
	"east_peak": {"name": "North east summit", "at": Vector3(690, 97.0, -694), "reveal": 520.0},
	"paddy": {"name": "Field watch tower", "at": Vector3(-520, 6.4, 330), "reveal": 520.0, "tower": 8.0},
	"south": {"name": "South watch tower", "at": Vector3(230, 0.0, 640), "reveal": 560.0, "tower": 8.0},
	"port": {"name": "East watch tower", "at": Vector3(590, 0.0, -200), "reveal": 480.0, "tower": 8.0},
}
const HOME_REVEAL := {"at": Vector2(-40, 25), "reveal": 260.0}   # the bazaar is known from the start

## Number of finds -> what it unlocks.
const REWARDS: Dictionary = {
	5: "colour_indigo", 10: "hat_straw", 15: "skin_bamboo", 20: "colour_jamdani",
	25: "hat_fox_mask", 30: "skin_kintsugi", 35: "colour_sakura", 42: "skin_moonlight",
}
const REWARD_NAMES: Dictionary = {
	"colour_indigo": "Indigo clothes", "hat_straw": "Straw hat", "skin_bamboo": "Bamboo gun skin", "colour_jamdani": "Jamdani red clothes",
	"hat_fox_mask": "Fox mask hat", "skin_kintsugi": "Gold repair gun skin", "colour_sakura": "Sakura pink clothes", "skin_moonlight": "Moonlight gun skin",
}


## Whether the players have learned the clue of a relic.
static func clue_known(id: String, found: Dictionary) -> bool:
	for trail: Array in TRAILS:
		var i := trail.find(id)
		if i >= 0:
			return i == 0 or found.has(trail[i - 1])
	return false
