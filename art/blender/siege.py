"""Builds Skarnhold's siege kit and caravan in Blender: the caravan, siege ladder, siege tower and steam cannon (units),
and the cauldron of boiling oil and the ballista tower (fittings on walls and ramparts).

Run inside Blender (the Blender MCP's run_python, or `blender -b --python art/blender/siege.py -- <project>`):

    ns = {"__name__": "siege"}; exec(open("<project>/art/blender/siege.py").read(), ns); ns["build_all"]("<project>")

Each model is saved as art/blender/<name>.blend and exported to art/models/<folder>/<name>.glb (see MODELS for the names); bake those with
tools/bake_blender_model.gd. Conventions: metres, z = 0 is the ground (for a fitting, the top of the wall or the
rampart's walkway), the front towards +Y (the game's -Z). Pieces of wood stay separate objects, so the grain the bake
gives them runs along each one.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Vector

# Materials ----------------------------------------------------------------------------------------------------

PALETTE = {
    # name: (hex, surface for shaders/model.gdshader, team colour, roughness, metallic)
    "wood": ("7a5735", "WOOD", False, 0.85, 0.0),
    "dark_wood": ("4e3724", "WOOD", False, 0.85, 0.0),
    "light_wood": ("a07a4c", "WOOD", False, 0.85, 0.0),
    "stone": ("85878a", "STONE", False, 0.9, 0.0),
    "pale_stone": ("a5a6a3", "STONE", False, 0.9, 0.0),
    "dark_stone": ("5d6066", "STONE", False, 0.9, 0.0),
    "canvas": ("d6ccb0", "CANVAS", False, 0.9, 0.0),
    "cloth": ("b9ad92", "CLOTH", False, 0.9, 0.0),
    "rope": ("a8996e", "ROPE", False, 0.9, 0.0),
    "hide": ("7a5238", "LEATHER", False, 0.8, 0.0),
    "dark_hide": ("55392a", "LEATHER", False, 0.8, 0.0),
    "leather": ("6b4a33", "LEATHER", False, 0.7, 0.0),
    "horn": ("dcd8cc", "PLAIN", False, 0.6, 0.0),
    "skin": ("c99a78", "PLAIN", False, 0.8, 0.0),
    "thatch": ("9c8350", "THATCH", False, 0.9, 0.0),
    "iron": ("7d858c", "IRON", False, 0.45, 0.8),
    "dark_iron": ("4b5157", "IRON", False, 0.5, 0.8),
    "steel": ("a7b0b8", "IRON", False, 0.35, 0.9),
    "bronze": ("a9793f", "PLAIN", False, 0.4, 0.85),
    "pale_bronze": ("c7975a", "PLAIN", False, 0.35, 0.85),
    "gold": ("d6a53c", "PLAIN", False, 0.35, 0.9),
    "ember": ("ffb347", "PLAIN", False, 0.6, 0.0),
    "oil": ("6e4a1c", "PLAIN", False, 0.2, 0.0),
    "hollow": ("1d1a18", "PLAIN", False, 0.9, 0.0),
    "team": ("e0e0e0", "PLAIN", True, 0.9, 0.0),
    "team_dark": ("bdbdbd", "PLAIN", True, 0.9, 0.0),
    "shingles": ("5e4c3b", "SHINGLES", False, 0.9, 0.0),
    "team_shingles": ("c4c4c4", "SHINGLES", True, 0.9, 0.0),
}


def _srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1.0]


def materials():
    made = {}
    for name, (hexcol, surface, team, rough, metal) in PALETTE.items():
        m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes.get("Principled BSDF")
        b.inputs["Base Color"].default_value = _srgb(hexcol)
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        m.diffuse_color = _srgb(hexcol)
        if team:
            m["skarnhold_team"] = True
        if surface != "PLAIN":
            m["skarnhold_surface"] = surface
        elif "skarnhold_surface" in m:
            del m["skarnhold_surface"]
        made[name] = m
    return made


# Shapes -------------------------------------------------------------------------------------------------------


def _from_bm(name, bm, material):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def box(name, size, at, material, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.rotate(bm, matrix=Euler([math.radians(a) for a in rot]).to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(at), verts=bm.verts)
    return _from_bm(name, bm, material)


def rod(name, a, b, r, material, seg=6, r2=None):
    a, b = Vector(a), Vector(b)
    d = b - a
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=d.length)
    bmesh.ops.rotate(bm, matrix=d.normalized().to_track_quat("Z", "Y").to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(a + b) / 2, verts=bm.verts)
    return _from_bm(name, bm, material)


def ball(name, r, at, material, sub=1, scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    bmesh.ops.scale(bm, vec=Vector(scale), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(at), verts=bm.verts)
    return _from_bm(name, bm, material)


def sheet(name, point, cols, rows, material, thickness=0.02):
    """A cloth surface through point(u, v) for u, v in [0, 1], given some thickness so it shows from both sides."""
    bm = bmesh.new()
    vs = {(c, r): bm.verts.new(point(c / cols, r / rows)) for c in range(cols + 1) for r in range(rows + 1)}
    for c in range(cols):
        for r in range(rows):
            bm.faces.new([vs[(c, r)], vs[(c + 1, r)], vs[(c + 1, r + 1)], vs[(c, r + 1)]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = _from_bm(name, bm, material)
    o.modifiers.new("Solidify", "SOLIDIFY").thickness = thickness
    return o


def wheel(name, centre, r, width, M, spokes=8, tyre=True):
    """A spoked wheel turning about x."""
    c = Vector(centre)
    seg = 12
    pts = [c + Vector((0, math.cos(a) * r * 0.88, math.sin(a) * r * 0.88)) for a in (2 * math.pi * k / seg for k in range(seg))]
    for k in range(seg):
        rod(f"{name}_felloe_{k}", pts[k], pts[(k + 1) % seg], r * 0.11, M["wood"], 4)
    if tyre:
        out = [c + Vector((0, math.cos(a) * r, math.sin(a) * r)) for a in (2 * math.pi * (k + 0.5) / seg for k in range(seg))]
        for k in range(seg):
            box(f"{name}_tyre_{k}", (width * 0.9, 2 * math.pi * r / seg + 0.01, 0.035), out[k], M["dark_iron"],
                rot=(math.degrees(2 * math.pi * (k + 0.5) / seg) + 90, 0, 0))
    for k in range(spokes):
        a = 2 * math.pi * k / spokes
        rod(f"{name}_spoke_{k}", c, c + Vector((0, math.cos(a) * r * 0.86, math.sin(a) * r * 0.86)), r * 0.06, M["light_wood"], 4)
    rod(f"{name}_hub", c - Vector((width * 0.75, 0, 0)), c + Vector((width * 0.75, 0, 0)), r * 0.2, M["dark_wood"], 8)
    rod(f"{name}_cap", c + Vector((width * 0.7 * (1 if c.x > 0 else -1), 0, 0)), c + Vector((width * 0.9 * (1 if c.x > 0 else -1), 0, 0)),
        r * 0.13, M["dark_iron"], 8)


def pyramid(name, base, half, height, material):
    """A four-sided roof standing on base (its middle), square to the axes."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=half * math.sqrt(2), radius2=0.0, depth=height)
    bmesh.ops.rotate(bm, matrix=Euler((0, 0, math.pi / 4)).to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(base) + Vector((0, 0, height / 2)), verts=bm.verts)
    return _from_bm(name, bm, material)


def parted(obj, part, pivot_y, pivot_z, swing):
    """Marks an object to move like ModelKit.moving(): about (pivot_y up, pivot_z along the game's z) by swing."""
    obj["skarnhold_part"] = part
    obj["skarnhold_pivot_y"] = float(pivot_y)
    obj["skarnhold_pivot_z"] = float(pivot_z)
    obj["skarnhold_swing"] = float(swing)
    return obj


def join(objects, name):
    """Joins objects that move together (a leg, a barrel), so they keep one part."""
    target = objects[0]
    kw = dict(active_object=target, object=target, selected_objects=objects, selected_editable_objects=objects)
    if bpy.context.window_manager.windows:
        kw["window"] = bpy.context.window_manager.windows[0]
    with bpy.context.temp_override(**kw):
        bpy.ops.object.join()
    target.name = name
    return target


