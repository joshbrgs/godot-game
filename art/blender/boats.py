"""Builds Skarnhold's boats in Blender: the drakkar (longship), war galley, river ferry and fishing skiff.

Run inside Blender (the Blender MCP's run_python, or `blender -b --python art/blender/boats.py -- <project>`):

    exec(open("<project>/art/blender/boats.py").read()); build_all("<project>")

Each boat is saved as art/blender/<name>.blend and exported to art/models/units/<name>.glb; bake those with
tools/bake_blender_model.gd. Conventions: metres, the waterline at z = 0, the bow towards +Y (-Z in Godot).
Oars stay separate objects: each rows about its own oarlock like ModelKit's oars (left LEG_A, right LEG_B, ±0.45),
so they move when the boat does.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

# Materials ----------------------------------------------------------------------------------------------------


def _srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1.0]


def _mat(name, hexcol, rough=0.85, metal=0.0, team=False):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = _srgb(hexcol)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    m.diffuse_color = _srgb(hexcol)
    if team:
        m["skarnhold_team"] = True
    if name in SURFACES:
        m["skarnhold_surface"] = SURFACES[name]
    elif "skarnhold_surface" in m:
        del m["skarnhold_surface"]
    return m


## The picture each material gets in the game (shaders/model.gdshader); the rest stay plain colour. Wood and rope run
## along each object's longest side, so pieces of either stay separate objects.
SURFACES = {
    "wood": "WOOD", "dark_wood": "WOOD", "light_wood": "WOOD", "hull_a": "WOOD", "hull_b": "WOOD", "hull_dark_a": "WOOD",
    "hull_dark_b": "WOOD", "iron": "IRON", "dark_iron": "IRON", "steel": "IRON", "leather": "LEATHER", "cloth": "CLOTH",
    "white": "CANVAS", "team_sail": "CANVAS", "rope": "ROPE", "net": "ROPE", "thatch": "THATCH",
}


def materials():
    """Colours from the palette in tools/build_models.gd. Team materials become the owner's colour when baked."""
    return {
        "wood": _mat("wood", "7a5735"), "dark_wood": _mat("dark_wood", "4e3724"), "light_wood": _mat("light_wood", "a07a4c"),
        "hull_a": _mat("hull_a", "6a4b2e"), "hull_b": _mat("hull_b", "5a3f27"),
        "hull_dark_a": _mat("hull_dark_a", "4e3724"), "hull_dark_b": _mat("hull_dark_b", "3f2c1d"),
        "iron": _mat("iron", "7d858c", 0.45, 0.8), "dark_iron": _mat("dark_iron", "4b5157", 0.5, 0.8),
        "steel": _mat("steel", "a7b0b8", 0.35, 0.9), "leather": _mat("leather", "6b4a33"),
        "team": _mat("team", "e0e0e0", 0.9, 0.0, True), "team_dark": _mat("team_dark", "bdbdbd", 0.9, 0.0, True),
        "team_sail": _mat("team_sail", "e0e0e0", 0.9, 0.0, True),
        "cloth": _mat("cloth", "b9ad92"), "white": _mat("white", "dcd8cc"), "rope": _mat("rope", "b9ad92"),
        "skin": _mat("skin", "c99a78"), "thatch": _mat("thatch", "9c8350"), "red": _mat("red", "a8433a"),
        "ember": _mat("ember", "ffb347"), "fish": _mat("fish", "8fa3b3", 0.4, 0.3), "net": _mat("net", "8d8a72"),
    }


# Shapes -------------------------------------------------------------------------------------------------------


def _from_bm(name, bm, material):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in material if isinstance(material, list) else [material]:
        me.materials.append(m)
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


def ball(name, r, at, material, sub=1, squash=1.0):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    bmesh.ops.scale(bm, vec=Vector((1, 1, squash)), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(at), verts=bm.verts)
    return _from_bm(name, bm, material)


