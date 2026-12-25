class_name Parking
extends Node3D
## Fixed vehicle berths and parking spaces, with matching names on all peers.

const SPOTS := [
	["BazaarCoupe", "coupe", -87.0, 85.0, 30.0],
	["PortCoupe", "coupe", 345.0, 56.0, 66.0],
	["PortTruck", "truck", 480.0, 134.0, 90.0],
	["JapanTruck", "truck", -325.0, -279.0, 180.0],
	["BanglaCoupe", "coupe", -190.0, 491.0, 80.0],
	["GhatNouka", "nouka", -372.0, 447.0, 90.0],
	["RiverNouka", "nouka", 141.0, 429.0, 180.0],
	["JettyMotor", "motor_boat", 84.6, 44.0, 0.0],   # alongside the bazaar jetty, in deep water
	["BazaarRickshaw", "rickshaw", -86.0, 79.0, 30.0],
	["BazaarRickshaw2", "rickshaw", -83.0, 79.0, 30.0],
	["BanglaRickshaw", "rickshaw", -310.0, 485.0, 90.0],
	["CampTruck", "army_truck", 645.0, -386.0, 90.0],     # the two ways out of the camp raid
	["CampMotor", "motor_boat", 748.2, -270.0, 0.0],
	["BazaarHeli", "heli", -8.0, -9.0, 90.0],
	["PortHeli", "heli", 590.0, 50.0, -90.0]
]
const CAMP_PAD := "Heli_1"                        # a marker the camp may set


func _ready() -> void:
	for spot: Array in SPOTS:
		var vehicle: Vehicle
		match spot[1]:
			"coupe", "truck", "army_truck": vehicle = Car.new()
			"rickshaw": vehicle = Rickshaw.new()
			"heli": vehicle = Helicopter.new()
			_: vehicle = Boat.new()
		vehicle.name = spot[0]
		vehicle.kind = spot[1]
		var y := Terrain.current.height_at(spot[2], spot[3]) + 0.15 if not vehicle is Boat else Water.LEVEL
		vehicle.position = Vector3(spot[2], y, spot[3])
		vehicle.rotation.y = deg_to_rad(spot[4])
		if vehicle is Helicopter:
			_add_pad(vehicle.position - Vector3.UP * 0.15)
		add_child(vehicle)
	var camp := get_parent().find_child(CAMP_PAD, true, false) as Node3D
	if camp:
		var vehicle := Helicopter.new()
		vehicle.name = "CampHeli"
		vehicle.transform = Transform3D(Basis(Vector3.UP, camp.global_rotation.y), camp.global_position + Vector3.UP * 0.15)
		_add_pad(camp.global_position)
		add_child(vehicle)


func _add_pad(at: Vector3) -> void:
	var pad := Helipad.new()
	pad.position = at
	add_child(pad)

