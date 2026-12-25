"""Writes the two zone scenes and the import settings of their models.

python bangla_scenes.py
"""
import pathlib, sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bangla_tscn, bangla_village_scene, bangla_bazaar_scene

if __name__ == "__main__":
    bangla_tscn.write_imports()
    bangla_village_scene.write()
    bangla_bazaar_scene.write()