def join_into(target, others):
    if not others:
        return target
    everyone = [target] + others
    kw = dict(active_object=target, object=target, selected_objects=everyone, selected_editable_objects=everyone)
    if bpy.context.window_manager.windows:
        kw["window"] = bpy.context.window_manager.windows[0]
    with bpy.context.temp_override(**kw):
        bpy.ops.object.join()
    return target


class Hull:
    """A hull lofted along +Y: stations from stern (t = -1) to bow (t = 1), strakes from keel (s = 0) to gunwale (s = 1)."""

    def __init__(self, length, width, top, depth, sheer=0.3, bow_pow=2.0, stern_ratio=0.0):
        self.length, self.width, self.top, self.depth = length, width, top, depth
        self.sheer, self.bow_pow, self.stern_ratio = sheer, bow_pow, stern_ratio

    def point(self, t, s):
        if t >= 0:
            f = max(1 - t ** self.bow_pow, 0) ** 0.6
        else:
            f = self.stern_ratio + (1 - self.stern_ratio) * max(1 - (-t) ** self.bow_pow, 0) ** 0.6
        hw = self.width / 2 * f
        topz = self.top + self.sheer * t * t
        keel = -self.depth * (1 - 0.6 * abs(t) ** 3)
        return hw * (1 - (1 - s) ** 2.2), t * self.length / 2, keel + (topz - keel) * s ** 1.25

    def at(self, y, s):
        """(half-width, y, z) at a place along the boat, in metres."""
        return self.point(y / (self.length / 2), s)

    def inner_width(self, t, z):
        """Half the width inside the hull at height z, at station t."""
        for k in range(81):
            x, _, zz = self.point(t, k / 80)
            if zz >= z:
                return x
        return self.point(t, 1.0)[0]

    def build(self, name, mats, strakes=6, stations=20, thickness=0.07):
        bm = bmesh.new()
        grid = {}
        for i in range(stations + 1):
            t = -1 + 2 * i / stations
            for j in range(strakes + 1):
                x, y, z = self.point(t, j / strakes)
                for side in (-1, 1):
                    if j == 0 and side == 1:
                        grid[(i, j, 1)] = grid[(i, j, -1)]
                    else:
                        grid[(i, j, side)] = bm.verts.new((x * side, y, z))
        for i in range(stations):
            for j in range(strakes):
                for side in (-1, 1):
                    q = [grid[(i, j, side)], grid[(i + 1, j, side)], grid[(i + 1, j + 1, side)], grid[(i, j + 1, side)]]
                    uniq = list(dict.fromkeys(q if side < 0 else q[::-1]))
                    if len(uniq) >= 3:
                        try:
                            bm.faces.new(uniq).material_index = j % 2
                        except ValueError:
                            pass
        if self.stern_ratio > 0:
            ring = [grid[(0, j, -1)] for j in range(strakes, -1, -1)] + [grid[(0, j, 1)] for j in range(1, strakes + 1)]
            try:
                bm.faces.new(list(dict.fromkeys(ring)))
            except ValueError:
                pass
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.002)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        o = _from_bm(name, bm, list(mats))
        outermost = max(o.data.polygons, key=lambda p: p.center.x)
        if outermost.normal.x < 0:
            for poly in o.data.polygons:
                poly.flip()
        solid = o.modifiers.new("Solidify", "SOLIDIFY")
        solid.thickness = thickness
        solid.offset = -1.0
        return o

    def gunwale(self, name, material, r=0.06, stations=20, skip_ends=0):
        for side in (-1, 1):
            pts = []
            for i in range(skip_ends, stations + 1 - skip_ends):
                x, y, z = self.point(-1 + 2 * i / stations, 1.0)
                pts.append(Vector((x * side, y, z)))
            for k in range(len(pts) - 1):
                rod(f"{name}_{side}_{k}", pts[k], pts[k + 1], r, material, 4)

    def deck(self, name, z, M, span=0.8, stations=12, thickness=0.07):
        """Planks across the boat at height z. Each is as wide as the narrower of its two ends, inside the hull's
        skin, so no corner pokes through the planking."""
        for i in range(stations):
            t0 = -span + 2 * span * i / stations
            t1 = -span + 2 * span * (i + 1) / stations
            hw = min(self.inner_width(t0, z), self.inner_width(t1, z)) - thickness - 0.03
            if hw < 0.08:
                continue
            box(f"{name}_{i}", (hw * 2, (t1 - t0) * self.length / 2 - 0.02, 0.05), (0, (t0 + t1) / 2 * self.length / 2, z),
                M["light_wood"] if i % 2 else M["wood"])


