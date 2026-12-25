extends Node3D
class_name Relics
## Shared cultural and exploration relic records for pickups and display.

const ITEMS: Dictionary = {
	"daruma": {"name":"Daruma doll", "story":"People paint one eye when they set a goal. The other eye celebrates the work they finish.", "origin":"Japan", "model":"res://activities/relics/models/daruma.glb", "scale":0.82},
	"maneki_neko": {"name":"Lucky cat", "story":"A raised paw welcomes visitors into shops and homes. Its small gesture carries a wish for good fortune.", "origin":"Japan", "model":"res://activities/relics/models/maneki_neko.glb", "scale":0.8},
	"tea_bowl": {"name":"Kintsugi tea bowl", "story":"Kintsugi joins a broken bowl with lacquer and gold. The repair lets its history remain visible.", "origin":"Japan", "model":"res://activities/relics/models/tea_bowl.glb", "scale":0.85},
	"katana": {"name":"Katana and stand", "story":"A katana is a curved Japanese sword with a long history of careful craft. This small display rests it safely on a stand.", "origin":"Japan", "model":"res://activities/relics/models/katana.glb", "scale":0.68},
	"kitsune_mask": {"name":"Kitsune mask", "story":"Kitsune means fox in Japanese. Fox masks appear at festivals and in stories about clever fox spirits.", "origin":"Japan", "model":"res://activities/relics/models/kitsune_mask.glb", "scale":0.8},
	"fan": {"name":"Folding fan", "story":"A folding fan opens into a broad painted shape. People use fans for cooling and at traditional performances.", "origin":"Japan", "model":"res://activities/relics/models/fan.glb", "scale":0.76},
	"bell": {"name":"Temple bell", "story":"Small bells ring at Japanese temples and shrines. Their clear sound marks a quiet moment for visitors.", "origin":"Japan", "model":"res://activities/relics/models/bell.glb", "scale":0.8},
	"omamori": {"name":"Omamori charm", "story":"Omamori are protective charms often kept in a cloth pouch. People receive them at shrines and temples for different wishes.", "origin":"Japan", "model":"res://activities/relics/models/omamori.glb", "scale":0.72},
	"kokeshi": {"name":"Kokeshi doll", "story":"Kokeshi are wooden dolls known for their simple round heads and painted bodies. Their forms come from northern Japan.", "origin":"Japan", "model":"res://activities/relics/models/kokeshi.glb", "scale":0.78},
	"tetsubin": {"name":"Tetsubin kettle", "story":"A tetsubin is a Japanese cast iron kettle. Its rounded body keeps water ready for tea.", "origin":"Japan", "model":"res://activities/relics/models/tetsubin.glb", "scale":0.75},
	"incense_burner": {"name":"Incense burner", "story":"Incense is used in Japanese temples and homes. Its gentle fragrance can accompany a moment of reflection.", "origin":"Japan", "model":"res://activities/relics/models/incense_burner.glb", "scale":0.8},
	"koinobori": {"name":"Koinobori carp", "story":"Koinobori are carp-shaped windsocks flown for Children's Day in Japan. They turn and flutter in the spring air.", "origin":"Japan", "model":"res://activities/relics/models/koinobori.glb", "scale":0.72},
	"lantern": {"name":"Paper lantern", "story":"Paper lanterns make a soft warm light. They hang at festivals, shops and family gatherings.", "origin":"Japan", "model":"res://activities/relics/models/lantern.glb", "scale":0.75},
	"noh_mask": {"name":"Noh mask", "story":"Noh is a Japanese theatre form with music and measured movement. A small change in a mask's angle can change its expression.", "origin":"Japan", "model":"res://activities/relics/models/noh_mask.glb", "scale":0.8},
	"paddle": {"name":"Hagoita paddle", "story":"Hagoita paddles are used in a Japanese New Year game. Decorative paddles are also given as keepsakes.", "origin":"Japan", "model":"res://activities/relics/models/paddle.glb", "scale":0.72},
	"kolshi": {"name":"Brass kolshi", "story":"A kolshi is a water vessel used across Bengal. Its rounded shape makes it easy to carry water by hand.", "origin":"Bangladesh", "model":"res://activities/relics/models/kolshi.glb", "scale":0.8},
	"hurricane": {"name":"Hurricane lamp", "story":"A hurricane lamp protects its flame inside glass. Families used lamps like this when electric light was scarce.", "origin":"Bangladesh", "model":"res://activities/relics/models/hurricane.glb", "scale":0.8},
	"horse": {"name":"Terracotta horse", "story":"Terracotta horses are made from shaped and fired clay. They are familiar votive and decorative figures in Bengal.", "origin":"Bangladesh", "model":"res://activities/relics/models/horse.glb", "scale":0.8},
	"kantha": {"name":"Nakshi kantha", "story":"Nakshi kantha is a hand-stitched quilt tradition of Bengal. Running stitches turn reused cloth into a patterned keepsake.", "origin":"Bangladesh", "model":"res://activities/relics/models/kantha.glb", "scale":0.75},
	"dotara": {"name":"Dotara", "story":"The dotara is a plucked folk instrument heard in Bengal. Its strings carry songs from village gatherings and journeys.", "origin":"Bangladesh", "model":"res://activities/relics/models/dotara.glb", "scale":0.72},
	"ektara": {"name":"Ektara", "story":"Ektara means one string. Folk singers use this simple instrument to keep a steady musical pulse.", "origin":"Bangladesh", "model":"res://activities/relics/models/ektara.glb", "scale":0.68},
	"pati": {"name":"Shital pati roll", "story":"Shital pati is a cool, smooth mat woven in Bangladesh. Families spread it on floors for sitting and resting.", "origin":"Bangladesh", "model":"res://activities/relics/models/pati.glb", "scale":0.76},
	"shika": {"name":"Jute shika hanger", "story":"A shika is a hanging net or holder woven from cord. It lifts a pot off the floor and keeps it close at hand.", "origin":"Bangladesh", "model":"res://activities/relics/models/shika.glb", "scale":0.78},
	"conch": {"name":"Conch with silver band", "story":"A conch shell can sound a deep call when blown. In Bengal it is also used in Hindu worship and family rituals.", "origin":"Bangladesh", "model":"res://activities/relics/models/conch.glb", "scale":0.8},
	"betel_box": {"name":"Brass betel box", "story":"A paan daan holds ingredients for paan, a leaf folded around a filling. Sharing paan is part of hospitality in many homes.", "origin":"Bangladesh", "model":"res://activities/relics/models/betel_box.glb", "scale":0.8},
	"boat": {"name":"Wooden boat model", "story":"Rivers shape daily life across Bangladesh. A small boat recalls journeys between riverbank markets and villages.", "origin":"Bangladesh", "model":"res://activities/relics/models/boat.glb", "scale":0.72},
	"rickshaw_bell": {"name":"Rickshaw bell", "story":"A cycle rickshaw bell lets a driver call gently through a busy lane. Its bright ring belongs to the sound of town streets.", "origin":"Bangladesh", "model":"res://activities/relics/models/rickshaw_bell.glb", "scale":0.8},
	"dhol": {"name":"Dhol drum", "story":"The dhol is a two-headed drum heard at celebrations and folk performances. Its strong beat brings people together.", "origin":"Bangladesh", "model":"res://activities/relics/models/dhol.glb", "scale":0.75},
	"plate": {"name":"Alpona clay plate", "story":"Alpona is a decorative folk art drawn for festivals and special occasions. Its flowing patterns welcome guests and mark joyful spaces.", "origin":"Bangladesh", "model":"res://activities/relics/models/plate.glb", "scale":0.8},
	"keys": {"name":"Old brass key ring", "story":"Brass keys once opened storerooms, trunks and family doors. This ring keeps several small keys together.", "origin":"Bangladesh", "model":"res://activities/relics/models/keys.glb", "scale":0.8},
	"torch": {"name":"Torch", "story":"A wrapped torch gives a short, wavering light in the dark. Someone carried it down the forest path and left it here.", "origin":"Island", "model":"res://activities/relics/models/torch.glb", "scale":0.72},
	"oil_lamp": {"name":"Oil lamp", "story":"A little oil lamp glows behind a glass chimney. Its flame once helped someone read after sunset.", "origin":"Island", "model":"res://activities/relics/models/oil_lamp.glb", "scale":0.82},
	"photo": {"name":"Old photo frame", "story":"The faded photograph holds a family memory from another season. Dust has gathered where a hand used to keep it clean.", "origin":"Island", "model":"res://activities/relics/models/photo.glb", "scale":0.78},
	"diary": {"name":"Diary", "story":"The diary keeps small notes about ordinary days. Several pages are still waiting to be read.", "origin":"Island", "model":"res://activities/relics/models/diary.glb", "scale":0.76},
	"music_box": {"name":"Music box", "story":"A tiny music box keeps a tune inside its wooden case. Its winding key has gone quiet with age.", "origin":"Island", "model":"res://activities/relics/models/music_box.glb", "scale":0.78},
	"doll": {"name":"Cracked doll", "story":"A child once carried this doll from room to room. Its worn face makes the empty house feel remembered.", "origin":"Island", "model":"res://activities/relics/models/doll.glb", "scale":0.78},
	"ghungroo": {"name":"Ghungroo ankle bells", "story":"Ghungroo are small bells tied around a dancer's ankles. Their rhythm makes each step easier to hear.", "origin":"Island", "model":"res://activities/relics/models/ghungroo.glb", "scale":0.82},
	"key": {"name":"Rusty key", "story":"This iron key has rusted while waiting beside a locked door. Its worn teeth may still fit an old lock.", "origin":"Island", "model":"res://activities/relics/models/key.glb", "scale":0.8},
	"beads": {"name":"Prayer beads", "story":"Prayer beads help a person keep count during quiet recitation. These smooth beads have passed through many hands.", "origin":"Island", "model":"res://activities/relics/models/beads.glb", "scale":0.82},
	"letter": {"name":"Sealed letter", "story":"A careful fold and wax seal kept this letter private. Someone carried it a long way and never opened it.", "origin":"Island", "model":"res://activities/relics/models/letter.glb", "scale":0.78},
	"chest": {"name":"Small chest", "story":"The little chest is still locked and heavy with secrets. Its scratched lid has travelled through many hands.", "origin":"Island", "model":"res://activities/relics/models/chest.glb", "scale":0.76},
	"compass": {"name":"Compass", "story":"A compass points the way when landmarks disappear in fog. Someone used this one to find a path through the woods.", "origin":"Island", "model":"res://activities/relics/models/compass.glb", "scale":0.8},
}