def made_since(before):
    return [o for o in bpy.data.objects if o.name not in before]


# Units --------------------------------------------------------------------------------------------------------


def caravan(M):
    """An ox before a covered wagon, a driver on its bench and the owner's colours on its canvas."""
    # The ox. Its legs walk in diagonal pairs, each from its own hip.
    for x, y, part in ((-0.24, 1.75, "LEG_A"), (0.24, 1.75, "LEG_B"), (-0.24, 0.85, "LEG_B"), (0.24, 0.85, "LEG_A")):
        side = "L" if x < 0 else "R"
        before = {o.name for o in bpy.data.objects}
        rod("thigh", (x, y, 0.95), (x, y + 0.02, 0.42), 0.1, M["hide"], 6, r2=0.07)
        rod("shin", (x, y + 0.02, 0.44), (x, y, 0.1), 0.065, M["dark_hide"], 6, r2=0.06)
        rod("hoof", (x, y, 0.1), (x, y + 0.02, 0.0), 0.07, M["hollow"], 6)
        parted(join(made_since(before), f"ox_leg_{'front' if y > 1 else 'back'}_{side}"), part, 0.7, -y, 0.5)
    ball("ox_body", 0.5, (0, 1.3, 0.98), M["hide"], 2, scale=(0.78, 1.6, 0.78))
    ball("ox_hump", 0.3, (0, 1.72, 1.22), M["hide"], 1, scale=(1.0, 1.2, 0.7))
    ball("ox_belly", 0.3, (0, 1.2, 0.72), M["dark_hide"], 1, scale=(1.1, 2.0, 0.6))
    rod("ox_neck", (0, 1.85, 1.1), (0, 2.18, 0.98), 0.24, M["hide"], 8, r2=0.18)
    ball("ox_head", 0.2, (0, 2.32, 0.9), M["hide"], 1, scale=(0.95, 1.4, 1.0))
    ball("ox_muzzle", 0.14, (0, 2.52, 0.8), M["dark_hide"], 1, scale=(1.0, 0.8, 0.8))
    rod("ox_tail", (0, 0.52, 1.05), (0, 0.45, 0.45), 0.03, M["dark_hide"], 4)
    ball("ox_tuft", 0.06, (0, 0.45, 0.42), M["hollow"], 1)
    for s in (-1, 1):
        rod(f"ox_horn_base_{s}", (0.08 * s, 2.24, 1.06), (0.3 * s, 2.22, 1.12), 0.05, M["horn"], 5, r2=0.035)
        rod(f"ox_horn_tip_{s}", (0.3 * s, 2.22, 1.12), (0.4 * s, 2.28, 1.3), 0.035, M["horn"], 5, r2=0.005)
        ball(f"ox_ear_{s}", 0.06, (0.2 * s, 2.2, 0.98), M["hide"], 1, scale=(1.4, 0.5, 0.6))
        ball(f"ox_eye_{s}", 0.025, (0.14 * s, 2.4, 0.95), M["hollow"], 1)
    # The yoke over its neck, and the shafts back to the wagon.
    box("yoke", (0.95, 0.12, 0.12), (0, 1.9, 1.32), M["dark_wood"])
    for s in (-1, 1):
        rod(f"yoke_bow_{s}", (0.16 * s, 1.9, 1.3), (0.2 * s, 1.92, 0.95), 0.025, M["light_wood"], 4)
        rod(f"shaft_{s}", (0.46 * s, 1.85, 1.0), (0.46 * s, -0.1, 0.72), 0.045, M["wood"], 5)
        rod(f"trace_{s}", (0.4 * s, 1.88, 1.25), (0.46 * s, 1.6, 0.98), 0.015, M["rope"], 3)
    # The wagon.
    box("bed", (1.15, 2.1, 0.14), (0, -0.15, 0.62), M["wood"])
    for s in (-1, 1):
        box(f"side_{s}", (0.06, 2.1, 0.36), (0.56 * s, -0.15, 0.86), M["light_wood"])
        box(f"side_rail_{s}", (0.08, 2.14, 0.06), (0.57 * s, -0.15, 1.05), M["dark_wood"])
        for k, y in enumerate((-1.1, -0.15, 0.8)):
            box(f"stake_{s}_{k}", (0.08, 0.08, 0.5), (0.6 * s, y, 0.8), M["dark_wood"])
    for e, tag in ((-1, "back"), (1, "front")):
        box(f"end_{tag}", (1.1, 0.06, 0.32), (0, -0.15 + e * 1.03, 0.84), M["light_wood"])
    box("axle_front", (1.36, 0.1, 0.1), (0, 0.48, 0.42), M["dark_wood"])
    box("axle_back", (1.36, 0.1, 0.1), (0, -0.78, 0.42), M["dark_wood"])
    for x in (-0.68, 0.68):
        for y in (0.48, -0.78):
            wheel(f"wheel_{'L' if x < 0 else 'R'}_{'f' if y > 0 else 'b'}", (x, y, 0.42), 0.42, 0.12, M)

    # Canvas over five hoops, sagging a little between them, with two bands in the owner's colour.
    front, back = 0.78, -1.14

    def cover(u, v, lift=0.0):
        y = back + (front - back) * u
        r = 0.63 - 0.05 * abs(math.sin(u * math.pi * 4)) + lift
        a = math.pi * (v * 1.16 - 0.08)
        return Vector((math.cos(a) * r * 0.95, y, 1.0 + math.sin(a) * r * 1.12))

    sheet("canvas", cover, 16, 10, M["canvas"])
    for k in range(5):
        u = k / 4
        pts = [cover(u, v / 8, -0.02) for v in range(9)]
        for i in range(8):
            rod(f"hoop_{k}_{i}", pts[i], pts[i + 1], 0.025, M["dark_wood"], 3)
    for u0 in (0.3, 0.62):
        sheet(f"band_{u0}", lambda u, v, u0=u0: cover(u0 + (u - 0.5) * 0.16, v, 0.015), 3, 10, M["team"])
    # Behind it, a barrel and sacks under the canvas; ropes tie its back.
    rod("barrel", (-0.25, -1.0, 0.7), (-0.25, -1.0, 1.15), 0.2, M["wood"], 8)
    for z in (0.78, 1.07):
        rod(f"barrel_hoop_{z}", (-0.25, -1.0, z), (-0.25, -1.0, z + 0.04), 0.21, M["dark_iron"], 8)
    ball("sack", 0.22, (0.2, -1.0, 0.85), M["cloth"], 1, scale=(1.0, 0.9, 0.75))
    for s in (-1, 1):
        rod(f"tie_{s}", (0.45 * s, -1.15, 1.45), (0.2 * s, -1.2, 0.9), 0.015, M["rope"], 3)
    # The driver, on a bench at the front, with a goad.
    box("bench", (0.9, 0.3, 0.08), (0, 0.9, 1.05), M["dark_wood"])
    box("bench_front", (0.9, 0.06, 0.3), (0, 1.03, 0.85), M["wood"])
    rod("driver_body", (0, 0.88, 1.08), (0, 0.88, 1.5), 0.17, M["cloth"], 8, r2=0.13)
    rod("driver_belt", (0, 0.88, 1.24), (0, 0.88, 1.29), 0.17, M["leather"], 8)
    rod("driver_mantle", (0, 0.88, 1.42), (0, 0.88, 1.56), 0.17, M["team_dark"], 8, r2=0.1)
    ball("driver_head", 0.1, (0, 0.9, 1.66), M["skin"], 1)
    rod("driver_hat", (0, 0.9, 1.71), (0, 0.9, 1.78), 0.2, M["thatch"], 8, r2=0.07)
    for s in (-1, 1):
        rod(f"driver_leg_{s}", (0.07 * s, 0.9, 1.1), (0.08 * s, 1.08, 0.95), 0.05, M["leather"], 5)
        rod(f"driver_arm_{s}", (0.15 * s, 0.9, 1.45), (0.18 * s, 1.08, 1.25), 0.04, M["cloth"], 5)
    rod("goad", (0.2, 1.1, 1.22), (0.35, 2.0, 1.75), 0.015, M["light_wood"], 4)


