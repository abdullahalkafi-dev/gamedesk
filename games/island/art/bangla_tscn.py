"""Writes Godot scene files: models with their colliders, doors, lamps and markers."""
import json, math, pathlib, re

ISLAND = pathlib.Path(__file__).resolve().parent.parent
DOOR_SIZE = (1.1, 2.14, 0.07)


def num(v):
    return f"{v:.4f}".rstrip("0").rstrip(".") if abs(v) > 1e-5 else "0"


def vec(p):
    return f"Vector3({', '.join(map(num, p))})"


def transform(pos, yaw=0.0, basis=None, scale=1.0):
    """basis: three rows, already in Godot axes. yaw turns about +Y."""
    if basis is None:
        c, s = math.cos(yaw), math.sin(yaw)
        basis = ((c, 0, s), (0, 1, 0), (-s, 0, c))
    rows = [num(v * scale) for row in basis for v in row]
    return f"Transform3D({', '.join(rows + [num(v) for v in pos])})"


def godot(p):
    """Blender (x, y, z up) to Godot (x, y up, z)."""
    return (p[0], p[2], -p[1])


def godot_basis(b):
    swap = lambda m, i: (m[i][0], m[i][2], -m[i][1])
    return (swap(b, 0), swap(b, 2), tuple(-v for v in swap(b, 1)))


def turn(p, yaw):
    c, s = math.cos(yaw), math.sin(yaw)
    return (p[0] * c + p[2] * s, p[1], -p[0] * s + p[2] * c)


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def model_path(name):
    for zone in ("bangla", "bazaar"):
        if (ISLAND / "zones" / zone / "models" / f"{name}.glb").exists():
            return f"res://zones/{zone}/models/{name}.glb"
    raise FileNotFoundError(name)


def meta(name):
    return json.loads((ISLAND / model_path(name)[6:].replace(".glb", ".json")).read_text())


