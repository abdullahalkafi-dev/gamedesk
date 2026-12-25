extends RefCounted
## Friends against bot guards: switch off the alarm, take the files from the bunker, blow up the radar, get away.
## Host only.

const LENGTH := 900.0
const FILES := 6                     # index of the bunker safe among the secrets
const ALARM_TIME := 5.0
const SET_TIME := 5.0
const FUSE := 20.0
const CUT_TIME := 3.0
const EXIT_REACH := 8.0
const TOGETHER := 15.0
const REPAIR := {"Job_generator": 7.0, "Job_radar": 8.0, "Job_cameras": 5.0}
const GOALS: Array[String] = ["Switch off the alarm in the headquarters", "Take the files from the bunker",
	"Blow up the radar", "Get away by boat or truck, together"]

var raid: CampRaid


func _init(raid_: CampRaid) -> void:
	raid = raid_


func setup() -> void:
	raid.state.items = [{"at": raid.camp.secrets()[FILES].global_position, "carrier": 0, "out": false}]
	raid.say(GOALS[0], CampRaid.RAIDERS)


func think(_delta: float) -> void:
	if raid.state.step == 2 and raid.state.charge <= 0.0 and raid.state.has("fused"):
		_blow()
	if raid.state.step == 3:
		_check_escape()


func use_job(job: String, peer: int) -> void:
	var at := Activity.position_of(peer)
	var state := raid.state
	match job:
		"Job_generator":
			if state.power:
				raid.start_job(peer, job, at, CUT_TIME, "Cutting the power")
		"Job_radar":
			if state.step == 2 and not state.has("fused"):
				raid.start_job(peer, job, at, SET_TIME, "Setting the charge")
			elif state.step < 2:
				raid.say_to(peer, "First: " + GOALS[state.step])
		"Job_cameras":
			if state.step == 0:
				raid.start_job(peer, job, at, ALARM_TIME, "Switching off the alarm")
			elif state.cameras:
				raid.start_job(peer, job, at, CUT_TIME, "Cutting the camera cables")


func job_done(kind: String, peer: int) -> void:
	var state := raid.state
	match kind:
		"Job_generator":
			state.power = false
			raid.say("The power is off", CampRaid.RAIDERS)
		"Job_radar":
			state.charge = FUSE
			state.fused = true
			raid.say("Charge set. Get clear!", CampRaid.RAIDERS)
		"Job_cameras":
			if state.step == 0:
				state.step = 1
				state.armed = false
				state.alarm = false
				raid.say("The alarm is off. " + GOALS[1], CampRaid.RAIDERS)
			else:
				state.cameras = false
				raid.say_to(peer, "The cameras are dead")
	raid.share_state()


func _blow() -> void:
	raid.state.erase("fused")
	raid.state.radar = false
	raid.state.step = 3
	raid.props.blow_radar()
	raid.garrison.sound(raid.props.radar_spot(), "explosion", CampRaid.RAIDERS)
	raid.say("The radar is down. " + GOALS[3], CampRaid.RAIDERS)
	raid.share_state()


func take_item(number: int, peer: int) -> void:
	var item: Dictionary = raid.state.items[number]
	if raid.team_of(peer) != CampRaid.RAIDERS or item.carrier != 0 or Activity.position_of(peer).distance_to(item.at) > 3.5:
		return
	if raid.state.step == 0:
		raid.say_to(peer, "The safe is wired to the alarm. " + GOALS[0])
		return
	item.carrier = peer
	raid.state.step = maxi(raid.state.step, 2)
	raid.say("%s has the files" % raid.name_of(peer), CampRaid.RAIDERS)
	raid.share_state()


func drop(id: int) -> void:
	for item: Dictionary in raid.state.items:
		if item.carrier == id:
			item.carrier = 0
			item.at = Activity.position_of(id) + Vector3.UP * 0.25
			raid.say("The files were dropped", CampRaid.RAIDERS)


func fell(victim: int) -> void:
	if raid.team_of(victim) != CampRaid.RAIDERS:
		return
	if raid.side_members(CampRaid.RAIDERS).all(func(id: int) -> bool: return not raid.stands(id)):
		raid.end_round("Mission lost: all raiders are down", CampRaid.GUARDS)
	else:
		raid.say("%s is down. Help your friend up!" % raid.name_of(victim), CampRaid.RAIDERS)


## The carrier at the boat or the truck, and everybody who still stands near.
func _check_escape() -> void:
	var item: Dictionary = raid.state.items[0]
	if item.carrier == 0:
		return
	var carrier := Activity.position_of(item.carrier)
	for way_out: Marker3D in raid.camp.exits():
		if carrier.distance_to(way_out.global_position) > EXIT_REACH:
			continue
		var together := raid.side_members(CampRaid.RAIDERS).all(func(id: int) -> bool:
			return not raid.stands(id) or Activity.position_of(id).distance_to(way_out.global_position) < TOGETHER)
		if together:
			item.out = true
			raid.end_round("Mission complete: the files are out", CampRaid.RAIDERS)


func out_of_time() -> void:
	raid.end_round("Mission lost: out of time", CampRaid.GUARDS)


func goal_of(bot: Bot) -> Vector3:
	return bot.global_position