def sail(name, at, width, height, belly, M, mats=("white", "team"), cols=6, rows=4):
    """A square sail hanging from a yard at `at` (its top middle), filled by the wind towards +Y."""
    bm = bmesh.new()
    vs = {}
    for c in range(cols + 1):
        for r in range(rows + 1):
            u, v = c / cols, r / rows
            y = belly * math.sin(math.pi * u) * math.sin(math.pi * (0.15 + 0.85 * v))
            vs[(c, r)] = bm.verts.new(Vector(at) + Vector(((u - 0.5) * width, y, -v * height)))
    for c in range(cols):
        for r in range(rows):
            bm.faces.new([vs[(c, r)], vs[(c, r + 1)], vs[(c + 1, r + 1)], vs[(c + 1, r)]]).material_index = c % 2
    # Sails are canvas, the stripes in the owner's colour too.
    o = _from_bm(name, bm, [M["team_sail" if m == "team" else m] for m in mats])
    o.modifiers.new("Solidify", "SOLIDIFY").thickness = 0.03
    rod(name + "_yard", Vector(at) + Vector((-width / 2 - 0.2, -0.05, 0.05)), Vector(at) + Vector((width / 2 + 0.2, -0.05, 0.05)),
        0.06, M["dark_wood"], 6)
    return o


def oar(name, side, y, pivot_z, hw, length, M, blade=0.5):
    """An oar through the gunwale at (side * hw, y, pivot_z), marked to row about there."""
    lock = Vector((side * hw, y, pivot_z))
    handle = lock + Vector((-side * 0.45, 0, 0.12))
    tip = lock + Vector((side * length * 0.82, 0, -pivot_z - 0.05 - length * 0.08))
    o = rod(name, handle, tip, 0.035, M["light_wood"], 5)
    d = (tip - lock).normalized()
    b = box(name + "_blade", (0.03, 0.16, blade), (0, 0, 0), M["light_wood"])
    b.data.transform(Matrix.Translation(tip - d * blade * 0.4) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())
    join_into(o, [b])
    o["skarnhold_part"] = "LEG_A" if side < 0 else "LEG_B"
    o["skarnhold_pivot_y"] = float(pivot_z)
    o["skarnhold_pivot_z"] = float(-y)
    o["skarnhold_swing"] = 0.45 if side < 0 else -0.45
    return o


def shield(name, side, y, z, r, face, M, x):
    xs = side * x
    s = rod(name, (xs, y, z), (xs + side * 0.05, y, z), r, face, 10)
    boss = ball(name + "_boss", r * 0.25, (xs + side * 0.06, y, z), M["iron"])
    rim = rod(name + "_rim", (xs - side * 0.005, y, z), (xs + side * 0.045, y, z), r * 1.06, M["dark_wood"], 10)
    return join_into(s, [boss, rim])


# Boats --------------------------------------------------------------------------------------------------------