def ladder(M):
    """Leans forward onto a wall that begins three quarters of a metre ahead, its feet spiked, hooks over the top."""
    lean = math.radians(10)
    length = 5.0
    up = Vector((0, math.sin(lean), math.cos(lean)))
    foot = Vector((0, -0.12, 0))

    def along(t):
        return foot + up * t

    for s in (-1, 1):
        x = Vector((0.34 * s, 0, 0))
        rod(f"rail_{s}", along(0) + x, along(length) + x * 0.88, 0.055, M["light_wood"], 6, r2=0.045)
        rod(f"spike_{s}", along(0) + x, along(0) + x - up * 0.14, 0.04, M["dark_iron"], 4, r2=0.0)
        hook = along(length) + x * 0.88
        rod(f"hook_{s}", hook, hook + Vector((0, 0.18, 0.03)), 0.025, M["dark_iron"], 4)
        rod(f"hook_tip_{s}", hook + Vector((0, 0.18, 0.03)), hook + Vector((0, 0.2, -0.14)), 0.022, M["dark_iron"], 4, r2=0.005)
    for i in range(15):
        t = 0.3 + i * 0.32
        w = 0.34 * (1 - 0.12 * t / length)
        rod(f"rung_{i}", along(t) + Vector((-w - 0.04, 0, 0)), along(t) + Vector((w + 0.04, 0, 0)), 0.03, M["wood"], 5)
        for s in (-1, 1):
            ring = along(t) + Vector((w * s, 0, 0))
            rod(f"lashing_{i}_{s}", ring - up * 0.05, ring + up * 0.05, 0.068, M["rope"], 6)
    # A pennant in the owner's colour, tied below the hooks.
    top = along(length - 0.45)

    def pennant(u, v):
        drop = 0.75 - 0.3 * abs(u - 0.5) * 2
        return top + Vector(((u - 0.5) * 0.62, -0.07 - 0.03 * math.sin(math.pi * u), 0)) - up * (drop * v)

    sheet("pennant", pennant, 4, 4, M["team"])
    rod("pennant_bar", top + Vector((-0.36, -0.07, 0)), top + Vector((0.36, -0.07, 0)), 0.02, M["dark_wood"], 4)


def siege_tower(M):
    """Rolls up to a wall and drops its bridge onto it: a deck five metres up, hides in the owner's colour on the front
    against fire, arrow slits on the sides and ladders up the open back."""
    deck = 5.0  # Where those who cross stand: SIEGE_DECK in tools/build_models.gd.
    hw, hd = 0.78, 0.86
    for x in (-0.88, 0.88):
        for y in (-0.7, 0.7):
            wheel(f"wheel_{'L' if x < 0 else 'R'}_{'f' if y > 0 else 'b'}", (x, y, 0.36), 0.36, 0.14, M, spokes=6)
    for y in (-0.7, 0.7):
        box(f"axle_{y}", (1.9, 0.14, 0.14), (0, y, 0.36), M["dark_wood"])
    box("base", (1.75, 1.95, 0.2), (0, 0, 0.52), M["dark_wood"])
    for sx in (-1, 1):
        for sy in (-1, 1):
            rod(f"post_{sx}{sy}", (sx * hw, sy * hd, 0.6), (sx * hw, sy * hd, deck + 0.55), 0.08, M["dark_wood"], 4)
    # Floors, the top one the deck.
    floors = [0.62 + i * (deck - 0.62) / 3 for i in range(4)]
    for k, z in enumerate(floors):
        box(f"floor_{k}", (hw * 2 + 0.1, hd * 2 + 0.1, 0.1), (0, 0, z - 0.05), M["wood"] if k % 2 else M["light_wood"])
        for sy in (-1, 1):
            box(f"beam_x_{k}_{sy}", (hw * 2 + 0.16, 0.12, 0.14), (0, sy * (hd + 0.02), z - 0.08), M["dark_wood"])
        for sx in (-1, 1):
            box(f"beam_y_{k}_{sx}", (0.12, hd * 2 + 0.16, 0.14), (sx * (hw + 0.02), 0, z - 0.08), M["dark_wood"])
    # Planked sides, with arrow slits on each storey but the lowest.
    planks = 6
    for sx in (-1, 1):
        for k in range(3):
            z0, z1 = floors[k], floors[k + 1]
            for p in range(planks):
                y0 = -hd + 2 * hd * p / planks
                y1 = -hd + 2 * hd * (p + 1) / planks
                mat = M["wood"] if p % 2 else M["light_wood"]
                if k > 0 and p in (2, 3):
                    gap = 0.38
                    zm = (z0 + z1) / 2
                    box(f"side_{sx}_{k}_{p}_lo", (0.05, y1 - y0 - 0.01, zm - gap / 2 - z0), (sx * (hw + 0.02), (y0 + y1) / 2, (z0 + zm - gap / 2) / 2), mat)
                    box(f"side_{sx}_{k}_{p}_hi", (0.05, y1 - y0 - 0.01, z1 - zm - gap / 2), (sx * (hw + 0.02), (y0 + y1) / 2, (zm + gap / 2 + z1) / 2), mat)
                else:
                    box(f"side_{sx}_{k}_{p}", (0.05, y1 - y0 - 0.01, z1 - z0), (sx * (hw + 0.02), (y0 + y1) / 2, (z0 + z1) / 2), mat)
            box(f"brace_{sx}_{k}", (0.05, 0.08, math.hypot(2 * hd, z1 - z0) - 0.1), (sx * (hw + 0.06), 0, (z0 + z1) / 2), M["dark_wood"],
                rot=(math.degrees(math.atan2(2 * hd, z1 - z0)) * (1 if k % 2 else -1), 0, 0))
    # The front: planks under wet hides, stitched together, and the owner's banner.
    for k in range(3):
        z0, z1 = floors[k], floors[k + 1]
        box(f"front_{k}", (hw * 2, 0.05, z1 - z0), (0, hd + 0.02, (z0 + z1) / 2), M["wood"])
    for c in range(3):
        x0 = -hw + 2 * hw * c / 3

        def hide_point(u, v, x0=x0):
            x = x0 + 2 * hw / 3 * u
            z = floors[0] + 0.1 + (deck - 0.6 - floors[0]) * v
            return Vector((x, hd + 0.06 + 0.03 * math.sin(math.pi * u) + 0.02 * math.sin(v * 9), z))

        sheet(f"hide_{c}", hide_point, 3, 8, M["leather"] if c == 1 else M["hide"], thickness=0.025)
    # Ropes lash the hides on, and the owner's banner hangs over them, swallow-tailed.
    for z in (1.4, 2.6, 3.8):
        rod(f"lashing_{z}", (-hw - 0.03, hd + 0.1, z), (hw + 0.03, hd + 0.1, z), 0.02, M["rope"], 4)

    def banner_point(u, v):
        bottom = 1.7 + 0.35 * abs(u - 0.5) * 2
        return Vector(((u - 0.5) * 0.7, hd + 0.13 + 0.02 * math.sin(v * 6), bottom + (3.6 - bottom) * v))

    sheet("banner", banner_point, 4, 8, M["team"])
    sheet("banner_stripe", lambda u, v: banner_point(0.4 + 0.2 * u, 0.15 + 0.85 * v) + Vector((0, 0.015, 0)), 1, 6, M["team_dark"])
    rod("banner_bar", (-0.42, hd + 0.13, 3.62), (0.42, hd + 0.13, 3.62), 0.035, M["dark_wood"], 4)
    # Ladders up the open back.
    for k in range(3):
        z0, z1 = floors[k], floors[k + 1]
        x = -0.35 if k % 2 == 0 else 0.35
        for s in (-1, 1):
            rod(f"ladder_rail_{k}_{s}", (x + 0.17 * s, -hd + 0.25, z0), (x + 0.17 * s, -hd + 0.05, z1), 0.03, M["light_wood"], 4)
        for i in range(6):
            t = (i + 0.5) / 6
            rod(f"ladder_rung_{k}_{i}", (x - 0.18, -hd + 0.25 - 0.2 * t, z0 + (z1 - z0) * t), (x + 0.18, -hd + 0.25 - 0.2 * t, z0 + (z1 - z0) * t),
                0.02, M["wood"], 4)
    # Parapet around the deck, high at the sides and back, crenellated.
    for sx in (-1, 1):
        box(f"parapet_side_{sx}", (0.1, hd * 2 + 0.1, 0.5), (sx * (hw + 0.02), 0, deck + 0.25), M["light_wood"])
        for k in range(3):
            box(f"merlon_side_{sx}_{k}", (0.12, 0.3, 0.25), (sx * (hw + 0.02), -0.6 + 0.6 * k, deck + 0.62), M["wood"])
    box("parapet_back", (hw * 2 + 0.1, 0.1, 0.5), (0, -hd - 0.02, deck + 0.25), M["light_wood"])
    for k in range(3):
        box(f"merlon_back_{k}", (0.3, 0.12, 0.25), (-0.5 + 0.5 * k, -hd - 0.02, deck + 0.62), M["wood"])
    # The bridge, raised and leaning out a little: hinged at the front of the deck, held by chains to the posts.
    lean = math.radians(-28)
    hinge = Vector((0, hd + 0.05, deck))
    up = Vector((0, -math.sin(lean), math.cos(lean)))
    length = 1.2
    for p in range(5):
        x0 = -0.62 + 1.24 * p / 5
        box(f"bridge_{p}", (1.24 / 5 - 0.02, 0.07, length), hinge + up * (length / 2) + Vector((x0 + 0.124, 0.04, 0)),
            M["light_wood"] if p % 2 else M["wood"], rot=(math.degrees(lean), 0, 0))
    for t in (0.25, 0.85):
        box(f"bridge_batten_{t}", (1.24, 0.05, 0.1), hinge + up * (length * t) + Vector((0, -0.03, 0)), M["dark_wood"], rot=(math.degrees(lean), 0, 0))
    for s in (-1, 1):
        rod(f"bridge_chain_{s}", hinge + up * length + Vector((0.55 * s, -0.04, 0)), (s * hw, -hd, deck + 0.55), 0.02, M["dark_iron"], 4)
    rod("hinge_pin", (-0.66, hd + 0.05, deck), (0.66, hd + 0.05, deck), 0.04, M["dark_iron"], 6)
    # Iron spikes on the bridge's top edge, to bite into the wall.
    for k in range(4):
        tip = hinge + up * length + Vector((-0.45 + 0.3 * k, 0.04, 0))
        rod(f"bridge_spike_{k}", tip, tip + up * 0.14, 0.03, M["dark_iron"], 4, r2=0.0)


