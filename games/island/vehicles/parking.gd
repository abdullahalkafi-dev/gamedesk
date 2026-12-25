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
## Cars for everybody: beside the start, at every place and along the long roads. [name, x, z, heading]
const CARS := [
	["Start1", -39.5, 17.0, 30.0], ["Start2", -26.0, 16.0, -30.0], ["Start3", -40.0, 10.5, 30.0],
	["Start4", -23.0, 20.5, -60.0], ["Bazaar1", -94.7, 103.3, -20.0], ["Bazaar2", -138.4, 28.8, 48.0],
	["BazaarEast1", 55.6, 32.5, 94.0], ["BazaarEast2", 49.5, 27.7, -90.0], ["Race1", 60.0, 36.0, 180.0],
	["Race2", 54.9, 40.6, -90.0], ["Home1", 48.9, -129.6, -12.0], ["Home2", 57.5, -140.3, 167.0],
	["Japan1", -324.7, -260.6, -174.0], ["Japan2", -334.8, -259.4, 6.0], ["Japan3", -324.0, -248.5, -177.0],
	["JapanNorth1", -183.2, -395.3, 111.0], ["Bangla1", -243.5, 341.4, -45.0], ["Bangla2", -236.5, 348.6, 135.0],
	["BanglaNorth1", -170.4, 505.7, -110.0], ["BanglaNorth2", -166.3, 517.1, 68.0], ["Port1", 464.3, 113.0, 66.0],
	["Port2", 456.8, 109.7, 66.0], ["Port3", 468.3, 103.8, -114.0], ["Camp1", 617.9, -369.0, -38.0],
	["Camp2", 623.9, -364.3, 142.0], ["Camp3", 622.0, -374.3, -37.0], ["Mansion1", -658.5, 62.2, 100.0],
	["Mansion2", -659.7, 55.7, -80.0], ["School1", -640.1, -102.2, 153.0], ["School2", -646.0, -105.1, -27.0],
	["Shrine1", -340.6, -487.0, -90.0], ["Shrine2", -329.0, -492.0, 90.0], ["Pagoda1", 285.9, -370.1, 70.0],
	["Pagoda2", 311.5, -359.6, 67.0], ["Onsen1", 369.2, -520.9, -14.0], ["Onsen2", 375.6, -519.3, 166.0],
	["Lighthouse1", 695.1, 650.5, -92.0], ["Lighthouse2", 687.1, 650.2, -91.0], ["Lighthouse3", 694.9, 659.5, 88.0],
	["RoadNorth", -206.7, -43.5, 30.0], ["RoadSouth", -129.5, 197.7, -27.0], ["RoadPort", 207.2, 27.3, 83.0],
	["RoadRingN1", -62.7, -447.1, -88.0], ["RoadRingN2", 79.1, -425.0, 79.0], ["RoadRingN3", 418.7, -301.9, 55.0],
	["RoadRingN4", 532.2, -207.4, -140.0], ["RoadRingN5", 599.0, -78.4, 18.0], ["RoadRingS1", -43.3, 548.8, 87.0],
	["RoadRingS2", 105.2, 547.0, -94.0], ["RoadRingS3", 243.4, 572.7, -105.0], ["RoadRingS4", 379.9, 608.1, -105.0],
	["RoadRingS5", 521.3, 642.2, -101.0], ["RoadQuay1", 460.4, 257.5, 170.0], ["RoadQuay2", 452.5, 396.5, -5.0],
	["RoadForest1", -335.3, -0.1, -108.0], ["RoadForest2", -479.0, 1.0, 118.0], ["RoadCove", 739.5, -289.9, 40.0],
	["RoadSwamp1", -468.0, 467.4, -127.0], ["RoadSwamp2", -583.8, 380.7, -132.0], ["RoadSwamp3", -672.7, 272.2, -148.0],
	["RoadSchool1", -431.0, -346.3, -66.0], ["RoadSchool2", -573.4, -254.5, 137.0],
]
## Kinds take turns down the list, so every place has a different one close by.
const KINDS := ["coupe", "jeep", "cng", "sedan", "kei"]
const WAKE_NEAR := 6.0                            # metres round a moving vehicle that dozing ones join the physics again

var _look := 0.0


func _ready() -> void:
	var help := VehicleHelp.new()
	help.name = "Help"
	add_child(help)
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
	for i in CARS.size():
		var spot: Array = CARS[i]
		var car := Car.new()
		car.name = spot[0]
		car.kind = KINDS[i % KINDS.size()]
		car.position = Vector3(spot[1], Terrain.current.height_at(spot[1], spot[2]) + 0.3, spot[2])
		car.rotation.y = deg_to_rad(spot[3])
		add_child(car)
		if car.kind != "cng":                     # they are all green
			car.set_paint(i * 5 + 3)              # neighbours in the list get far apart colours


## Dozing vehicles do nothing themselves. Here they are woken before a moving one reaches them,
## and the host sends the abandoned ones back.
func _physics_process(delta: float) -> void:
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.2
	var all := get_tree().get_nodes_in_group("vehicles")
	var movers := all.filter(func(v: Vehicle) -> bool: return (v.driver_taken() or v.pilot.is_valid()) and v.current_velocity().length() > 0.5)
	for vehicle: Vehicle in all:
		if not vehicle.dozing():
			continue
		for mover: Vehicle in movers:
			if mover.global_position.distance_to(vehicle.global_position) < WAKE_NEAR + mover.current_velocity().length() * 0.4:
				vehicle.wake()
		if multiplayer.is_server() and vehicle.global_position.distance_to(vehicle.parking_place.origin) >= Vehicle.LOST_MOVED:
			vehicle.find_lost(0.2)


func _add_pad(at: Vector3) -> void:
	var pad := Helipad.new()
	pad.position = at
	add_child(pad)

