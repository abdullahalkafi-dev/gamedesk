class_name VehicleList
## Every vehicle: its model, its size and how it drives. A new vehicle is one more entry here.
## Lengths in metres, mass in kg. Wheel positions are the hub centres of the model.

const ALL := {
	"coupe": {
		"title": "Retro Sports Coupe", "model": "res://vehicles/models/retro_coupe.glb",
		"wheels": {"FL": Vector3(0.79, 0.345, 1.25), "FR": Vector3(-0.79, 0.345, 1.25), "RL": Vector3(0.795, 0.355, -1.25), "RR": Vector3(-0.795, 0.355, -1.25)},
		"mass": 1180.0, "center": Vector3(0, 0.32, -0.02),
		"boxes": [[Vector3(0, 0.55, 0), Vector3(1.72, 0.55, 4.15)], [Vector3(0, 0.98, -0.25), Vector3(1.25, 0.45, 1.9)]],
		"rest": 0.15, "travel": 0.16, "stiffness": 55.0, "settle": 0.0755, "damping": [3.6, 4.6], "spring_max": 16000.0,
		"up": 0.09, "down": 0.10,
		"grip": [1.65, 1.80], "slide_grip": 0.95, "all_wheel_drive": false,
		"power": 235000.0, "force": 8600.0, "brake": 24.0, "handbrake": 32.0, "hold": 8.0,
		"drag": 0.85, "roll_drag": 14.0, "press": 1.1, "steer": [31.0, 5.0], "steer_speed": [2.6, 1.0], "rear_steer": 0.0,
		"wheel_turn": 9.0, "corner": 9.0, "gears": [45, 80, 120, 165, 210],
		"kit": [["OPTION_body_kit"], ["OPTION_stock_trim"], "Body kit on", "Stock look"], "wing": ["OPTION_wing"],
		"paint": 0, "lamps": Vector3(0.605, 1.05, 2.12), "lamp_tilt": -5.0, "bar": "",
		"view": {"back": 6.0, "high": 2.05, "low_back": 4.7, "low_high": 0.95, "look": 0.95, "low_look": 0.75,
			"hood": Vector3(0, 1.12, 0.62), "wheel": Vector3(1.75, 0.62, -1.9), "wheel_look": Vector3(0.75, 0.55, 2.2), "size": 3.6},
		"dust": [Vector3(0.8, 0.12, -1.45), 1.0],
		"driver": {"hips": Vector3(0.315, 0.545, -0.155), "scale": 0.80, "rim": 0.155, "upright": 0.0, "feet": []}},
	"truck": {
		"title": "Monster Truck", "model": "res://vehicles/models/monster_truck.glb",
		"wheels": {"FL": Vector3(1.25, 0.83, 1.75), "FR": Vector3(-1.25, 0.83, 1.75), "RL": Vector3(1.25, 0.83, -1.75), "RR": Vector3(-1.25, 0.83, -1.75)},
		"mass": 4600.0, "center": Vector3(0, 0.62, 0.05),
		"boxes": [[Vector3(0, 1.80, 0), Vector3(1.95, 0.95, 5.7)], [Vector3(0, 2.65, -0.3), Vector3(1.6, 0.9, 2.2)], [Vector3(0, 1.0, 0), Vector3(3.3, 0.5, 4.4)]],
		"rest": 0.48, "travel": 0.46, "stiffness": 17.0, "settle": 0.24, "damping": [1.15, 1.9], "spring_max": 120000.0,
		"up": 0.28, "down": 0.28,
		"grip": [1.02, 1.10], "slide_grip": 0.70, "all_wheel_drive": true,
		"power": 900000.0, "force": 29000.0, "brake": 82.0, "handbrake": 125.0, "hold": 34.0,
		"drag": 4.2, "roll_drag": 60.0, "press": 1.5, "steer": [22.0, 5.0], "steer_speed": [1.7, 0.7], "rear_steer": 0.75,
		"wheel_turn": 14.0, "corner": 6.5, "gears": [35, 65, 100, 135, 170],
		"kit": [["OPTION_graphics", "OPTION_graphics_door_L", "OPTION_graphics_door_R"], [], "Flames on", "Plain paint"], "wing": [],
		"paint": 2, "lamps": Vector3(0.66, 1.85, 2.95), "lamp_tilt": -8.0, "bar": "LAMP_BAR",
		"view": {"back": 9.6, "high": 3.9, "low_back": 7.8, "low_high": 1.5, "look": 1.9, "low_look": 1.8,
			"hood": Vector3(0, 3.35, 0.85), "wheel": Vector3(3.3, 1.5, -4.0), "wheel_look": Vector3(1.0, 1.35, 2.6), "size": 6.6},
		"dust": [Vector3(1.25, 0.2, -2.1), 2.0],
		"driver": {"hips": Vector3(0.42, 1.99, -0.26), "scale": 1.0, "rim": 0.185, "upright": 18.0, "feet": ["PEDAL_L", "PEDAL_R"]}},
	"rickshaw": {"title": "Cycle Rickshaw", "model": "res://vehicles/models/rickshaw.glb",
		"mass": 280.0, "max_speed": 5.0},
	"nouka": {"title": "Nouka", "model": "res://vehicles/models/nouka.glb",
		"mass": 520.0, "force": 600.0, "drag": 85.0, "motor": false},
	"heli": {"title": "Light Helicopter", "mass": 1900.0},
	"motor_boat": {"title": "Motor Boat", "model": "res://vehicles/models/motor_boat.glb",
		"mass": 650.0, "force": 3000.0, "drag": 38.0, "motor": true},
}