def steam_cannon(M):
    """The dwarves' gun: a bronze barrel bound with gold runes, fed by a riveted boiler, kicking back when it fires."""
    for x in (-0.68, 0.68):
        for y in (0.7, -0.7):
            wheel(f"wheel_{'L' if x < 0 else 'R'}_{'f' if y > 0 else 'b'}", (x, y, 0.42), 0.42, 0.13, M, spokes=6)
    for y in (0.7, -0.7):
        box(f"axle_{y}", (1.5, 0.12, 0.12), (0, y, 0.42), M["dark_iron"])
    box("carriage", (1.1, 2.2, 0.2), (0, -0.1, 0.56), M["dark_wood"])
    for s in (-1, 1):
        box(f"cheek_{s}", (0.12, 1.2, 0.5), (0.32 * s, 0.35, 0.85), M["dark_wood"])
        box(f"cheek_strap_{s}", (0.13, 1.22, 0.06), (0.32 * s, 0.35, 1.08), M["dark_iron"])
        box(f"trunnion_{s}", (0.14, 0.18, 0.18), (0.3 * s, 0.2, 1.1), M["dark_iron"])
        # Shields in the owner's colour over the wheels.
        box(f"shield_{s}", (0.07, 0.62, 0.72), (0.5 * s, 0.85, 1.05), M["team"])
        box(f"shield_rim_{s}", (0.08, 0.66, 0.06), (0.5 * s, 0.85, 1.42), M["dark_iron"])
        box(f"shield_rune_{s}", (0.08, 0.08, 0.36), (0.51 * s, 0.85, 1.05), M["gold"])
    # The boiler behind, its firebox glowing at the back, and a chimney.
    rod("boiler", (0, -0.75, 0.66), (0, -0.75, 1.56), 0.48, M["iron"], 12)
    ball("boiler_dome", 0.48, (0, -0.75, 1.56), M["iron"], 2, scale=(1, 1, 0.45))
    for z in (0.75, 1.12, 1.48):
        rod(f"boiler_band_{z}", (0, -0.75, z), (0, -0.75, z + 0.07), 0.5, M["bronze"], 12)
    for k in range(10):
        a = 2 * math.pi * k / 10
        ball(f"rivet_{k}", 0.025, (math.cos(a) * 0.5, -0.75 + math.sin(a) * 0.5, 1.3), M["dark_iron"], 0)
    box("firebox", (0.4, 0.1, 0.28), (0, -1.22, 0.86), M["dark_iron"])
    box("fire", (0.3, 0.04, 0.2), (0, -1.27, 0.86), M["ember"])
    rod("chimney", (0.26, -0.85, 1.6), (0.26, -0.85, 2.3), 0.1, M["dark_iron"], 8)
    rod("chimney_cap", (0.26, -0.85, 2.3), (0.26, -0.85, 2.48), 0.13, M["dark_iron"], 8, r2=0.19)
    rod("gauge_pipe", (-0.3, -0.6, 1.5), (-0.3, -0.6, 1.8), 0.02, M["bronze"], 4)
    rod("gauge", (-0.3, -0.64, 1.85), (-0.3, -0.56, 1.85), 0.07, M["pale_bronze"], 8)
    rod("valve_wheel", (0.18, -0.38, 1.7), (0.18, -0.34, 1.7), 0.09, M["dark_iron"], 8)
    # The barrel, pointing forward and a little up, on its own part so it kicks back.
    elev = math.radians(12)
    d = Vector((0, math.cos(elev), math.sin(elev)))
    breech = Vector((0, -0.45, 1.0))
    before = {o.name for o in bpy.data.objects}
    rod("barrel", breech, breech + d * 1.9, 0.34, M["bronze"], 12, r2=0.24)
    rod("muzzle", breech + d * 1.78, breech + d * 2.0, 0.31, M["pale_bronze"], 12)
    rod("bore", breech + d * 1.98, breech + d * 2.01, 0.17, M["hollow"], 10)
    ball("cascabel", 0.32, breech, M["bronze"], 2, scale=(1, 0.6, 1))
    for t in (0.35, 0.95, 1.45):
        rod(f"barrel_band_{t}", breech + d * t, breech + d * (t + 0.08), 0.35 - 0.05 * t, M["gold"], 12)
    rod("steam_pipe", (0.2, -0.55, 1.5), breech + d * 0.25 + Vector((0.2, 0, 0.2)), 0.05, M["bronze"], 6)
    parted(join(made_since(before), "barrel"), "ARM", 1.1, -0.2, 0.16)


# Fittings -----------------------------------------------------------------------------------------------------


