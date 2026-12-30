"""Makes the axe and the pick from nothing, as .blend files. Only needed once, or to start over: it REPLACES
art/blender/axe.blend and pick.blend, with whatever was changed in them by hand. Then run export.py.

    blender -b -P tools/blender/make_tools.py        (or: python make_tools.py, with "pip install bpy")

The grip is at the origin, the haft goes up (z), and the edge points forward (y). Metres, but made for in front of
one's eyes: about two thirds of life size. The game makes it larger in the hands of workers.
"""
import math
import os
import sys

import bpy  # First: it brings bmesh along.
import bmesh

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WOOD, LEATHER, IRON, EDGE = range(4)
# Name, colour as one sees it, roughness, how much of a metal.
MATERIALS = [("Wood", (0.47, 0.31, 0.18), 0.75, 0.0), ("Leather", (0.27, 0.17, 0.11), 0.9, 0.0),
             ("Iron", (0.27, 0.28, 0.31), 0.55, 0.45), ("Edge", (0.72, 0.75, 0.79), 0.3, 0.55)]


def linear(value):
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def start():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"


def finish(name, bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for title, color, rough, metal in MATERIALS:
        material = bpy.data.materials.new(title)
        material.use_nodes = True
        shader = material.node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = (*[linear(c) for c in color], 1.0)
        shader.inputs["Roughness"].default_value = rough
        shader.inputs["Metallic"].default_value = metal
        material.diffuse_color = (*color, 1.0)
        mesh.materials.append(material)
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(thing)
    bpy.context.view_layer.objects.active = thing
    thing.select_set(True)
    folder = os.path.join(ROOT, "art", "blender")
    os.makedirs(folder, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(folder, name.lower() + ".blend"))
    print(name, sum(len(p.vertices) - 2 for p in mesh.polygons), "triangles")


def loft(bm, rings, material, smooth, closed=True):
    """Skin over rings of points, each as long as the others."""
    made = [[bm.verts.new(p) for p in ring] for ring in rings]
    count = len(made[0])
    for low, high in zip(made, made[1:]):
        for i in range(count):
            j = (i + 1) % count
            face = bm.faces.new((low[i], low[j], high[j], high[i]))
            face.material_index = material
            face.smooth = smooth
    if closed:
        for ring in (made[0], made[-1]):
            bm.faces.new(ring).material_index = material


def ellipse(middle, wide, deep, sides=10):
    x, y, z = middle
    return [(x + math.cos(math.tau * i / sides) * wide, y + math.sin(math.tau * i / sides) * deep, z) for i in range(sides)]


def haft(bm, spine, sides=10):
    """From points of (height, forward, half width, half depth)."""
    loft(bm, [ellipse((0, f, h), w, d, sides) for h, f, w, d in spine], WOOD, True)


def wrap(bm, low, high, turns, wide, deep):
    """Leather around the grip, a little thicker in the middle of each turn."""
    rings = []
    for i in range(turns * 2 + 1):
        more = 0.0032 if i % 2 else 0.0012
        rings.append(ellipse((0, 0, low + (high - low) * i / (turns * 2)), wide + more, deep + more))
    loft(bm, rings, LEATHER, False)


def axe():
    start()
    bm = bmesh.new()
    haft(bm, [(-0.262, -0.026, 0.013, 0.021), (-0.25, -0.022, 0.017, 0.028), (-0.215, -0.006, 0.0145, 0.022),
              (-0.12, 0.004, 0.0125, 0.0185), (0.0, 0.0, 0.0125, 0.0175), (0.14, -0.006, 0.0125, 0.0175),
              (0.28, -0.008, 0.013, 0.018), (0.40, -0.003, 0.0135, 0.019), (0.525, 0.0, 0.013, 0.019)])
    wrap(bm, -0.075, 0.075, 7, 0.0125, 0.0178)
    # The head: thick at the eye, thin and wide at the edge.
    sections = [  # forward, half thickness, lower end, upper end
        (-0.062, 0.0185, -0.031, 0.031), (-0.054, 0.0215, -0.036, 0.036), (-0.02, 0.0235, -0.036, 0.036),
        (0.022, 0.0225, -0.034, 0.034), (0.05, 0.0155, -0.033, 0.033), (0.09, 0.0115, -0.047, 0.040),
        (0.13, 0.0085, -0.077, 0.053), (0.153, 0.0062, -0.098, 0.063), (0.178, 0.0006, -0.110, 0.069)]
    heights = [0.0, 0.12, 0.3, 0.5, 0.7, 0.88, 1.0]
    middle = 0.462
    grids = []
    for side in (1, -1):
        grid = []
        for forward, thick, low, high in sections:
            row = []
            for v in heights:
                bow = (2 * v - 1) ** 2
                back = max(forward - 0.05, 0.0) * 0.27 * bow
                edge = thick * (1.0 - 0.22 * bow)
                row.append(bm.verts.new((side * edge, forward - back, middle + low + (high - low) * v)))
            grid.append(row)
        grids.append(grid)
        for i in range(len(sections) - 1):
            for j in range(len(heights) - 1):
                face = bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
                face.material_index = EDGE if i >= len(sections) - 2 else IRON
    right, left = grids
    last = len(heights) - 1
    for i in range(len(sections) - 1):
        for j in (0, last):
            face = bm.faces.new((right[i][j], right[i + 1][j], left[i + 1][j], left[i][j]))
            face.material_index = EDGE if i >= len(sections) - 2 else IRON
    for i in (0, len(sections) - 1):
        for j in range(last):
            bm.faces.new((right[i][j], right[i][j + 1], left[i][j + 1], left[i][j])).material_index = EDGE if i else IRON
    # A wedge holds it.
    loft(bm, [[(-0.004, -0.014, 0.520), (0.004, -0.014, 0.520), (0.004, 0.014, 0.520), (-0.004, 0.014, 0.520)],
              [(-0.003, -0.013, 0.531), (0.003, -0.013, 0.531), (0.003, 0.013, 0.531), (-0.003, 0.013, 0.531)]], IRON, False)
    finish("Axe", bm)


def pick():
    start()
    bm = bmesh.new()
    haft(bm, [(-0.272, 0.0, 0.0145, 0.019), (-0.262, 0.0, 0.0165, 0.022), (-0.2, 0.0, 0.0135, 0.0175), (0.0, 0.0, 0.0125, 0.0165),
              (0.25, 0.0, 0.013, 0.0175), (0.40, 0.0, 0.0155, 0.021), (0.505, 0.0, 0.019, 0.026), (0.515, 0.0, 0.0175, 0.0245)])
    wrap(bm, -0.075, 0.075, 7, 0.0125, 0.0168)
    # The head bends down to a point in front and to a narrow chisel behind.
    rings = []
    arc = [-1.0, -0.94, -0.8, -0.62, -0.42, -0.24, -0.1, 0.1, 0.24, 0.42, 0.62, 0.8, 0.93, 1.0]
    for s in arc:
        away = abs(s)
        forward = s * 0.262
        height = 0.478 - 0.088 * away ** 2.0
        slope = math.atan(-2 * 0.088 * s / 0.262)
        if away <= 0.1:
            wide, tall = 0.029, 0.029
        elif s > 0:
            size = 0.0195 * (1 - (away - 0.1) / 0.9) ** 0.75 + 0.0008
            wide, tall = size, size * 1.12
        else:
            wide = 0.0175 + 0.007 * max(away - 0.5, 0.0) * 2.0
            tall = 0.0215 * (1 - (away - 0.1) / 0.9) ** 0.8 + 0.0008
        ring = []
        for x, up in ((1, 0.45), (0.45, 1), (-0.45, 1), (-1, 0.45), (-1, -0.45), (-0.45, -1), (0.45, -1), (1, -0.45)):
            ring.append((x * wide, forward - math.sin(slope) * up * tall, height + math.cos(slope) * up * tall))
        rings.append(ring)
    loft(bm, rings[:3], EDGE, False)
    loft(bm, rings[2:-3], IRON, False)
    loft(bm, rings[-4:], EDGE, False)
    # Bands above and below the eye.
    for low in (0.437, 0.507):
        loft(bm, [ellipse((0, 0, low), 0.0225, 0.0285), ellipse((0, 0, low + 0.012), 0.0225, 0.0285)], IRON, False)
    finish("Pick", bm)


axe()
pick()
sys.stdout.flush()
