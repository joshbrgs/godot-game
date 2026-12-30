"""Builds Skarnhold's booby traps in Blender: the pit with stakes laid on roads, and the line strung between two trees with
the spiked log that hangs above it (see systems/trap_system.gd, which sets them out).

Run inside Blender with this folder on sys.path:

    import traps; traps.build_all("<project>")

Each model is saved as art/blender/<name>.blend and exported to art/models/nature/<name>.glb; bake those with
tools/bake_blender_model.gd. Conventions as in siege.py: metres, z = 0 is the ground, the game's x is Blender's x.
- pit_trap: the middle of the pit at the origin, about a metre across each way.
- trip_line: from x = -1 to 1, stretched along x to reach from one tree to the other; keep its ends bare.
- hanging_log: lies along x with its middle at the origin; its ropes go up 3.4 m (TrapSystem.ROPE) to where it hangs.
"""

import math
import os
import random

import bpy
from mathutils import Vector

import siege
from siege import ball, box, rod, sheet

siege.PALETTE.update({
    "earth": ("3a2c1f", "PLAIN", False, 0.95, 0.0),
    "dark_earth": ("1c150f", "PLAIN", False, 0.95, 0.0),
    "clod": ("5a4a36", "PLAIN", False, 0.95, 0.0),
    "leaves": ("5d6b2e", "PLAIN", False, 0.9, 0.0),
    "dry_leaves": ("8a6a33", "PLAIN", False, 0.9, 0.0),
    "bark": ("3f2e20", "WOOD", False, 0.9, 0.0),
    "twine": ("b59a6a", "PLAIN", False, 0.9, 0.0),
})


def pit_trap(M):
    """A pit full of sharpened stakes, half covered by a lattice of branches and leaves; a rag in the owner's colour on a
    twig tells them where it is."""
    rnd = random.Random(7)
    # The hole: dark earth going down, so that it reads as deep from above, with the stakes in it.
    rod("hole", (0, 0, 0.005), (0, 0, 0.02), 0.95, M["dark_earth"], 14)
    rod("hole_edge", (0, 0, 0.0), (0, 0, 0.035), 1.02, M["earth"], 14, r2=0.9)
    for i in range(14):
        a = i * math.tau / 14 + rnd.uniform(-0.1, 0.1)
        r = 1.05 + rnd.uniform(-0.04, 0.06)
        ball(f"clod_{i}", 0.13 + rnd.uniform(0, 0.06), (r * math.cos(a), r * math.sin(a), 0.03), M["clod"] if i % 3 else M["earth"], 1,
             scale=(1.3, 1.0, 0.45))
    for i in range(11):
        a, r = i * 2.4, 0.26 * math.sqrt(i + 0.5)
        foot = Vector((r * math.cos(a), r * math.sin(a), 0.02))
        lean = Vector((rnd.uniform(-0.08, 0.08), rnd.uniform(-0.08, 0.08), 1)).normalized()
        tall = rnd.uniform(0.34, 0.5)
        rod(f"stake_{i}", foot, foot + lean * tall * 0.75, 0.045, M["light_wood"], 5)
        rod(f"stake_tip_{i}", foot + lean * tall * 0.75, foot + lean * tall, 0.045, M["wood"], 5, r2=0.0)
    # Branches laid across, some of them broken through, with leaves over them.
    for i in range(6):
        y = -0.75 + i * 0.3
        a = math.radians(rnd.uniform(-14, 14))
        half = math.sqrt(max(1.15 ** 2 - y * y, 0.2))
        d = Vector((math.cos(a), math.sin(a), 0)) * half
        if i == 2:  # This one snapped and hangs into the pit.
            rod(f"branch_{i}a", Vector((-half, y, 0.1)), Vector((-0.1, y + 0.05, -0.02)), 0.025, M["dark_wood"], 4)
            rod(f"branch_{i}b", Vector((half, y, 0.1)), Vector((0.25, y - 0.05, 0.0)), 0.025, M["dark_wood"], 4)
            continue
        rod(f"branch_{i}", Vector((0, y, 0.1)) - d, Vector((0, y, 0.1)) + d, 0.028, M["dark_wood"], 4)
    for i in range(4):
        x = -0.6 + i * 0.4
        rod(f"cross_{i}", (x, -0.95, 0.12), (x + 0.1, 0.95, 0.12), 0.018, M["wood"], 4)
    for i in range(26):
        a, r = i * 2.4, 0.2 * math.sqrt(i + 0.5)
        if 0.25 < r < 0.55 and -0.2 < r * math.sin(a) < 0.35:
            continue  # Where the branch broke, the stakes show through.
        at = Vector((r * math.cos(a), r * math.sin(a), 0.14))
        box(f"leaf_{i}", (0.2, 0.12, 0.015), at, M["leaves"] if i % 3 else M["dry_leaves"], rot=(rnd.uniform(-8, 8), rnd.uniform(-8, 8), math.degrees(a) * 1.7))
    rod("rag_twig", (0.95, 0.25, 0.0), (1.0, 0.27, 0.45), 0.012, M["dark_wood"], 4)
    sheet("rag", lambda u, v: Vector((1.0 + 0.01 * math.sin(u * 4), 0.27 + 0.16 * u, 0.44 - 0.1 * v - 0.04 * u * u)), 3, 2, M["team"])