def cauldron(M):
    """Boiling oil, on a rampart: a pot hung out over the parapet (+Y) from a gantry, tipped by a winch, with the fire
    that keeps it hot and a pile of wood behind. Zero is the walkway; people walk through between the posts."""
    for s in (-1, 1):
        rod(f"post_{s}", (0.95 * s, 1.35, 0), (0.95 * s, 1.35, 1.75), 0.08, M["dark_wood"], 4)
        rod(f"brace_{s}", (0.95 * s, 0.6, 0), (0.95 * s, 1.3, 1.45), 0.06, M["dark_wood"], 4)
        box(f"arm_{s}", (0.12, 1.55, 0.12), (0.95 * s, 1.95, 1.68), M["dark_iron"])
        box(f"arm_strut_{s}", (0.08, 0.08, 0.9), (0.95 * s, 1.6, 1.3), M["dark_iron"], rot=(-40, 0, 0))
    box("cross_beam", (2.1, 0.14, 0.14), (0, 2.6, 1.7), M["dark_iron"])
    box("back_beam", (2.0, 0.14, 0.14), (0, 1.35, 1.7), M["dark_wood"])
    # The pot, tipped outwards, brimming with oil. It tips over its lugs when it pours (ARM).
    before = {o.name for o in bpy.data.objects}
    tip = math.radians(16)
    centre = Vector((0, 2.25, 0.85))
    up = Vector((0, math.sin(tip), math.cos(tip)))
    rod("pot", centre - up * 0.35, centre + up * 0.3, 0.44, M["dark_iron"], 12, r2=0.6)
    rod("pot_lip", centre + up * 0.28, centre + up * 0.38, 0.66, M["iron"], 12)
    rod("oil", centre + up * 0.33, centre + up * 0.36, 0.56, M["oil"], 12)
    ball("oil_glow", 0.2, centre + up * 0.37 + Vector((0, 0.1, 0)), M["ember"], 1, scale=(1.6, 1.6, 0.15))
    for s in (-1, 1):
        lug = centre + up * 0.1 + Vector((0.62 * s, 0, 0))
        rod(f"lug_{s}", lug, lug + Vector((0.12 * s, 0, 0)), 0.06, M["dark_iron"], 6)
    rod("pour_lip", centre + up * 0.33 + Vector((0, 0.55, 0)), centre + up * 0.25 + Vector((0, 0.78, -0.05)), 0.08, M["dark_iron"], 5, r2=0.04)
    hinge = centre + up * 0.1
    # Blender's y is the game's -z; a negative swing turns the top outwards.
    parted(join(made_since(before), "pot"), "ARM", hinge.z, -hinge.y, -0.9)
    for s in (-1, 1):
        lug = centre + up * 0.1 + Vector((0.62 * s, 0, 0))
        rod(f"chain_{s}", lug + Vector((0.08 * s, 0, 0)), (0.95 * s - 0.1 * s, 2.25, 1.62), 0.025, M["iron"], 4)
    rod("tip_chain", centre - up * 0.3 + Vector((0, -0.4, 0)), (0, 1.35, 1.62), 0.02, M["iron"], 4)
    # The winch that tips it.
    rod("winch", (-0.6, 1.35, 1.05), (0.6, 1.35, 1.05), 0.09, M["wood"], 8)
    for s in (-1, 1):
        rod(f"winch_crank_{s}", (0.62 * s, 1.35, 1.05), (0.62 * s, 1.15, 1.2), 0.025, M["dark_iron"], 4)
    rod("winch_rope", (0, 1.35, 1.12), (0, 1.35, 1.62), 0.022, M["rope"], 4)
    # The fire behind, on a stone hearth: logs, embers and a kettle-hook.
    box("hearth", (1.0, 1.0, 0.12), (0, 0.1, 0.06), M["dark_stone"])
    for k in range(8):
        a = 2 * math.pi * k / 8
        ball(f"hearth_stone_{k}", 0.12, (math.cos(a) * 0.46, 0.1 + math.sin(a) * 0.46, 0.16), M["stone"], 0, scale=(1.2, 1.0, 0.8))
    for k in range(3):
        a = math.pi * k / 3
        box(f"log_{k}", (0.75, 0.12, 0.12), (0, 0.1, 0.2 + 0.04 * k), M["dark_wood"], rot=(0, 0, math.degrees(a)))
    rod("flame", (0, 0.1, 0.18), (0, 0.1, 0.65), 0.24, M["ember"], 6, r2=0.02)
    for s in (-1, 1):
        rod(f"flame_{s}", (0.12 * s, 0.05, 0.18), (0.15 * s, 0.05, 0.48), 0.12, M["ember"], 5, r2=0.0)
    rod("small_pot", (0, 0.1, 0.72), (0, 0.1, 0.98), 0.17, M["dark_iron"], 8, r2=0.2)
    for s in (-1, 1):
        rod(f"tripod_{s}", (0.45 * s, -0.25, 0.1), (0, 0.1, 1.2), 0.03, M["dark_iron"], 4)
    rod("tripod_back", (0, 0.55, 0.1), (0, 0.1, 1.2), 0.03, M["dark_iron"], 4)
    # Firewood, stacked at the side.
    for k in range(6):
        row, col = divmod(k, 3)
        rod(f"firewood_{k}", (1.05 + col * 0.18 - row * 0.09, -0.75, 0.09 + row * 0.16), (1.05 + col * 0.18 - row * 0.09, -0.25, 0.09 + row * 0.16),
            0.085, M["wood"], 6)
    rod("bucket", (-1.1, -0.45, 0), (-1.1, -0.45, 0.35), 0.17, M["light_wood"], 8, r2=0.2)
    rod("bucket_hoop", (-1.1, -0.45, 0.25), (-1.1, -0.45, 0.29), 0.2, M["dark_iron"], 8)


def ballista_tower(M):
    """A great crossbow on a stone platform on top of a wall: a turning stand, torsion arms and a bolt laid ready,
    shooting forwards (+Y), with spare bolts in a rack and the owner's colour on its shield."""
    box("platform", (2.1, 2.1, 0.2), (0, 0, 0.1), M["dark_stone"])
    for s in (-1, 1):
        box(f"wall_x_{s}", (2.1, 0.14, 0.5), (0, 0.98 * s, 0.45), M["pale_stone"])
        box(f"wall_y_{s}", (0.14, 2.1, 0.5), (0.98 * s, 0, 0.45), M["pale_stone"])
        for k in range(2):
            box(f"merlon_{s}_{k}", (0.16, 0.42, 0.28), (0.98 * s, -0.5 + k, 0.84), M["pale_stone"])
        box(f"banner_{s}", (0.05, 0.5, 0.6), (1.06 * s, 0, 0.35), M["team"])
    # The stand it turns on.
    rod("stand", (0, 0, 0.2), (0, 0, 0.75), 0.33, M["dark_wood"], 8, r2=0.2)
    rod("stand_ring", (0, 0, 0.72), (0, 0, 0.8), 0.28, M["dark_iron"], 8)
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.4
        rod(f"stand_leg_{k}", (0, 0, 0.6), (math.cos(a) * 0.6, math.sin(a) * 0.6, 0.2), 0.05, M["dark_wood"], 4)
    # The stock, the bow and the bolt.
    box("stock", (0.26, 1.9, 0.18), (0, -0.05, 0.92), M["wood"])
    box("rail", (0.06, 1.7, 0.04), (0, 0.0, 1.03), M["light_wood"])
    box("frame", (0.66, 0.24, 0.5), (0, 0.6, 1.02), M["dark_wood"])
    for s in (-1, 1):
        rod(f"skein_{s}", (0.24 * s, 0.6, 0.76), (0.24 * s, 0.6, 1.3), 0.08, M["rope"], 8)
        rod(f"skein_cap_{s}", (0.24 * s, 0.6, 1.3), (0.24 * s, 0.6, 1.36), 0.1, M["dark_iron"], 8)
        rod(f"bow_arm_{s}", (0.3 * s, 0.62, 1.02), (1.0 * s, 0.28, 1.06), 0.05, M["dark_wood"], 5, r2=0.035)
        rod(f"string_{s}", (1.0 * s, 0.28, 1.06), (0, -0.55, 1.06), 0.012, M["rope"], 3)
        rod(f"handle_{s}", (0.17 * s, -0.85, 0.92), (0.3 * s, -0.85, 0.92), 0.03, M["dark_iron"], 4)
    rod("winch", (-0.17, -0.85, 0.92), (0.17, -0.85, 0.92), 0.06, M["wood"], 8)
    rod("bolt", (0, -0.5, 1.09), (0, 1.0, 1.09), 0.028, M["light_wood"], 5)
    rod("bolt_head", (0, 1.0, 1.09), (0, 1.25, 1.09), 0.07, M["steel"], 4, r2=0.0)
    for s in (-1, 1):
        box(f"fletch_{s}", (0.005, 0.18, 0.08), (0.03 * s, -0.42, 1.11), M["cloth"], rot=(0, 30 * s, 0))
    # Spare bolts in a rack at the back.
    box("rack", (0.6, 0.12, 0.5), (0.5, -0.8, 0.45), M["dark_wood"])
    for k in range(4):
        rod(f"spare_{k}", (0.32 + k * 0.12, -0.78, 0.3), (0.32 + k * 0.12, -0.72, 1.1), 0.022, M["light_wood"], 4)
        rod(f"spare_head_{k}", (0.32 + k * 0.12, -0.72, 1.1), (0.32 + k * 0.12, -0.71, 1.24), 0.045, M["steel"], 4, r2=0.0)