def drakkar(M):
    """The Vikingr longship: double-ended, a dragon at the bow, shields in the owner's colour and white, five oars a side."""
    h = Hull(7.6, 1.9, 0.6, 0.45, sheer=0.75, bow_pow=1.6)
    h.build("hull", (M["hull_a"], M["hull_b"]), strakes=6, stations=24)
    h.gunwale("rail", M["team"], r=0.05, stations=24, skip_ends=1)
    h.deck("deck", 0.12, M, span=0.8, stations=14)
    for k, y in enumerate((1.55, 0.85, 0.12, -0.6, -1.32)):
        x, _, _ = h.at(y, 0.8)
        box(f"bench_{k}", (x * 2 - 0.2, 0.22, 0.07), (0, y + 0.2, 0.35), M["wood"])

    def post(sign, height, n=6, reach=0.55):
        _, y, z = h.point(sign, 1.0)
        return [Vector((0, y + sign * reach * math.sin(a * math.pi * 0.5) - sign * 0.25 * a * a, z + (height - z) * a))
                for a in (k / n for k in range(n + 1))]

    for sign, tag, height in ((1, "bow", 2.15), (-1, "stern", 1.85)):
        pts = post(sign, height)
        for k in range(len(pts) - 1):
            rod(f"{tag}_post_{k}", pts[k], pts[k + 1], 0.11 - 0.008 * k, M["dark_wood"], 6)
    tail = post(-1, 1.85)[-1]
    rod("stern_curl", tail, tail + Vector((0, 0.3, 0.15)), 0.06, M["dark_wood"], 5)
    ball("stern_knot", 0.09, tail + Vector((0, 0.33, 0.17)), M["dark_wood"])
    head = post(1, 2.15)[-1]
    box("dragon_head", (0.24, 0.55, 0.26), head + Vector((0, 0.18, 0.05)), M["dark_wood"], rot=(-8, 0, 0))
    box("dragon_jaw", (0.18, 0.4, 0.08), head + Vector((0, 0.27, -0.1)), M["red"], rot=(-20, 0, 0))
    for s in (-1, 1):
        rod(f"dragon_horn_{s}", head + Vector((0.08 * s, -0.02, 0.15)), head + Vector((0.16 * s, -0.22, 0.42)), 0.04, M["white"], 4, r2=0.005)
        box(f"dragon_eye_{s}", (0.03, 0.06, 0.05), head + Vector((0.12 * s, 0.32, 0.1)), M["ember"])
    mast_y = -0.1
    rod("mast", (0, mast_y, 0.1), (0, mast_y, 4.8), 0.09, M["dark_wood"], 6, r2=0.06)
    sail("sail", (0, mast_y + 0.12, 4.35), 2.9, 2.5, 0.38, M, mats=("white", "team"))
    rod("stay_front", (0, mast_y, 4.7), (0, 3.3, 0.9), 0.015, M["rope"], 4)
    rod("stay_back", (0, mast_y, 4.7), (0, -3.3, 0.85), 0.015, M["rope"], 4)
    for k, y in enumerate((1.55, 0.85, 0.12, -0.6, -1.32, -2.0)):
        for s in (-1, 1):
            x, _, z = h.at(y, 0.93)
            shield(f"shield_{k}_{s}", s, y, z - 0.02, 0.27, M["team"] if k % 2 == 0 else M["white"], M, x + 0.03)
    for k, y in enumerate((1.2, 0.48, -0.24, -0.96, -1.68)):
        for s in (-1, 1):
            x, _, z = h.at(y, 1.0)
            oar(f"oar_{k}_{'L' if s < 0 else 'R'}", s, y, z, x, 2.4, M)


