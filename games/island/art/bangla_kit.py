"""Exports every model of the village and the bazaar.

blender -b --factory-startup -P bangla_kit.py -- [houses] [village] [shops] [square]
"""
import importlib, pathlib, sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from bangla_common import sign_uv

GROUPS = {"houses": "bangla_houses", "village": "bangla_village", "shops": "bangla_shops", "square": "bangla_square"}

wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for group in wanted or GROUPS:
    importlib.import_module(GROUPS[group]).build(sign_uv)