def mantlet(M):
    """A great wheeled shield of planks and hides that bowmen and the like push before them: those close behind it are
    safe from most arrows. It leans back a little, so that what is shot at it glances off."""
    lean = math.radians(12)
    up = Vector((0, -math.sin(lean), math.cos(lean)))
    foot = Vector((0, 0.25, 0.15))
    width, height = 2.3, 1.95
    planks = 7
    for i in range(planks):
        x = -width / 2 + (i + 0.5) * width / planks
        centre = foot + up * (height / 2) + Vector((x, 0, 0))
        box(f"plank_{i}", (width / planks - 0.02, 0.08, height + 0.08 * (i % 2)), centre, M["wood"] if i % 2 else M["light_wood"], rot=(math.degrees(lean), 0, 0))
    for t in (0.2, 0.55, 0.9):
        box(f"band_{t}", (width + 0.04, 0.04, 0.07), foot + up * (height * t) + Vector((0, 0.05, 0)), M["dark_iron"], rot=(math.degrees(lean), 0, 0))
    # Hides over the middle in the owner's colour, and slits to look through.
    for k, x in enumerate((-0.62, 0.62)):
        sheet(f"hide_{k}", lambda u, v, x=x: foot + up * (0.25 + 1.1 * v) + Vector((x + (u - 0.5) * 0.75, 0.07 + 0.02 * math.sin(math.pi * u), 0)), 3, 4, M["team"])
    for k, x in enumerate((-0.35, 0.35)):
        box(f"slit_{k}", (0.24, 0.1, 0.06), foot + up * 1.55 + Vector((x, 0.01, 0)), M["hollow"], rot=(math.degrees(lean), 0, 0))
    # Iron spikes along the top, and arrows stuck in the face.
    for k in range(7):
        tip = foot + up * (height + 0.05) + Vector((-0.96 + 0.32 * k, 0, 0))
        rod(f"spike_{k}", tip, tip + up * 0.16, 0.03, M["dark_iron"], 4, r2=0.0)
    for k, (x, t) in enumerate(((-0.9, 0.7), (0.1, 0.45), (0.8, 0.85), (0.4, 1.2))):
        at = foot + up * t + Vector((x, 0.06, 0))
        rod(f"stuck_{k}", at, at + Vector((0.05 * (k - 1.5), 0.45, -0.1)), 0.012, M["light_wood"], 3)
        box(f"stuck_fletch_{k}", (0.005, 0.09, 0.05), at + Vector((0.05 * (k - 1.5), 0.42, -0.1)), M["white"] if "white" in M else M["cloth"])
    # Wheels at the foot, a prop behind, and handles to push it by.
    for s in (-1, 1):
        wheel(f"wheel_{'L' if s < 0 else 'R'}", (s * 1.05, 0.0, 0.32), 0.32, 0.1, M, spokes=6)
        rod(f"prop_{s}", foot + up * 1.2 + Vector((s * 0.8, -0.05, 0)), (s * 0.8, -0.9, 0.0), 0.05, M["dark_wood"], 4)
        rod(f"handle_{s}", foot + up * 0.95 + Vector((s * 0.45, -0.06, 0)), (s * 0.45, -0.75, 0.95), 0.035, M["dark_wood"], 4)
    rod("axle", (-1.1, 0.0, 0.32), (1.1, 0.0, 0.32), 0.05, M["dark_iron"], 6)
    box("sill", (width + 0.1, 0.18, 0.14), foot + Vector((0, 0, -0.02)), M["dark_wood"])


def trebuchet(M):
    """A counterweight trebuchet on a long wheeled bed: two towers carry the axle three metres up; the long arm lies
    cocked back with its sling in the trough, the weight box high at the front. The arm swings over when it throws."""
    axle_z = 3.0
    for s in (-1, 1):
        box(f"bed_{s}", (0.22, 4.6, 0.24), (s * 0.62, -0.2, 0.42), M["dark_wood"])
        for y in (-2.0, -0.2, 1.6):
            wheel(f"wheel_{s}_{y}", (s * 0.85, y, 0.32), 0.3, 0.1, M, spokes=6)
        box(f"tower_{s}", (0.2, 0.22, axle_z - 0.4), (s * 0.6, 0.0, 0.42 + (axle_z - 0.4) / 2), M["wood"])
        for t in (-1, 1):
            rod(f"strut_{s}_{t}", (s * 0.6, t * 1.55, 0.5), (s * 0.6, 0.0, axle_z - 0.1), 0.08, M["dark_wood"], 4)
        rod(f"brace_{s}", (s * 0.6, -1.0, 1.15), (s * 0.6, 1.0, 1.15), 0.06, M["dark_wood"], 4)
        box(f"bearing_{s}", (0.26, 0.3, 0.24), (s * 0.6, 0.0, axle_z), M["dark_iron"])
        # Pennants on the towers.
        rod(f"pole_{s}", (s * 0.6, 0.0, axle_z + 0.12), (s * 0.6, 0.0, axle_z + 1.2), 0.025, M["dark_wood"], 4)
        sheet(f"pennant_{s}", lambda u, v, s=s: Vector((s * 0.6 + 0.02 * math.sin(v * 5), -0.05 - 0.55 * u, axle_z + 1.15 - 0.35 * v * (1 - 0.5 * u))), 3, 2, M["team"])
    for y in (-2.3, 1.9):
        box(f"bed_end_{y}", (1.46, 0.22, 0.2), (0, y, 0.42), M["dark_wood"])
    for z in (1.15, 2.2):
        box(f"tie_{z}", (1.4, 0.14, 0.14), (0, 0.45, z), M["dark_wood"])
    # The trough the sling lies in, and the windlass that hauls the arm down.
    box("trough", (0.4, 1.6, 0.12), (0, -1.6, 0.6), M["light_wood"])
    for s in (-1, 1):
        box(f"trough_side_{s}", (0.05, 1.6, 0.14), (s * 0.2, -1.6, 0.68), M["wood"])
    rod("windlass", (-0.5, -1.2, 0.75), (0.5, -1.2, 0.75), 0.1, M["wood"], 8)
    for s in (-1, 1):
        rod(f"windlass_spoke_{s}", (s * 0.52, -1.2, 0.45), (s * 0.52, -1.2, 1.05), 0.03, M["dark_wood"], 4)
    rod("axle", (-0.75, 0.0, axle_z), (0.75, 0.0, axle_z), 0.09, M["dark_iron"], 8)
    # The arm and all that swings with it.
    before = {o.name for o in bpy.data.objects}
    rest = math.radians(36)
    back = Vector((0, -math.cos(rest), -math.sin(rest)))
    pivot = Vector((0, 0, axle_z))
    tip = pivot + back * 3.4
    rod("arm", pivot - back * 1.25, tip, 0.13, M["light_wood"], 6, r2=0.07)
    for k in range(4):
        at = pivot + back * (0.5 + 0.7 * k)
        rod(f"arm_band_{k}", at - back * 0.04, at + back * 0.04, 0.15 - 0.012 * k, M["dark_iron"], 6)
    hang = pivot - back * 1.25
    rod("hanger", hang, hang + Vector((0, 0, -0.35)), 0.06, M["dark_iron"], 4)
    box("weight", (0.9, 0.85, 0.8), hang + Vector((0, 0, -0.78)), M["wood"])
    for s in (-1, 1):
        box(f"weight_strap_{s}", (0.94, 0.08, 0.84), hang + Vector((0, s * 0.25, -0.78)), M["dark_iron"])
        box(f"weight_face_{s}", (0.04, 0.4, 0.5), hang + Vector((s * 0.46, 0, -0.78)), M["team"])
    ball("stones", 0.35, hang + Vector((0, 0, -0.36)), M["stone"], 1, scale=(1.2, 1.1, 0.4))
    stone_at = Vector((0, -1.95, 0.85))
    rod("sling_a", tip, stone_at + Vector((0.12, 0, 0.1)), 0.015, M["rope"], 3)
    rod("sling_b", tip, stone_at + Vector((-0.12, 0, 0.1)), 0.015, M["rope"], 3)
    ball("pouch", 0.2, stone_at, M["leather"], 1, scale=(1.1, 1.3, 0.6))
    ball("stone", 0.2, stone_at + Vector((0, 0, 0.08)), M["stone"], 1)
    parted(join(made_since(before), "arm"), "ARM", axle_z, 0.0, -2.4)


# Wall fittings: zero is the top of a wall (a 2 m cell) or a rampart's walkway (a 4 m section) --------------------


