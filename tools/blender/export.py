"""Writes art/blender/*.blend to art/models/tools/*.glb, which is what the game loads. Run it after changing one:

    blender -b -P tools/blender/export.py                    all of them
    blender -b -P tools/blender/export.py -- axe             just that one

or in Blender itself: File > Export > glTF 2.0, as a .glb with "+Y Up" on, over the one that is there.
"""
import os
import sys

import bpy

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FROM = os.path.join(ROOT, "art", "blender")
TO = os.path.join(ROOT, "art", "models", "tools")
only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

for file in sorted(os.listdir(FROM)):
    name, kind = os.path.splitext(file)
    if kind != ".blend" or (only and name not in only):
        continue
    bpy.ops.wm.open_mainfile(filepath=os.path.join(FROM, file))
    bpy.ops.export_scene.gltf(filepath=os.path.join(TO, name + ".glb"), export_format="GLB", export_yup=True, export_apply=True,
                              export_animations=False, export_cameras=False, export_lights=False)
    print("exported", name)