class Scene:
    def __init__(self, root, script="res://zones/zone.gd", **props):
        self.ext, self.subs, self.nodes, self.counts = {}, {}, [], {}
        head = f'[node name="{root}" type="Node3D"]\nscript = {self.resource(script, "Script")}\n'
        self.nodes.append(head + "".join(f"{k} = {v}\n" for k, v in props.items()))
        self.groups = set()
        self.lamps = 0

    def resource(self, path, kind):
        if path not in self.ext:
            self.ext[path] = (kind, str(len(self.ext) + 1))
        return f'ExtResource("{self.ext[path][1]}")'

    def box(self, size):
        key = vec(size)
        if key not in self.subs:
            self.subs[key] = f"box{len(self.subs)}"
        return f'SubResource("{self.subs[key]}")'

    def name(self, base):
        self.counts[base] = self.counts.get(base, 0) + 1
        return f"{base}_{self.counts[base]}"

    def node(self, name, parent, kind=None, instance=None, **props):
        head = f'[node name="{name}" parent="{parent}"'
        head += f' type="{kind}"]' if kind else (f" instance={instance}]" if instance else "]")
        self.nodes.append(head + "\n" + "".join(f"{k} = {v}\n" for k, v in props.items()))
        return name if parent == "." else f"{parent}/{name}"

    def group(self, path):
        """Makes the plain nodes along a path such as Near/Furniture."""
        parent = "."
        for part in path.split("/"):
            full = part if parent == "." else f"{parent}/{part}"
            if full not in self.groups:
                self.groups.add(full)
                script = {"script": self.resource("res://zones/bangla/lamps.gd", "Script")} if part == "Lamps" else {}
                self.node(part, parent, "Node3D", **script)
            parent = full
        return parent

    def body(self, name, parent, colliders, pos=(0, 0, 0), yaw=0.0):
        body = self.node(name, parent, "StaticBody3D", transform=transform(pos, yaw), collision_mask=0)
        for i, c in enumerate(colliders):
            size = (c["size"][0], c["size"][2], c["size"][1])
            self.node(f"Shape{i}", body, "CollisionShape3D", transform=transform(godot(c["pos"]), basis=godot_basis(c["basis"])), shape=self.box(size))
        return body

    def lamp(self, pos, color, energy, reach, outdoor=False):
        self.lamps += 1
        self.node(f"{'Street' if outdoor else 'Lamp'}{self.lamps}", self.group("Near/Lamps"), "OmniLight3D", transform=transform(pos),
                  light_color=f"Color({color[0]}, {color[1]}, {color[2]}, 1)", light_energy=energy, omni_range=reach,
                  distance_fade_enabled="true", distance_fade_begin=45.0, distance_fade_length=15.0)

    def marker(self, name, pos, yaw=0.0, parent="Markers"):
        self.node(name, self.group(parent), "Marker3D", transform=transform(pos, yaw))

    def use(self, name, parent, pos, size, prompt, states=0, yaw=0.0):
        area = self.node(name, parent, "Area3D", transform=transform(pos, yaw), script=self.resource("res://core/interactable.gd", "Script"),
                         prompt=f'"{prompt}"', states=states)
        self.node("Shape", area, "CollisionShape3D", shape=self.box(size))
        return area

    def place(self, model, x, z, yaw_deg=0.0, parent="Buildings", y=0.0, far=0.0, solid=True, lamps=True):
        """Puts a model with everything its file says belongs to it. far: stops being drawn beyond this distance."""
        yaw = math.radians(yaw_deg)
        pos = (x, y, z)
        data = meta(model)
        name = self.name(model)
        inst = self.node(name, self.group(parent), instance=self.resource(model_path(model), "PackedScene"), transform=transform(pos, yaw))
        if far:
            self.node(model, inst, visibility_range_end=far, visibility_range_end_margin=4.0)
        at = lambda p: add(turn(godot(p), yaw), pos)
        if solid and data["colliders"]:
            self.body(f"{name}_body", parent, data["colliders"], pos, yaw)
        for light in data["lights"] if lamps else ():
            self.lamp(at(light["pos"]), light["color"], light["energy"], light["range"], light["outdoor"])
        for spot in data["spots"]:
            if spot["name"].startswith(("Tree_", "Spawn_", "Seat")):
                self.marker(self.name(spot["name"]), at(spot["pos"]), yaw + spot["yaw"])
        for door in data["doors"]:
            self.door(self.name("Door"), at(door["pos"]), yaw + door["yaw"], door["leaf"], door["angle"], door["prompt"])
        return name

    def door(self, name, pos, yaw, leaf, angle, prompt):
        root = self.node(name, self.group("Doors"), "Node3D", transform=transform(pos, yaw), script=self.resource("res://zones/bangla/door.gd", "Script"),
                         open_angle=angle)
        hinge = self.node("Hinge", root, "Node3D")
        self.node("Leaf", hinge, instance=self.resource(model_path(leaf), "PackedScene"))
        body = self.node("Body", hinge, "AnimatableBody3D", sync_to_physics="false", collision_mask=0)
        w, h, d = DOOR_SIZE
        self.node("Shape", body, "CollisionShape3D", transform=transform((w / 2, h / 2, 0)), shape=self.box(DOOR_SIZE))
        self.use("Use", root, (w / 2, 1.1, 0), (w, 1.8, 0.5), prompt, 2)

    def save(self, path):
        lines = [f"[gd_scene load_steps={len(self.ext) + len(self.subs) + 1} format=3]\n"]
        lines += [f'[ext_resource type="{kind}" path="{p}" id="{i}"]' for p, (kind, i) in self.ext.items()]
        lines += [f'\n[sub_resource type="BoxShape3D" id="{i}"]\nsize = {size}' for size, i in self.subs.items()]
        (ISLAND / path).write_text("\n".join(lines) + "\n\n" + "\n".join(self.nodes), encoding="utf-8")


def write_imports():
    """Points the materials inside every model at the shared Godot materials."""
    changed = 0
    for zone in ("bangla", "bazaar"):
        for glb in sorted((ISLAND / "zones" / zone / "models").glob("*.glb")):
            names = json.loads(glb.with_suffix(".json").read_text())["materials"]
            mats = {n: {"use_external/enabled": True, "use_external/path": f"res://zones/bangla/materials/{n}.tres"} for n in names}
            target = glb.with_name(glb.name + ".import")
            old = target.read_text() if target.exists() else ""
            if set(re.findall(r'use_external/path": "res://zones/bangla/materials/(\w+)\.tres"', old)) == set(names):
                continue
            target.write_text('[remap]\n\nimporter="scene"\ntype="PackedScene"\n\n[params]\n\n_subresources=' + json.dumps({"materials": mats}) + "\n")
            changed += 1
    print("import settings written:", changed)
