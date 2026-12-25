"""Writes the scene of the shared house or the lighthouse."""
import math
import pathlib

ISLAND = pathlib.Path(__file__).resolve().parent.parent
SCRIPTS = {"zone": "res://zones/zone.gd", "piece": "res://zones/home/piece.gd", "thing": "res://zones/home/thing.gd",
           "radio": "res://zones/home/radio.gd", "bonfire": "res://zones/home/bonfire.gd",
           "switch_lamp": "res://zones/home/switch_lamp.gd", "beam": "res://zones/lighthouse/beam.gd",
           "stair": "res://zones/lighthouse/stair.gd"}


def transform(pos, yaw=0.0, stretch=1.0):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    values = (c * stretch, 0, s, 0, 1, 0, -s * stretch, 0, c, *pos)
    return "Transform3D(%s)" % ", ".join(f"{round(v, 4):g}" for v in values)


class ZoneScene:
    def __init__(self, name, title, near):
        self.name, self.used = name, ["zone"]
        self.nodes = [f'[node name="{name.capitalize()}" type="Node3D"]\nscript = ExtResource("zone")\ntitle = "{title}"\nnear_distance = {near}\n',
                      '[node name="Near" type="Node3D" parent="."]\n']

    def _node(self, name, kind, parent, lines, script=None):
        head = [f'[node name="{name}" type="{kind}" parent="{parent}"]', *lines]
        if script:
            if script not in self.used:
                self.used.append(script)
            head.append(f'script = ExtResource("{script}")')
        self.nodes.append("\n".join(head))

    def piece(self, name, model, x=0.0, y=0.0, z=0.0, yaw=0.0, see=0, near=False, copies=(), surface=""):
        lines = [] if copies else ["transform = " + transform((x, y, z), yaw)]
        self._node(name, "Node3D", "Near" if near else ".", lines, "piece")
        self.nodes[-1] += f'\nmodel = "{model}"'
        if surface:
            self.nodes[-1] += f'\nsurface = &"{surface}"'
        if copies:
            self.nodes[-1] += "\ncopies = Array[Transform3D]([%s])" % ", ".join(transform(p, a, s) for p, a, s in copies)
        if see:
            self.nodes[-1] += f"\nsee_range = {float(see)}"
        self.nodes[-1] += "\n"

    def fence(self, model, points, step=2.0, ground=lambda x, z: 0.0):
        """Segments laid end to end along a line of (x, z)."""
        places = []
        for (ax, az), (bx, bz) in zip(points, points[1:]):
            length = math.dist((ax, az), (bx, bz))
            n = max(1, round(length / step))
            yaw = math.degrees(math.atan2(az - bz, bx - ax))
            for i in range(n):
                t = (i + 0.5) / n
                x, z = ax + (bx - ax) * t, az + (bz - az) * t
                places.append(((x, ground(x, z), z), yaw, length / n / step))
        self.count = getattr(self, "count", 0) + 1
        self.piece(f"{model.split('/')[-1]}_{self.count}", model, see=110, copies=places)

    def thing(self, name, pos, size, prompt, script="thing", extra=(), yaw=0.0):
        lines = ["transform = " + transform(pos, yaw)]
        self._node(name, "Area3D", ".", lines, script)
        self.nodes[-1] += "\n" + "\n".join([f'prompt = "{prompt}"', "size = Vector3(%g, %g, %g)" % size, *extra]) + "\n"

    def node(self, name, script, pos=(0, 0, 0), kind="Node3D"):
        self._node(name, kind, ".", ["transform = " + transform(pos)], script)
        self.nodes[-1] += "\n"

    def group(self, name):
        self._node(name, "Node3D", ".", [])
        self.nodes[-1] += "\n"

    def marker(self, name, pos, yaw=0.0, parent="."):
        self._node(name, "Marker3D", parent, ["transform = " + transform(pos, yaw)])
        self.nodes[-1] += "\n"

    def tree(self, kind, x, z, y=0.0):
        self.count = getattr(self, "count", 0) + 1
        self.marker(f"Tree_{kind}_{self.count}", (x, y, z))

    def save(self):
        head = ["[gd_scene format=3]\n"]
        head += [f'[ext_resource type="Script" path="{SCRIPTS[k]}" id="{k}"]' for k in self.used]
        path = ISLAND / "zones" / self.name / f"{self.name}.tscn"
        path.write_text("\n".join(head) + "\n\n" + "\n".join(self.nodes), encoding="utf-8", newline="\n")