def war_galley(M):
    """A ballista on a bow platform, a fighting castle at the stern, an iron ram at the waterline, four oars a side."""
    h = Hull(7.4, 2.4, 0.95, 0.55, sheer=0.35, bow_pow=2.2, stern_ratio=0.62)
    top = h.top
    h.build("hull", (M["hull_dark_a"], M["hull_dark_b"]), strakes=7, stations=24)
    h.gunwale("rail", M["team"], r=0.06, stations=24, skip_ends=1)
    h.deck("deck", 0.3, M, span=0.85, stations=14)
    rod("ram", (0, 3.2, -0.08), (0, 4.15, -0.12), 0.22, M["iron"], 6, r2=0.04)
    rod("ram_collar", (0, 3.15, -0.08), (0, 3.35, -0.08), 0.26, M["dark_iron"], 6)
    for s in (-1, 1):
        x, _, z = h.at(3.0, 0.75)
        box(f"eye_{s}", (0.04, 0.34, 0.16), (s * (x + 0.02), 3.0, z), M["white"], rot=(0, 0, -s * 18))
        box(f"pupil_{s}", (0.05, 0.12, 0.12), (s * (x + 0.04), 3.05, z), M["dark_iron"], rot=(0, 0, -s * 18))
    cy = -2.75
    box("castle", (2.0, 1.6, 1.1), (0, cy, top + 0.2), M["wood"])
    for s in (-1, 1):
        for k in range(3):
            box(f"merlon_side_{s}_{k}", (0.12, 0.3, 0.3), (s * 0.94, cy - 0.55 + k * 0.55, top + 0.9), M["light_wood"])
            box(f"merlon_end_{s}_{k}", (0.3, 0.12, 0.3), (-0.6 + k * 0.6, cy + s * 0.74, top + 0.9), M["light_wood"])
    box("castle_trim", (2.06, 1.66, 0.1), (0, cy, top + 0.76), M["dark_wood"])
    rod("banner_pole", (0.7, cy - 0.5, top + 0.75), (0.7, cy - 0.5, top + 2.4), 0.03, M["dark_wood"], 4)
    box("banner", (0.03, 0.6, 0.4), (0.7, cy - 0.2, top + 2.15), M["team"])
    fy = 1.95
    box("platform", (1.6, 1.3, 0.12), (0, fy, top + 0.05), M["light_wood"])
    for sx in (-1, 1):
        for sy in (-1, 1):
            rod(f"platform_leg_{sx}{sy}", (sx * 0.65, fy + sy * 0.5, 0.3), (sx * 0.65, fy + sy * 0.5, top), 0.05, M["dark_wood"], 4)
    rod("ballista_post", (0, fy - 0.05, top + 0.1), (0, fy - 0.05, top + 0.6), 0.09, M["dark_wood"], 6)
    box("ballista_stock", (0.2, 1.4, 0.16), (0, fy + 0.05, top + 0.68), M["wood"])
    for s in (-1, 1):
        rod(f"ballista_arm_{s}", (0.1 * s, fy + 0.45, top + 0.7), (0.78 * s, fy + 0.15, top + 0.72), 0.04, M["dark_wood"], 5)
        rod(f"ballista_string_{s}", (0.78 * s, fy + 0.15, top + 0.72), (0, fy - 0.4, top + 0.74), 0.012, M["rope"], 4)
        rod(f"ballista_skein_{s}", (0.18 * s, fy + 0.45, top + 0.55), (0.18 * s, fy + 0.45, top + 0.85), 0.06, M["rope"], 6)
    rod("bolt", (0, fy - 0.35, top + 0.8), (0, fy + 0.9, top + 0.8), 0.025, M["light_wood"], 4)
    rod("bolt_head", (0, fy + 0.9, top + 0.8), (0, fy + 1.08, top + 0.8), 0.05, M["steel"], 4, r2=0.0)
    mast_y = -0.5
    rod("mast", (0, mast_y, 0.3), (0, mast_y, 5.6), 0.11, M["dark_wood"], 6, r2=0.07)
    sail("sail", (0, mast_y + 0.14, 5.15), 3.0, 2.9, 0.42, M, mats=("team", "white"), cols=5)
    rod("stay_front", (0, mast_y, 5.5), (0, 2.6, top + 0.1), 0.016, M["rope"], 4)
    rod("stay_back", (0, mast_y, 5.5), (0, -2.0, top + 0.75), 0.016, M["rope"], 4)
    for k, y in enumerate((1.2, 0.4, -0.4, -1.2)):
        for s in (-1, 1):
            x, _, z = h.at(y, 0.9)
            shield(f"shield_{k}_{s}", s, y, z, 0.28, M["team"] if k % 2 == 0 else M["steel"], M, x + 0.03)
    for k, y in enumerate((0.8, 0.0, -0.8, -1.6)):
        for s in (-1, 1):
            x, _, z = h.at(y, 1.0)
            oar(f"oar_{k}_{'L' if s < 0 else 'R'}", s, y, z - 0.05, x, 2.8, M)


