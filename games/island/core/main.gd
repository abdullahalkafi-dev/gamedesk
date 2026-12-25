extends Node3D
## Start scene: the island is always loaded. Before you play, the camera drifts over it behind the menu.
##
## Command line after "--": --alone, --host, --server, --port=<port>, --join=<address>, --name=<name>, --at=<x,z>, --hour=<0-24>,
## --quit=<seconds> (ends by itself and reports the frame rate)

const PLAYER := preload("res://player/player.tscn")
const TOUR: Array[Array] = [   # menu camera: from, to, look at
	[Vector3(60, 14, 150), Vector3(75, 10, 60), Vector3(-20, 8, 0)],
	[Vector3(-150, 60, -190), Vector3(-230, 58, -240), Vector3(-310, 38, -380)],
	[Vector3(-200, 22, 380), Vector3(-260, 16, 420), Vector3(-330, 4, 500)],
	[Vector3(480, 50, 300), Vector3(560, 40, 290), Vector3(620, 5, 120)],
]
const TOUR_SECONDS := 16.0
const REST_AFTER := 5.0        # outside activities: quiet seconds before health comes back
const REST_RATE := 14.0        # health a second

var _tour := 0.0
var _start_spot := Vector3.INF
var _rest := {}                # host: peer -> [quiet seconds, health then, healing saved up]

@onready var players: Node3D = $Players
@onready var tour_camera: Camera3D = $TourCamera
@onready var daylight: Daylight = $Island/Daylight


func _ready() -> void:
	Net.people_changed.connect(_match_people)
	Net.joined.connect(_on_joined)
	Net.closed.connect(func(_reason: String) -> void:
		tour_camera.make_current())
	_read_command_line()


func _process(delta: float) -> void:
	if Net.online() and multiplayer.is_server():
		_heal(delta)
	if not tour_camera.current:
		return
	_tour += delta / TOUR_SECONDS
	var leg: Array = TOUR[int(_tour) % TOUR.size()]
	tour_camera.global_position = leg[0].lerp(leg[1], smoothstep(-0.2, 1.2, fmod(_tour, 1.0)))
	tour_camera.look_at(leg[2])


## A fall or an accident outside every activity does not stay for ever.
func _heal(delta: float) -> void:
	for player: Player in players.get_children():
		if player.health >= Player.FULL_HEALTH or Activity.of(player.peer) != null:
			_rest.erase(player.peer)
			continue
		var record: Array = _rest.get_or_add(player.peer, [0.0, player.health, 0.0])
		if player.health < record[1]:
			record[0] = 0.0
		record[0] += delta
		record[1] = player.health
		if record[0] > REST_AFTER:
			record[2] += delta * REST_RATE
			if record[2] >= 5.0:
				record[2] = 0.0
				player.set_health(mini(player.health + 5, Player.FULL_HEALTH))
				record[1] = player.health


func _read_command_line() -> void:
	var start := Callable()
	for a in OS.get_cmdline_user_args():
		var value := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--port": Net.port = int(value)
			"--alone": start = Net.play_alone
			"--host": start = Net.host
			"--server": start = Net.host.bind(true)
			"--join": start = Net.join.bind(value)
			"--name": Net.me = {"name": value, "look": {}}
			"--hour":
				daylight.hour = float(value)
				$Island/Clock.running = false
			"--quit":
				var frames := Engine.get_frames_drawn()
				get_tree().create_timer(float(value)).timeout.connect(func() -> void:
					print("ran for %s s, %.0f frames a second" % [value, (Engine.get_frames_drawn() - frames) / float(value)])
					get_tree().quit())
			"--at":
				var p := value.split_floats(",")
				_start_spot = Vector3(p[0], maxf(Terrain.current.height_at(p[0], p[1]), Water.LEVEL - 1.2) + 0.5, p[1])
	if start:
		start.call()


func _match_people() -> void:
	for id: int in Net.people:
		var player: Player = players.get_node_or_null(str(id))
		if player:
			player.apply_info()
			continue
		player = PLAYER.instantiate()
		player.name = str(id)
		players.add_child(player)
		player.teleport(_spot_for(id))
	for player in players.get_children():
		if not Net.people.has(player.name.to_int()):
			Net.last_positions[player.peer] = player.global_position
			players.remove_child(player)
			player.queue_free()


func _on_joined() -> void:
	if Player.mine:
		if _start_spot != Vector3.INF:
			Player.mine.teleport(_start_spot)
		Player.mine.view.camera.make_current()


func _spot_for(id: int) -> Vector3:
	var spots := $Island/Places.find_children("Spawn_?", "Marker3D", true, false)
	if not spots.is_empty():
		return spots[absi(id) % spots.size()].global_position + Vector3.UP * 0.1
	var centre := Places.position_of("bazaar")
	var turn := absi(id) % 8 * TAU / 8.0
	return centre + Vector3(cos(turn) * 3.0, 0.5, sin(turn) * 3.0)