def _stone_platform(M, mat="pale_stone"):
    box("platform", (2.1, 2.1, 0.2), (0, 0, 0.1), M["dark_stone"])
    for s in (-1, 1):
        box(f"parapet_x_{s}", (2.1, 0.14, 0.5), (0, 0.98 * s, 0.45), M[mat])
        box(f"parapet_y_{s}", (0.14, 2.1, 0.5), (0.98 * s, 0, 0.45), M[mat])


def arrow_turret(M):
    """A timber hoarding on the wall for archers: posts on a parapet, a gallery rail with shutters, and a steep roof in
    the owner's colour. Quivers of arrows wait inside."""
    _stone_platform(M, "stone")
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(f"post_{sx}{sy}", (0.14, 0.14, 1.75), (sx * 0.9, sy * 0.9, 0.2 + 0.875), M["dark_wood"])
            rod(f"knee_{sx}{sy}", (sx * 0.9, sy * 0.9, 1.5), (sx * 1.05, sy * 1.05, 1.95), 0.04, M["dark_wood"], 4)
    for s in (-1, 1):
        for axis in ("x", "y"):
            size = (1.95, 0.08, 0.12) if axis == "x" else (0.08, 1.95, 0.12)
            at = (0, s * 0.9, 1.0) if axis == "x" else (s * 0.9, 0, 1.0)
            box(f"rail_{axis}_{s}", size, at, M["wood"])
            # Shutters hinged at the top, propped half open.
            for k in (-1, 1):
                offset = (k * 0.45, s * 0.98, 1.6) if axis == "x" else (s * 0.98, k * 0.45, 1.6)
                rot = (s * -25, 0, 0) if axis == "x" else (0, s * 25, 0)
                box(f"shutter_{axis}_{s}_{k}", (0.6, 0.05, 0.4) if axis == "x" else (0.05, 0.6, 0.4), offset, M["light_wood"], rot=rot)
    box("eaves", (2.2, 2.2, 0.12), (0, 0, 1.98), M["dark_wood"])
    pyramid("roof", (0, 0, 2.02), 1.2, 1.15, M["team_shingles"])
    rod("finial", (0, 0, 3.15), (0, 0, 3.5), 0.04, M["dark_iron"], 4)
    sheet("flag", lambda u, v: Vector((0.02 * math.sin(u * 5), 0.04 + 0.45 * u, 3.47 - 0.22 * v * (1 - 0.4 * u))), 3, 2, M["team"])
    for k, (x, y) in enumerate(((-0.5, -0.5), (0.55, -0.45))):
        rod(f"quiver_{k}", (x, y, 0.2), (x, y, 0.7), 0.12, M["leather"], 8)
        for i in range(4):
            a = i * 1.6
            rod(f"arrows_{k}_{i}", (x + 0.05 * math.cos(a), y + 0.05 * math.sin(a), 0.6), (x + 0.08 * math.cos(a), y + 0.08 * math.sin(a), 0.95), 0.012, M["light_wood"], 3)


def crossbow_turret(M):
    """A stone turret with slits on every side, a great crossbow on a swivel looking out of the front, and a timber
    roof in the owner's colour."""
    _stone_platform(M, "stone")
    for s in (-1, 1):
        for axis in ("x", "y"):
            for k in (-1, 1):
                size = (0.7, 0.3, 1.0) if axis == "x" else (0.3, 0.7, 1.0)
                at = (k * 0.62, s * 0.82, 0.9) if axis == "x" else (s * 0.82, k * 0.62, 0.9)
                box(f"wall_{axis}_{s}_{k}", size, at, M["stone"])
            size = (0.5, 0.3, 0.35) if axis == "x" else (0.3, 0.5, 0.35)
            box(f"sill_{axis}_{s}", size, (0, s * 0.82, 0.58) if axis == "x" else (s * 0.82, 0, 0.58), M["pale_stone"])
            box(f"lintel_{axis}_{s}", size, (0, s * 0.82, 1.28) if axis == "x" else (s * 0.82, 0, 1.28), M["pale_stone"])
    box("cornice", (1.9, 1.9, 0.14), (0, 0, 1.47), M["pale_stone"])
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(f"corbel_{sx}{sy}", (0.2, 0.2, 0.2), (sx * 0.95, sy * 0.95, 1.4), M["pale_stone"])
    pyramid("roof", (0, 0, 1.54), 1.12, 1.0, M["team_shingles"])
    rod("finial", (0, 0, 2.5), (0, 0, 2.85), 0.04, M["dark_iron"], 4)
    # The crossbow, on a post, its bow showing through the front slit.
    rod("swivel", (0, 0.1, 0.2), (0, 0.1, 0.8), 0.1, M["dark_wood"], 6)
    box("stock", (0.14, 1.2, 0.12), (0, 0.35, 0.86), M["wood"])
    rod("prod", (-0.55, 0.9, 0.9), (0.55, 0.9, 0.9), 0.04, M["steel"], 5)
    for s in (-1, 1):
        rod(f"string_{s}", (0.55 * s, 0.9, 0.9), (0, 0.0, 0.9), 0.01, M["rope"], 3)
    rod("crank", (-0.15, -0.2, 0.84), (0.15, -0.2, 0.84), 0.04, M["dark_iron"], 4)
    rod("quarrel", (0, 0.0, 0.94), (0, 1.0, 0.94), 0.018, M["light_wood"], 4)
    rod("quarrel_head", (0, 1.0, 0.94), (0, 1.1, 0.94), 0.035, M["steel"], 4, r2=0.0)
    for s in (-1, 1):
        box(f"shield_{s}", (0.05, 0.45, 0.55), (s * 1.02, 0.0, 0.5), M["team"])


def wall_mangonel(M):
    """A raised floor over a rampart's walkway with a mangonel on it, its arm cocked and a stone in the cup; people walk
    through below, between the posts. Banners in the owner's colour hang from the floor's edges."""
    floor_z = 2.1
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(f"post_{sx}{sy}", (0.2, 0.2, floor_z), (sx * 1.72, sy * 1.72, floor_z / 2), M["dark_wood"])
        rod(f"brace_{sx}", (sx * 1.72, -1.6, 0.9), (sx * 1.72, 1.6, 1.9), 0.06, M["dark_wood"], 4)
        rod(f"brace_b_{sx}", (sx * 1.72, 1.6, 0.9), (sx * 1.72, -1.6, 1.9), 0.06, M["dark_wood"], 4)
    for i in range(10):
        y = -2.0 + (i + 0.5) * 0.4
        box(f"floor_{i}", (4.1, 0.38, 0.12), (0, y, floor_z + 0.06), M["wood"] if i % 2 else M["light_wood"])
    for s in (-1, 1):
        box(f"joist_{s}", (4.2, 0.18, 0.2), (0, s * 1.72, floor_z - 0.08), M["dark_wood"])
        box(f"rail_{s}", (4.1, 0.1, 0.4), (0, s * 2.0, floor_z + 0.32), M["light_wood"])
        sheet(f"banner_{s}", lambda u, v, s=s: Vector(((u - 0.5) * 0.8, s * (2.08 + 0.02 * math.sin(v * 4)), floor_z - 0.1 - 0.95 * v * (1 - 0.3 * abs(u - 0.5) * 2))), 3, 4, M["team"])
    # The mangonel: a frame, its skein of rope, the arm and the cup with a stone.
    top = floor_z + 0.12
    for s in (-1, 1):
        box(f"frame_{s}", (0.18, 2.6, 0.22), (s * 0.55, 0.0, top + 0.11), M["dark_wood"])
        rod(f"upright_{s}", (s * 0.55, 0.7, top + 0.2), (s * 0.55, 0.55, top + 1.6), 0.08, M["dark_wood"], 4)
        rod(f"upright_back_{s}", (s * 0.55, -0.2, top + 0.2), (s * 0.55, 0.55, top + 1.6), 0.06, M["dark_wood"], 4)
    box("stop_beam", (1.3, 0.18, 0.18), (0, 0.55, top + 1.6), M["dark_wood"])
    box("stop_pad", (0.5, 0.14, 0.22), (0, 0.45, top + 1.57), M["leather"])
    # The skein under the stop beam at the front. The arm rests up against the stop, as it is after a throw; it is
    # hauled down to the back before each one (ARM, see Building), and the stone in its cup goes with it.
    rod("skein", (-0.45, 0.35, top + 0.45), (0.45, 0.35, top + 0.45), 0.16, M["rope"], 8)
    for side in (-1, 1):
        rod(f"skein_cap_{side}", (side * 0.45, 0.35, top + 0.45), (side * 0.5, 0.35, top + 0.45), 0.2, M["dark_iron"], 8)
    before = {o.name for o in bpy.data.objects}
    arm_base = Vector((0, 0.35, top + 0.45))
    cup = arm_base + Vector((0, 0.05, 1.08))
    rod("arm", arm_base, cup, 0.07, M["light_wood"], 6)
    rod("cup", cup + Vector((0, -0.05, 0.0)), cup + Vector((0, -0.2, 0.0)), 0.24, M["dark_wood"], 8, r2=0.3)
    ball("stone", 0.2, cup + Vector((0, -0.26, 0.0)), M["stone"], 1)
    # Down to the back, where it is loaded, is a turn of about 85 degrees about the skein.
    parted(join(made_since(before), "arm"), "ARM", arm_base.z, -arm_base.y, 1.45)
    rod("windlass", (-0.6, -1.45, top + 0.35), (0.6, -1.45, top + 0.35), 0.1, M["wood"], 8)
    for side in (-1, 1):
        rod(f"windlass_post_{side}", (side * 0.6, -1.45, top), (side * 0.6, -1.45, top + 0.45), 0.06, M["dark_wood"], 4)
        rod(f"windlass_bar_{side}", (side * 0.66, -1.45, top + 0.1), (side * 0.66, -1.45, top + 0.6), 0.025, M["dark_iron"], 4)
    rod("haul", (0, -1.45, top + 0.42), (0, -1.0, top + 0.2), 0.02, M["rope"], 3)
    for k in range(3):
        ball(f"spare_{k}", 0.2, (1.3 - 0.2 * k, -1.3 + 0.35 * k, top + 0.2), M["stone"], 1)