def river_ferry(M):
    """Broad and flat, benches along the sides, cargo at the stern, a ramp raised at the bow, three oars a side."""
    h = Hull(6.0, 2.5, 0.6, 0.35, sheer=0.15, bow_pow=3.0, stern_ratio=0.8)
    top = h.top
    h.build("hull", (M["hull_a"], M["hull_b"]), strakes=5, stations=20)
    h.gunwale("rail", M["team"], r=0.06, stations=20)
    h.deck("deck", 0.08, M, span=0.9, stations=12)
    for s in (-1, 1):
        for k, y in enumerate((1.0, 0.0, -1.0)):
            x, _, _ = h.at(y, 0.85)
            box(f"bench_{s}_{k}", (0.42, 0.85, 0.07), (s * (x - 0.34), y, 0.38), M["light_wood"])
            box(f"bench_leg_{s}_{k}", (0.08, 0.6, 0.3), (s * (x - 0.34), y, 0.22), M["dark_wood"])
    box("crate_a", (0.55, 0.55, 0.5), (-0.55, -2.15, 0.33), M["light_wood"], rot=(0, 0, 12))
    box("crate_b", (0.45, 0.45, 0.4), (-0.5, -2.2, 0.78), M["wood"], rot=(0, 0, -8))
    rod("barrel", (0.15, -2.3, 0.08), (0.15, -2.3, 0.66), 0.24, M["wood"], 8)
    for k in range(2):
        rod(f"barrel_hoop_{k}", (0.15, -2.3, 0.18 + k * 0.36), (0.15, -2.3, 0.24 + k * 0.36), 0.25, M["dark_iron"], 8)
    ball("sack_a", 0.25, (0.72, -2.0, 0.3), M["cloth"], 1, 0.7)
    ball("sack_b", 0.22, (0.62, -1.62, 0.28), M["cloth"], 1, 0.65)
    hinge = Vector((0, 2.55, top + 0.1))
    lean = math.radians(18)
    d = Vector((0, -math.sin(lean), math.cos(lean)))
    center = hinge + d * 0.75
    rot = (math.degrees(math.atan2(d.z, d.y)), 0, 0)
    box("ramp", (1.1, 1.5, 0.08), center, M["light_wood"], rot=rot)
    for s in (-1, 1):
        box(f"ramp_cleat_{s}", (0.08, 1.4, 0.05), center + Vector((s * 0.42, 0, 0)) + Vector((0, math.cos(lean), math.sin(lean))) * 0.06,
            M["dark_wood"], rot=rot)
        rod(f"ramp_rope_{s}", hinge + d * 1.45 + Vector((s * 0.45, 0, 0)), (s * 0.06, -0.3, 2.4), 0.015, M["rope"], 4)
    rod("ramp_hinge", (-0.55, 2.55, top + 0.1), (0.55, 2.55, top + 0.1), 0.05, M["dark_iron"], 6)
    rod("steering_oar", (0.9, -2.7, 1.1), (1.25, -3.6, -0.3), 0.045, M["light_wood"], 5)
    box("steering_blade", (0.04, 0.2, 0.7), (1.22, -3.55, -0.15), M["light_wood"], rot=(55, 0, 20))
    mast_y = -0.3
    rod("mast", (0, mast_y, 0.08), (0, mast_y, 4.3), 0.09, M["dark_wood"], 6, r2=0.06)
    sail("sail", (0, mast_y + 0.12, 3.95), 2.6, 2.2, 0.34, M, mats=("white", "team"))
    rod("stay_front", (0, mast_y, 4.2), (0, 2.6, top + 0.1), 0.015, M["rope"], 4)
    rod("stay_back", (0, mast_y, 4.2), (0, -2.8, top + 0.1), 0.015, M["rope"], 4)
    for k, y in enumerate((0.7, -0.2, -1.1)):
        for s in (-1, 1):
            x, _, z = h.at(y, 1.0)
            oar(f"oar_{k}_{'L' if s < 0 else 'R'}", s, y, z, x, 2.2, M)


