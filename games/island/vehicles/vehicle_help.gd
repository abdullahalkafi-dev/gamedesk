class_name VehicleHelp
extends Node
## Getting a car and getting unstuck. One key: held on foot it calls the nearest free car to the road beside
## the player, held in a vehicle it puts that back on the road. The host decides. For somebody wedged on foot
## the same key gets them free instead, see Unstuck.

const HOLD := 0.8                      # seconds the key is held
const PAUSE := 30.0                    # seconds between two calls of one player
const HERE := 10.0                     # a free car this near needs no call
const ROAD_NEAR := 45.0                # beyond this the car is set on open ground beside the player
const STUCK_AFTER := 3.0               # seconds of pushing without moving
const RECOVER_PAUSE := 3.0

var _held := 0.0
var _spent := false                    # this press has done its work, or belongs to Unstuck
var _pushing := 0.0
var _next_call := {}                   # host: peer -> seconds since start when it may call again
var _next_recover := {}                # host: vehicle -> the same
var _meter: ProgressBar


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_meter = ProgressBar.new()
	_meter.max_value = 1.0
	_meter.step = 0.01
	_meter.show_percentage = false
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_meter.offset_left = -130
	_meter.offset_right = 130
	_meter.offset_top = -118
	_meter.offset_bottom = -88
	for part: Array in [["background", Color(0.05, 0.07, 0.1, 0.7)], ["fill", IslandUI.GOLD]]:
		var box := StyleBoxFlat.new()
		box.bg_color = part[1]
		box.set_corner_radius_all(6)
		_meter.add_theme_stylebox_override(part[0], box)
	var words := IslandUI.label(_meter, "", 20, IslandUI.CREAM)
	words.add_theme_constant_override("outline_size", 6)
	words.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	words.name = "Words"
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_meter.hide()
	layer.add_child(_meter)


func _process(delta: float) -> void:
	var player := Player.mine
	if not player:
		return
	var seated := player.seat as VehicleSeat
	var active := Controls.active() and not Hud.covered()
	var pressed := active and Input.is_action_pressed("car")
	_spent = pressed and (_spent or not seated and player.unstuck.offered)
	var before := _held
	_held = _held + delta if pressed and not _spent else 0.0
	if _held > 0.0 or before > 0.0:
		Hud.hold("car", "Back on the road" if seated else "Call a car", _held / HOLD)
	if _held >= HOLD:
		_spent = true
		if seated:
			_recover.rpc_id(1)
		else:
			_call.rpc_id(1)
			FirstHints.done("call")
	_watch_stuck(seated, active, delta)
	_show_boost(seated)


func _show_boost(seated: VehicleSeat) -> void:
	var car := seated.vehicle as Car if seated and seated.index == 0 else null
	_meter.visible = car != null and not Hud.covered()
	if _meter.visible:
		_meter.value = car.nitro
		(_meter.get_node("Words") as Label).text = "%s  boost" % Settings.key_name("sprint")


## The driver presses on and nothing happens: tell them the way out.
func _watch_stuck(seated: VehicleSeat, active: bool, delta: float) -> void:
	var trying := (seated != null and seated.index == 0 and active and not seated.vehicle.held
		and absf(Input.get_axis("back", "forward")) > 0.5 and seated.vehicle.current_velocity().length() < 1.0)
	_pushing = _pushing + delta if trying else maxf(_pushing - delta * 0.5, 0.0)
	if _pushing >= STUCK_AFTER:
		_pushing = 0.0
		Hud.say("Stuck? Hold %s to put the car back on the road." % Settings.key_name("car"))


func _now() -> float:
	return Time.get_ticks_msec() * 0.001


func _tell(peer: int, text: String) -> void:
	_told.rpc_id(peer, text)


@rpc("authority", "call_local", "reliable")
func _told(text: String) -> void:
	Hud.say(text)


@rpc("any_peer", "call_local", "reliable")
func _recover() -> void:
	if not multiplayer.is_server():
		return
	var player: Player = Player.all.get(multiplayer.get_remote_sender_id())
	if not is_instance_valid(player) or not player.seat is VehicleSeat:
		return
	var vehicle: Vehicle = player.seat.vehicle
	if vehicle.held or vehicle is Helicopter or _now() < _next_recover.get(vehicle, 0.0):
		return
	_next_recover[vehicle] = _now() + RECOVER_PAUSE
	var at := Transform3D(Basis(Vector3.UP, vehicle.global_rotation.y), FreeSpot.NONE)
	if vehicle is Boat:
		at.origin = FreeSpot.water(vehicle.get_world_3d(), vehicle.global_position, vehicle.own_rids())
	else:
		at = FreeSpot.road(vehicle.get_world_3d(), vehicle.global_position, vehicle.room(), vehicle.global_basis.z, vehicle.own_rids())
	if at.origin != FreeSpot.NONE:
		vehicle.put_back(at)


@rpc("any_peer", "call_local", "reliable")
func _call() -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	var player: Player = Player.all.get(peer)
	if not is_instance_valid(player) or player.health <= 0 or player.seat or player.ghost:
		return
	if Activity.of(peer) != null:
		_tell(peer, "No calling cars during a game.")
		return
	var wait: float = _next_call.get(peer, 0.0) - _now()
	if wait > 0.0:
		_tell(peer, "You can call again in %d s." % ceili(wait))
		return
	var world := player.get_world_3d()
	var from := player.global_position
	var roof := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.9, from + Vector3.UP * 12.0, Layers.WORLD)
	if world.direct_space_state.intersect_ray(roof):
		_tell(peer, "Go outside first, then call a car.")
		return
	var car := _free_car(player)
	if not car:
		_tell(peer, "Every car is in use.")
		return
	if car.global_position.distance_to(from) < HERE:
		_tell(peer, "There is a car right beside you.")
		return
	var at := FreeSpot.road(world, from, car.room(), -player.view.camera.global_basis.z, car.own_rids(), ROAD_NEAR)
	if at.origin == FreeSpot.NONE:
		at.origin = FreeSpot.ground(world, from, car.room(), 4.0, 14.0, car.own_rids())
	if at.origin == FreeSpot.NONE:
		_tell(peer, "No room for a car here. Walk to open ground.")
		return
	_next_call[peer] = _now() + PAUSE
	car.put_back(at)
	_tell(peer, "A car is waiting for you, %d m away." % roundi(at.origin.distance_to(from)))


## The nearest empty car nobody else is standing at. Race cars and the camp's truck are not for calling.
func _free_car(player: Player) -> Car:
	var best: Car = null
	var near := INF
	for vehicle: Node in get_tree().get_nodes_in_group("vehicles"):
		var car := vehicle as Car
		if not car or car.kind == "army_truck" or car.reserved_for != 0 or car.pilot.is_valid() or car.held or not car.empty():
			continue
		var d := car.global_position.distance_to(player.global_position)
		if d < near and not Player.all.values().any(func(p: Player) -> bool: return p != player and p.global_position.distance_to(car.global_position) < 6.0):
			best = car
			near = d
	return best
