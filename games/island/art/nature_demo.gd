extends Node3D
## Test stand for the plants. Options: show=id,id gap=8 | grove=<count> | bench=1


func _ready() -> void:
	var args := {"show": "sakura_old", "gap": "12"}
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	var ids: PackedStringArray = args.show.split(",")
	for i in ids.size():
		var node := MeshInstance3D.new()
		node.mesh = Plants.mesh(ids[i], int(args.get("level", "0")))
		node.position.x = (i - (ids.size() - 1) * 0.5) * float(args.gap)
		add_child(node)
