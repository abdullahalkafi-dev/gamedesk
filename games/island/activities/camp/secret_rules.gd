extends RefCounted
## Raiders against guards: 5 secrets lie in 8 places, any 3 brought out win the round. Host only.

const LENGTH := 480.0
const HIDDEN := 5
const NEEDED := 3
const EXIT_REACH := 7.0
const BOT_REACH := 2.2               # a bot takes a secret this near: some lie on tables and in safes
const CAMP_DISTANCE := 15.0
const CAMP_TIME := 20.0
const AGAIN := 10.0                  # seconds between crackles while the guard stays
const BACK := 12.0
const BREAK_TIME := 3.0
const REPAIR := {"Job_generator": 7.0, "Job_radar": 8.0, "Job_cameras": 5.0}
const PARTS := {"Job_generator": "power", "Job_radar": "radar", "Job_cameras": "cameras"}
const NAMES := {"power": "generator", "radar": "radar", "cameras": "cameras"}

var raid: CampRaid
var _near := {}                      # "guard|secret" -> seconds it has stayed


func _init(raid_: CampRaid) -> void:
	raid = raid_


func setup() -> void:
	var places := raid.camp.secrets()
	places.shuffle()
	var items := []
	for i in HIDDEN:
		items.append({"at": places[i].global_position, "carrier": 0, "out": false})
	raid.state.items = items
	raid.say("Bring any %d of the %d secrets to the boat or the truck" % [NEEDED, HIDDEN], CampRaid.RAIDERS)
	raid.say("Guard the secrets. You do not know where they are: keep moving", CampRaid.GUARDS)


func think(delta: float) -> void:
	raid.keep_carried()
	var items: Array = raid.state.items
	for i in items.size():
		var item: Dictionary = items[i]
		if item.out:
			continue
		if item.carrier != 0:
			_carry(item)
			if not raid.running():
				return                   # that delivery ended the round: nothing more counts
		else:
			_watch(i, item, delta)
			for id: int in raid.side_members(CampRaid.RAIDERS):
				if id < 0 and raid.stands(id) and Activity.position_of(id).distance_to(item.at) < BOT_REACH:
					take_item(i, id)


func _carry(item: Dictionary) -> void:
	var at := Activity.position_of(item.carrier)
	if not raid.camp.exits().any(func(way_out: Marker3D) -> bool: return at.distance_to(way_out.global_position) < EXIT_REACH):
		return
	var who: int = item.carrier
	item.carrier = 0
	item.out = true
	raid.state.out += 1
	raid.state.totals[raid.members[who].squad] += 1
	raid.say("%s brought a secret out: %d of %d" % [raid.name_of(who), raid.state.out, NEEDED])
	raid.share_state()
	if raid.state.out >= NEEDED:
		_finish("Raiders win the round", CampRaid.RAIDERS)


## A guard who camps beside a secret gives it away.
func _watch(number: int, item: Dictionary, delta: float) -> void:
	for id: int in raid.side_members(CampRaid.GUARDS):
		var key := "%d|%d" % [id, number]
		if not raid.stands(id) or Activity.position_of(id).distance_to(item.at) > CAMP_DISTANCE:
			_near.erase(key)
			continue
		_near[key] = _near.get(key, 0.0) + delta
		if _near[key] >= CAMP_TIME:
			_near[key] -= AGAIN
			raid.crackle(item.at)


func take_item(number: int, peer: int) -> void:
	var item: Dictionary = raid.state.items[number]
	if raid.team_of(peer) != CampRaid.RAIDERS or item.carrier != 0 or item.out or Activity.position_of(peer).distance_to(item.at) > 3.5:
		return
	if raid.state.items.any(func(other: Dictionary) -> bool: return other.carrier == peer):
		raid.say_to(peer, "You can carry one secret at a time")
		return
	item.carrier = peer
	raid.say("%s took a secret" % raid.name_of(peer), CampRaid.RAIDERS)
	raid.share_state()


func drop(id: int) -> void:
	if raid.drop_carried(id):
		raid.say("A secret was dropped", CampRaid.RAIDERS)


func fell(victim: int) -> void:
	raid.come_back(victim, BACK)


## Raiders break things, guards repair them.
func use_job(job: String, peer: int) -> void:
	var works: bool = raid.state[PARTS[job]]
	var at := Activity.position_of(peer)
	if raid.team_of(peer) == CampRaid.RAIDERS and works:
		raid.start_job(peer, job, at, BREAK_TIME, "Breaking the " + NAMES[PARTS[job]])
	elif raid.team_of(peer) == CampRaid.GUARDS and not works:
		raid.start_job(peer, job, at, REPAIR[job], "Repairing the " + NAMES[PARTS[job]])


func job_done(kind: String, peer: int) -> void:
	var part: String = PARTS[kind]
	var repaired := raid.team_of(peer) == CampRaid.GUARDS
	raid.state[part] = repaired
	var text := "The %s: %s" % [NAMES[part], "repaired" if repaired else "broken"]
	raid.say(text, CampRaid.GUARDS)
	raid.say_to(peer, text)
	raid.share_state()


func out_of_time() -> void:
	_finish("Guards win the round: %d of %d secrets got out" % [raid.state.out, NEEDED], CampRaid.GUARDS)


func _finish(text: String, winner: int) -> void:
	if raid.state.round == 2:
		var totals: Array = raid.state.totals
		var mine := "Team A %d : %d Team B" % totals
		text += "\n%s\n%s" % [mine, "A draw" if totals[0] == totals[1] else "Team %s wins the match" % ("A" if totals[0] > totals[1] else "B")]
	raid.end_round(text, winner)


## Where a raider bot goes: out with what it carries, else to the nearest secret nobody else is after.
func goal_of(bot: Bot) -> Vector3:
	var from := bot.global_position
	var carries: bool = raid.state.items.any(func(item: Dictionary) -> bool: return item.carrier == bot.peer)
	var goals := []
	if carries:
		for way_out: Marker3D in raid.camp.exits():
			goals.append(way_out.global_position)
	else:
		var mates := raid.side_members(CampRaid.RAIDERS)
		var lying: Array = raid.state.items.filter(func(item: Dictionary) -> bool: return not item.out and item.carrier == 0)
		if not lying.is_empty():
			return lying[maxi(mates.find(bot.peer), 0) % lying.size()].at
		for item: Dictionary in raid.state.items:
			if item.carrier != 0:
				return Activity.position_of(item.carrier)
	var best := from
	var best_distance := INF
	for goal: Vector3 in goals:
		if from.distance_to(goal) < best_distance:
			best_distance = from.distance_to(goal)
			best = goal
	return best
