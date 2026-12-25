"""Download the CC0 Poly Haven assets listed below into assets_src/polyhaven (skips files that already match)."""
import concurrent.futures as cf, hashlib, json, pathlib, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets_src" / "polyhaven"
MODELS = """Barrel_01 barrel_03 concrete_road_barrier concrete_road_barrier_02 flood_lights industrial_wall_lamp
modular_industrial_pipes_01 old_military_crate old_tyre portable_generator rollershutter_door utility_box_02
exterior_aircon_unit metal_trash_can plastic_crate_02 wooden_military_crate""".split()
TEXTURES = "green_metal_rust rusty_metal_02 asphalt_02 concrete_floor_worn_001 corrugated_iron_02 concrete_wall_007 painted_metal_shutter".split()
HDRIS = ["industrial_sunset_02_puresky"]
RES = "2k"


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "asset-fetch/1.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


def files_for(name, kind):
    info = json.loads(get(f"https://api.polyhaven.com/files/{name}"))
    if kind == "model":
        g = info["gltf"][RES]["gltf"]
        yield f"{name}/{name}.gltf", g
        for rel, f in g["include"].items():
            yield f"{name}/{rel}", f
    elif kind == "texture":
        for m in ("Diffuse", "nor_gl", "arm"):
            yield f"{name}/{m.lower()}.jpg", info[m][RES]["jpg"]
    else:
        yield f"{name}.hdr", info["hdri"]["4k"]["hdr"]


def save(item):
    rel, f = item
    p = ROOT / rel
    if not (p.exists() and hashlib.md5(p.read_bytes()).hexdigest() == f["md5"]):
        data = get(f["url"])
        if hashlib.md5(data).hexdigest() != f["md5"]:
            raise RuntimeError(f"checksum mismatch: {rel}")
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(data)
    return p.stat().st_size


if __name__ == "__main__":
    jobs = [(n, "model") for n in MODELS] + [(n, "texture") for n in TEXTURES] + [(n, "hdri") for n in HDRIS]
    with cf.ThreadPoolExecutor(8) as ex:
        items = [i for r in ex.map(lambda j: list(files_for(*j)), jobs) for i in r]
        total = sum(ex.map(save, items))
    print(f"{len(items)} files, {total / 1048576:.0f} MB")