func _ready() -> void:
	var props := get_node_or_null("Props")
	if props == null:
		return
	var index := 0
	for id: String in ITEMS:
		var item: Dictionary = ITEMS[id]
		var col := index % 7
		var row := index / 7
		var x := (col - 3) * 1.95
		var y := 0.58 + row * 1.08
		var shelf := MeshInstance3D.new()
		var shelf_mesh := BoxMesh.new()
		shelf_mesh.size = Vector3(1.78, 0.10, 0.72)
		shelf.mesh = shelf_mesh
		var timber := StandardMaterial3D.new()
		timber.albedo_color = Color(0.25, 0.13, 0.065)
		timber.roughness = 0.8
		shelf.material_override = timber
		shelf.position = Vector3(x, y, 0)
		props.add_child(shelf)
		var relic: Node3D = load(item.model).instantiate()
		relic.name = id
		relic.scale = Vector3.ONE * float(item.scale)
		relic.position = Vector3(x, y + 0.06, 0.52)
		props.add_child(relic)
		var label := Label3D.new()
		label.text = item.name
		label.font_size = 32
		label.pixel_size = 0.0018
		label.modulate = Color(0.97, 0.88, 0.68)
		label.position = Vector3(x, y - 0.13, 0.54)
		props.add_child(label)
		index += 1
