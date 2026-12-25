extends RefCounted
## Friends against bot guards: switch off the alarm, take the files from the bunker, blow up the radar, get away.
## Host only.

const LENGTH := 900.0
const FILES := 6                     # index of the bunker safe among the secrets
const ALARM_TIME := 5.0
const SET_TIME := 5.0
const FUSE := 20.0
const CUT_TIME := 3.0
const LEAVE_TIME := 6.0              # the drive or the ride out, before the raid is won
const BESIDE := 8.0                  # with every seat taken, a friend this near counts as aboard
const REPAIR := {"Job_generator": 7.0, "Job_radar": 8.0, "Job_cameras": 5.0}
const GOALS: Array[String] = ["Switch off the alarm in the headquarters", "Take the files from the bunker",
	"Blow up the radar", "Get into the truck or the boat, all of you"]

var raid: CampRaid


func _init(raid_: CampRaid) -> void:
	raid = raid_


func setup() -> void:
	raid.state.items = [{"at": raid.camp.secrets()[FILES].global_position, "carrier": 0, "out": false}]
	raid.say(GOALS[0], CampRaid.RAIDERS)


func think(delta: float) -> void:
	raid.keep_carried()
	_check_all_down()
	if not raid.running():
		return
	if raid.state.step == 2 and raid.state.charge <= 0.0 and raid.state.has("fused"):
		_blow()
	if raid.state.step == 3:
		_check_escape(delta)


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
				raid.garrison.stand_down()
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
	if raid.drop_carried(id):
		raid.say("The files were dropped", CampRaid.RAIDERS)


func fell(victim: int) -> void:
	if raid.team_of(victim) != CampRaid.RAIDERS:
		return
	_check_all_down()
	if raid.running():
		raid.say("%s is down. Help your friend up!" % raid.name_of(victim), CampRaid.RAIDERS)


## Also when the last one standing leaves the game.
func _check_all_down() -> void:
	if raid.side_members(CampRaid.RAIDERS).all(func(id: int) -> bool: return not raid.stands(id)):
		raid.end_round("All raiders are down", CampRaid.GUARDS)


## The files and every raider who still stands are aboard one of the two vehicles: it can leave. The driver
## may set off at once; getting out again stops the count.
func _check_escape(delta: float) -> void:
	var state := raid.state
	var ride := _vehicle_of(state.items[0].carrier)
	var aboard := ride != null and ride in raid.ways_out()
	var missing := aboard and not raid.side_members(CampRaid.RAIDERS).all(_is_aboard.bind(ride))
	if missing != state.waiting:
		state.waiting = missing
		raid.share_state()
	if not aboard or missing:
		if state.leaving >= 0.0:
			state.leaving = -1.0
			raid.share_state()
	elif state.leaving < 0.0:
		state.leaving = LEAVE_TIME
		raid.share_state()
	else:
		state.leaving = maxf(state.leaving - delta, 0.0)
		if state.leaving == 0.0:
			state.items[0].out = true
			raid.end_round("The files are out", CampRaid.RAIDERS)


## Fallen friends are left behind. With every seat taken, standing right beside it is enough.
func _is_aboard(id: int, ride: Vehicle) -> bool:
	if not raid.stands(id) or _vehicle_of(id) == ride:
		return true
	var full := ride.seats.all(func(place: VehicleSeat) -> bool: return place.occupant != 0)
	return full and Activity.position_of(id).distance_to(ride.global_position) < BESIDE


func _vehicle_of(id: int) -> Vehicle:
	var player: Player = Player.all.get(id)
	return (player.seat as VehicleSeat).vehicle if player and player.seat is VehicleSeat else null


func out_of_time() -> void:
	raid.end_round("Out of time", CampRaid.GUARDS)


func goal_of(bot: Bot) -> Vector3:
	return bot.global_position