def trip_line(M):
    """A cord from x = -1 to 1, sagging a little, with a tag in the owner's colour on it; leaves keep it from being seen."""
    points = [Vector((x, 0, 0.3 - 0.07 * (1 - x * x))) for x in (-1.0, -0.6, -0.2, 0.2, 0.6, 1.0)]
    for i in range(len(points) - 1):
        rod(f"cord_{i}", points[i], points[i + 1], 0.012, M["twine"], 4)
    box("tag", (0.04, 0.008, 0.13), (0.45, 0, 0.17), M["team"])
    rod("tag_tie", (0.45, 0, 0.24), (0.45, 0, 0.26), 0.012, M["twine"], 4)
    for k, x in enumerate((-0.35, 0.05, 0.7)):
        at = Vector((x, 0, 0.3 - 0.07 * (1 - x * x) + 0.01))
        box(f"leaf_{k}", (0.07, 0.11, 0.01), at + Vector((0, 0.04, 0)), M["leaves"], rot=(20 - 15 * k, 0, 30 * k))


def hanging_log(M):
    """A heavy log full of sharpened stakes, hung by two ropes that meet 3.4 m up, iron bands where they are tied."""
    rnd = random.Random(3)
    length, r = 1.8, 0.19
    rod("log", (-length / 2, 0, 0), (length / 2, 0, 0), r, M["bark"], 10, r2=r * 0.92)
    for s in (-1, 1):
        rod(f"end_{s}", (s * length / 2, 0, 0), (s * (length / 2 + 0.015), 0, 0), r * (0.95 if s < 0 else 0.87), M["light_wood"], 10)
    for k in range(4):
        x = -0.7 + k * 0.45
        rod(f"knot_{k}", (x, 0, 0), (x + 0.02, 0.0, 0.0), r + 0.015, M["dark_wood"], 10)
    for i in range(30):
        a = i * 2.4 + rnd.uniform(-0.2, 0.2)
        way = Vector((0, math.cos(a), math.sin(a)))
        x = -0.8 + i * 0.055
        if abs(abs(x) - 0.55) < 0.07:
            continue  # Not where the bands are.
        at = Vector((x, 0, 0)) + way * (r - 0.01)
        rod(f"spike_{i}", at, at + way * 0.17, 0.028, M["light_wood"], 4)
        rod(f"spike_tip_{i}", at + way * 0.17, at + way * 0.26, 0.028, M["wood"], 4, r2=0.0)
    for s in (-0.55, 0.55):
        rod(f"band_{s}", (s - 0.04, 0, 0), (s + 0.04, 0, 0), r + 0.02, M["dark_iron"], 10)
        rod(f"ring_{s}", (s, 0, r + 0.02), (s, 0, r + 0.1), 0.03, M["iron"], 6)
        rod(f"rope_{s}", (s, 0, r + 0.08), (s * 0.3, 0, 3.4), 0.016, M["rope"], 4)
    rod("knot", (-0.2, 0, 3.38), (0.2, 0, 3.38), 0.03, M["rope"], 4)


MODELS = {"pit_trap": pit_trap, "trip_line": trip_line, "hanging_log": hanging_log}


def build(name, project=None):
    siege.clear()
    MODELS[name](siege.materials())
    if project:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(project, "art", "blender", f"{name}.blend"))
        bpy.ops.export_scene.gltf(filepath=os.path.join(project, "art", "models", "nature", f"{name}.glb"), export_format="GLB",
                                  export_apply=True, export_yup=True, export_extras=True)
    return len(bpy.data.objects)


def build_all(project):
    return {name: build(name, project) for name in MODELS}