def _hoarding_bay(M, x0, x1, tag):
    """One bay of an archer hoarding along x, from x0 to x1: posts, a breastwork with gaps to shoot through, shields."""
    tall = 2.5
    for z in (-1, 1):
        box(f"{tag}_beam_{z}", (x1 - x0 + 0.1, 0.2, 0.2), ((x0 + x1) / 2, 1.8 * z, tall), M["dark_wood"])
        box(f"{tag}_breast_{z}", (x1 - x0, 0.12, 0.95), ((x0 + x1) / 2, 2.06 * z, 0.48), M["light_wood"])
        n = max(int(round((x1 - x0) / 1.0)), 1)
        for i in range(n):
            x = x0 + (i + 0.5) * (x1 - x0) / n
            box(f"{tag}_merlon_{z}_{i}", (0.5, 0.12, 0.55), (x, 2.06 * z, 1.23), M["wood"] if i % 2 else M["light_wood"])
        for i in range(max(n // 2, 1)):
            x = x0 + (i + 0.5) * (x1 - x0) / max(n // 2, 1)
            rod(f"{tag}_shield_{z}_{i}", (x, 2.12 * z, 0.75), (x, 2.17 * z, 0.75), 0.34, M["team"] if i % 2 == 0 else M["team_dark"], 10)
            ball(f"{tag}_boss_{z}_{i}", 0.07, (x, 2.19 * z, 0.75), M["iron"], 1)


def archer_hoarding(M, goes_on=0):
    """A roof for archers on a rampart section: a breastwork on both sides, a shingle roof in the owner's colour. Where
    the row goes on (1: towards -x, 2: towards +x, 3: both) the roof runs to the edge and the end is left open."""
    tall = 2.5
    edge = 2.0
    for z in (-1, 1):
        for x in (-1.9, 0.0, 1.9):
            box(f"post_{z}_{x}", (0.18, 0.18, tall), (x, 1.8 * z, tall / 2), M["dark_wood"])
            rod(f"knee_{z}_{x}", (x, 1.8 * z, tall - 0.6), (x, 1.5 * z, tall - 0.05), 0.05, M["dark_wood"], 4)
    _hoarding_bay(M, -edge, edge, "bay")
    # A gabled roof across the walkway, its ridge along x.
    x0 = -edge if goes_on & 1 else -edge - 0.25
    x1 = edge if goes_on & 2 else edge + 0.25
    rise = 1.35
    for z in (-1, 1):
        bm = bmesh.new()
        a = bm.verts.new((x0, 0.0, tall + 0.18 + rise))
        b = bm.verts.new((x1, 0.0, tall + 0.18 + rise))
        c = bm.verts.new((x1, z * 2.35, tall + 0.1))
        d = bm.verts.new((x0, z * 2.35, tall + 0.1))
        bm.faces.new([a, b, c, d] if z > 0 else [d, c, b, a])
        o = _from_bm(f"roof_{z}", bm, M["team_shingles"])
        o.modifiers.new("Solidify", "SOLIDIFY").thickness = 0.12
    box("ridge", (x1 - x0, 0.24, 0.14), ((x0 + x1) / 2, 0, tall + 0.18 + rise + 0.08), M["dark_wood"])
    for side in (0, 1):
        if goes_on & (1 << side):
            continue
        x = edge * (side * 2 - 1) * 0.99
        for z in (-1, 1):
            box(f"end_{side}_{z}", (0.12, 0.95, tall), (x, 1.4 * z, tall / 2), M["wood"])
        box(f"end_beam_{side}", (0.16, 3.9, 0.24), (x, 0, tall), M["dark_wood"])
        bm = bmesh.new()
        tri = [bm.verts.new((x, -2.3, tall + 0.12)), bm.verts.new((x, 2.3, tall + 0.12)), bm.verts.new((x, 0, tall + 0.18 + rise))]
        bm.faces.new(tri)
        o = _from_bm(f"gable_{side}", bm, M["wood"])
        o.modifiers.new("Solidify", "SOLIDIFY").thickness = 0.06
        rod(f"pole_{side}", (x, 0, tall + rise + 0.2), (x, 0, tall + rise + 1.4), 0.04, M["dark_wood"], 4)
        sheet(f"flag_{side}", lambda u, v, x=x: Vector((x + 0.02 * math.sin(u * 5), 0.04 + 0.55 * u, tall + rise + 1.35 - 0.3 * v * (1 - 0.4 * u))), 3, 2, M["team"])


MODELS = {
    # Named apart from what tools/build_models.gd writes, so that running it again leaves these alone.
    "ox_wagon": ("units", caravan),
    "scaling_ladder": ("units", ladder),
    "belfry": ("units", siege_tower),
    "steam_gun": ("units", steam_cannon),
    "oil_cauldron": ("buildings", cauldron),
    "wall_ballista": ("buildings", ballista_tower),
    "mantlet": ("units", mantlet),
    "trebuchet": ("units", trebuchet),
    "arrow_turret": ("buildings", arrow_turret),
    "crossbow_turret": ("buildings", crossbow_turret),
    "wall_mangonel": ("buildings", wall_mangonel),
    "archer_hoarding": ("buildings", archer_hoarding),
    # Rows of archer hoardings, by where the row goes on (see Technology.row_models).
    "joined/archer_hoarding_1": ("buildings", lambda M: archer_hoarding(M, 1)),
    "joined/archer_hoarding_2": ("buildings", lambda M: archer_hoarding(M, 2)),
    "joined/archer_hoarding_3": ("buildings", lambda M: archer_hoarding(M, 3)),
}


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    bpy.data.orphans_purge(do_recursive=True)


def build(name, project=None):
    """Builds one model in an empty scene. With a project path, also saves art/blender/<name>.blend and exports
    art/models/<folder>/<name>.glb there."""
    clear()
    folder, make = MODELS[name]
    make(materials())
    if project:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(project, "art", "blender", f"{name.replace('/', '_')}.blend"))
        bpy.ops.export_scene.gltf(filepath=os.path.join(project, "art", "models", folder, f"{name}.glb"), export_format="GLB",
                                  export_apply=True, export_yup=True, export_extras=True)
    return len(bpy.data.objects)


def build_all(project):
    return {name: build(name, project) for name in MODELS}


if __name__ == "__main__" and "--" in sys.argv:
    build_all(sys.argv[sys.argv.index("--") + 1])
