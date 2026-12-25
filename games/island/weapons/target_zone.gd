class_name TargetZone
extends StaticBody3D
## One hit area of a pop-up target; which part it is stands in the meta "part".


func take_hit(damage: int, part: StringName, direction: Vector3) -> bool:
	return (owner as RangeTarget).take_hit(damage, part, direction)