def fishing_skiff(M):
    """A small boat with a patched sail, a fisherman in the owner's colour, nets and a basket of fish."""
    h = Hull(3.4, 1.35, 0.42, 0.3, sheer=0.18, bow_pow=1.8, stern_ratio=0.5)
    top = h.top
    h.build("hull", (M["hull_a"], M["hull_b"]), strakes=5, stations=16, thickness=0.05)
    h.gunwale("rail", M["team"], r=0.04, stations=16)
    h.deck("deck", 0.02, M, span=0.85, stations=8, thickness=0.05)
    for k, y in enumerate((0.75, -0.45)):
        x, _, _ = h.at(y, 0.85)
        box(f"thwart_{k}", (x * 2 - 0.16, 0.2, 0.05), (0, y, 0.28), M["light_wood"])
    mast_y = 0.35
    rod("mast", (0, mast_y, 0.05), (0, mast_y, 2.7), 0.06, M["dark_wood"], 6, r2=0.04)
    sail("sail", (0, mast_y + 0.1, 2.45), 1.3, 1.4, 0.22, M, mats=("cloth", "white"), cols=4, rows=3)
    box("patch", (0.3, 0.02, 0.28), (0.25, mast_y + 0.27, 1.75), M["net"])
    rod("stay", (0, mast_y, 2.6), (0, 1.65, top + 0.15), 0.012, M["rope"], 4)
    fy = -0.62
    rod("fisher_body", (0, fy, 0.28), (0, fy, 0.85), 0.25, M["team"], 8, r2=0.19)
    ball("fisher_head", 0.13, (0, fy, 1.0), M["skin"])
    rod("fisher_hat", (0, fy, 1.08), (0, fy, 1.2), 0.27, M["thatch"], 8, r2=0.08)
    for s in (-1, 1):
        rod(f"fisher_arm_{s}", (0.2 * s, fy + 0.02, 0.78), (0.32, fy + 0.32, 0.62), 0.055, M["team_dark"], 5)
    rod("rod", (0.32, fy + 0.25, 0.55), (0.95, fy + 1.55, 1.55), 0.018, M["dark_wood"], 4, r2=0.008)
    rod("line", (0.95, fy + 1.55, 1.55), (1.15, fy + 1.75, -0.05), 0.004, M["white"], 3)
    ball("nets", 0.32, (-0.12, 1.12, 0.18), M["net"], 1, 0.55)
    ball("nets_b", 0.22, (0.15, 1.28, 0.2), M["net"], 1, 0.5)
    rod("basket", (-0.32, 0.05, 0.03), (-0.32, 0.05, 0.36), 0.2, M["thatch"], 8, r2=0.23)
    for k in range(3):
        box(f"fish_{k}", (0.07, 0.24, 0.05), (-0.32 + (k - 1) * 0.07, 0.05 + (k - 1) * 0.04, 0.38 + k * 0.02), M["fish"],
            rot=(0, 0, 30 * (k - 1)))


BOATS = {"drakkar": drakkar, "war_galley": war_galley, "river_ferry": river_ferry, "fishing_skiff": fishing_skiff}


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    bpy.data.orphans_purge(do_recursive=True)


def build(name, project=None):
    """Builds one boat in an empty scene: the hull and everything that stands still joined, the oars apart. With a
    project path, also saves art/blender/<name>.blend and exports art/models/units/<name>.glb there."""
    clear()
    BOATS[name](materials())
    oars = [o for o in bpy.data.objects if o.name.startswith("oar_")]
    hull = bpy.data.objects["hull"]
    join_into(hull, [o for o in bpy.data.objects if o.type == "MESH" and o not in oars and o is not hull])
    hull.name = name
    if project:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(project, "art", "blender", f"{name}.blend"))
        bpy.ops.export_scene.gltf(filepath=os.path.join(project, "art", "models", "units", f"{name}.glb"), export_format="GLB",
                                  export_apply=True, export_yup=True, export_extras=True)
    return hull


def build_all(project):
    for name in BOATS:
        build(name, project)


if __name__ == "__main__" and "--" in sys.argv:
    build_all(sys.argv[sys.argv.index("--") + 1])
