"""Writes the zone scenes: models placed with the piece script, plant markers and moving things."""
import math
import pathlib

ISLAND = pathlib.Path(__file__).resolve().parent.parent
SCRIPTS = {"zone": "res://zones/zone.gd", "piece": "res://zones/japan/piece.gd", "spin": "res://zones/japan/spin.gd",
           "koi": "res://zones/japan/koi.gd", "torii": "res://zones/shrine/torii.gd", "steam": "res://zones/onsen/steam.gd"}


def transform(x, y, z, yaw=0.0, scale=1.0):
    c, s = math.cos(math.radians(yaw)) * scale, math.sin(math.radians(yaw)) * scale
    values = (c, 0, s, 0, scale, 0, -s, 0, c, x, y, z)
    return "Transform3D(%s)" % ", ".join(f"{round(v, 4):g}" for v in values)


class Scene:
    def __init__(self, name, title, near=160.0):
        self.name, self.used, self.count = name, ["zone"], {}
        self.nodes = [f'[node name="{name.capitalize()}" type="Node3D"]\nscript = ExtResource("zone")\ntitle = "{title}"\nnear_distance = {near}\n']
        self.nodes.append('[node name="Near" type="Node3D" parent="."]\n')

    def _name(self, stem):
        self.count[stem] = self.count.get(stem, 0) + 1
        return f"{stem}_{self.count[stem]}"

    def _script(self, key):
        if key not in self.used:
            self.used.append(key)
        return f'script = ExtResource("{key}")'

    def add(self, model, x=0.0, z=0.0, yaw=0.0, y=0.0, scale=1.0, near=False, see=0.0, copies=(), script="piece", extra=()):
        parent = "Near" if near else "."
        lines = [f'[node name="{self._name(model.split("/")[-1])}" type="Node3D" parent="{parent}"]']
        if not copies:
            lines.append("transform = " + transform(x, y, z, yaw, scale))
        lines.append(self._script(script))
        lines.append(f'model = "{model}"')
        if copies:
            lines.append("copies = Array[Transform3D]([%s])" % ", ".join(transform(*c) for c in copies))
        if see:
            lines.append(f"see_range = {see}")
        lines.extend(extra)
        self.nodes.append("\n".join(lines) + "\n")

    def node(self, stem, key, x=0.0, z=0.0, y=0.0, near=True, extra=()):
        lines = [f'[node name="{self._name(stem)}" type="Node3D" parent="{"Near" if near else "."}"]',
                 "transform = " + transform(x, y, z), self._script(key), *extra]
        self.nodes.append("\n".join(lines) + "\n")

    def marker(self, kind, x, z, y=0.0):
        self.nodes.append(f'[node name="{self._name("Tree_" + kind)}" type="Marker3D" parent="."]\ntransform = {transform(x, y, z)}\n')

    def save(self):
        head = ["[gd_scene format=3]\n"]
        head += [f'[ext_resource type="Script" path="{SCRIPTS[k]}" id="{k}"]' for k in self.used]
        path = ISLAND / "zones" / self.name / f"{self.name}.tscn"
        path.write_text("\n".join(head) + "\n\n" + "\n".join(self.nodes), encoding="utf-8", newline="\n")


def line(points, step, y=0.0, skip=()):
    """Places for segments laid end to end along a line of (x, z); skip = circles (x, z, r) left open."""
    places = []
    for (ax, az), (bx, bz) in zip(points, points[1:]):
        length = math.dist((ax, az), (bx, bz))
        n = max(1, round(length / step))
        yaw = math.degrees(math.atan2(-(bz - az), bx - ax))
        for i in range(n):
            t = (i + 0.5) / n
            x, z = ax + (bx - ax) * t, az + (bz - az) * t
            if not any(math.dist((x, z), (sx, sz)) < r for sx, sz, r in skip):
                places.append((x, y, z, yaw, length / n / step))
    return [(x, y_, z, yaw, s if abs(s - 1) > 0.08 else 1.0) for x, y_, z, yaw, s in places]
