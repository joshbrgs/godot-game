"""Builds Skarnhold's gates in Blender: the gate that takes the place of a section of palisade, stone or fortified wall
(three tiers, alone or in a row of up to three), and the leaves that close it.

Run inside Blender with this folder on sys.path:

    import gates; gates.build_all("<project>")

Each model is saved as art/blender/<name>.blend and exported to art/models/buildings/<name>.glb; bake those with
tools/bake_blender_model.gd. Conventions as in siege.py: metres, z = 0 is the ground, the game's x is Blender's x.
- palisade_gate_<tier>: one 2 m cell of wall along x with its middle at the origin. The opening is 4.64, 5.28 or 6.08 m
  high (the old gates as they were stretched), between towers at x = -0.95 and 0.95.
- joined/palisade_gate_<tier>_<goes_on>: the same in a row. Where it goes on (1: towards -x, 2: towards +x, 3: both)
  there is no tower, and the lintel runs on to the next one.
- gatehouse, joined/gatehouse_<goes_on>: the gatehouse over a rampart's gateway; zero is the walkway, 3.6 m up.
- doors/gatehouse_leaf: its leaf, 4.2 m tall, iron-bound.
- doors/gate_leaf_<tier>: one leaf, a metre wide and the opening's height. It hangs at the origin, reaches along +x and
  is stretched to fit (see Building._hang_doors), so nothing on it may be round.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

import siege
from siege import ball, box, pyramid, rod, sheet

# As tall as the old gates once build_models.gd stretched them (TALLER["gate"] = 1.6), next to walls 5.9 to 7 m tall.
OPENING = {1: 4.64, 2: 5.28, 3: 6.08}
TOWER_X = 0.95


def _logs(tag, x, tall, M):
    """A tower of three sharpened logs across the wall, bound by beams."""
    for k, y in enumerate((-0.75, 0.0, 0.75)):
        h = tall + 0.12 * ((k * 2) % 3)
        rod(f"{tag}_log_{k}", (x, y, 0), (x, y, h), 0.28, M["wood"] if k % 2 else M["light_wood"], 7, r2=0.24)
        rod(f"{tag}_tip_{k}", (x, y, h), (x, y, h + 0.45), 0.24, M["wood"], 7, r2=0.0)
    for z in (0.8, tall * 0.45, tall - 0.6):
        box(f"{tag}_band_{z}", (0.64, 2.1, 0.14), (x, 0, z), M["dark_wood"])
    for s in (-1, 1):
        rod(f"{tag}_brace_{s}", (x, s * 1.05, 0), (x, s * 0.45, 2.4), 0.09, M["dark_wood"], 5)


def _pier(tag, x, tall, M, stone):
    """A stone tower with a plinth, a slit on each face, a cornice and merlons."""
    box(f"{tag}_plinth", (0.95, 2.5, 0.7), (x, 0, 0.35), M["dark_stone"])
    box(f"{tag}_body", (0.75, 2.3, tall - 0.7), (x, 0, 0.7 + (tall - 0.7) / 2), M[stone])
    for k in range(int(tall // 0.9)):
        box(f"{tag}_course_{k}", (0.78, 2.33, 0.05), (x, 0, 0.9 + 0.9 * k), M["pale_stone" if stone == "stone" else "stone"])
    for s in (-1, 1):
        for z in (tall - 1.6, tall * 0.45):
            box(f"{tag}_slit_{s}_{z}", (0.12, 0.08, 0.8), (x, s * 1.16, z), M["hollow"])
        box(f"{tag}_quoin_{s}", (0.8, 0.2, tall - 0.7), (x, s * 1.08, 0.7 + (tall - 0.7) / 2), M["pale_stone" if stone == "stone" else "stone"])
    box(f"{tag}_cornice", (0.95, 2.5, 0.25), (x, 0, tall + 0.125), M["pale_stone"])
    for k, y in enumerate((-1.0, 0.0, 1.0)):
        box(f"{tag}_merlon_{k}", (0.95, 0.45, 0.4), (x, y, tall + 0.45), M[stone])


def _banner(tag, x, y, top, length, M):
    sheet(tag, lambda u, v: Vector((x + (u - 0.5) * 0.42, y + 0.015 * math.sin(v * 5), top - length * v * (1 - 0.25 * abs(u - 0.5) * 2))), 3, 4, M["team"])


def palisade_gate(M, tier, goes_on=0):
    opening = OPENING[tier]
    tall = opening + 2.4
    stone = "stone" if tier == 2 else "pale_stone"
    for side in (0, 1):
        if goes_on & (1 << side):
            continue
        way = side * 2 - 1
        x = TOWER_X * way
        if tier == 1:
            _logs(f"tower_{side}", x, tall, M)
            # A platform on top for a lookout, with a rail.
            box(f"perch_{side}", (0.75, 2.2, 0.1), (x, 0, tall - 0.35), M["light_wood"])
            for s in (-1, 1):
                _banner(f"banner_{side}_{s}", x, s * 1.08, opening - 0.2, 1.8, M)
        else:
            _pier(f"tower_{side}", x, tall, M, stone)
            for s in (-1, 1):
                _banner(f"banner_{side}_{s}", x, s * 1.27, opening, 2.2, M)
            if tier == 3:
                # A pointed roof over each tower in the owner's colour.
                for k, y in enumerate((-0.75, 0.75)):
                    box(f"turret_{side}_{k}", (0.9, 0.9, 0.9), (x, y, tall + 0.7), M["pale_stone"])
                    pyramid(f"turret_roof_{side}_{k}", (x, y, tall + 1.15), 0.55, 1.1, M["team_shingles"])
                    rod(f"turret_finial_{side}_{k}", (x, y, tall + 2.25), (x, y, tall + 2.6), 0.03, M["dark_iron"], 4)
        # Brackets under the lintel where it meets the tower.
        for y in (-0.45, 0.45):
            box(f"bracket_{side}_{y}", (0.8, 0.5, 0.22), (0.42 * way, y, opening - 0.3), M["dark_wood" if tier == 1 else stone], rot=(0, 40 * way, 0))
    x0 = -1.0 if goes_on & 1 else -TOWER_X + 0.3
    x1 = 1.0 if goes_on & 2 else TOWER_X - 0.3
    mid, span = (x0 + x1) / 2, x1 - x0
    if tier == 1:
        for y in (-0.6, 0.6):
            box(f"lintel_{y}", (span, 0.34, 0.34), (mid, y, opening + 0.17), M["dark_wood"])
        box("walk", (span, 1.7, 0.1), (mid, 0, opening + 0.39), M["light_wood"])
        for i in range(max(int(round(span / 0.5)), 1)):
            for s in (-1, 1):
                x = x0 + (i + 0.5) * span / max(int(round(span / 0.5)), 1)
                box(f"board_{i}_{s}", (0.42, 0.1, 0.6 + 0.08 * (i % 2)), (x, s * 0.82, opening + 0.74), M["wood"] if i % 2 else M["light_wood"])
    else:
        box("lintel", (span, 1.7, 0.75), (mid, 0, opening + 0.375), M[stone])
        box("lintel_cap", (span, 1.9, 0.14), (mid, 0, opening + 0.82), M["pale_stone"])
        for s in (-1, 1):
            box(f"keystone_{s}", (0.36, 0.1, 0.6), (0, s * 0.86, opening + 0.3), M["pale_stone" if stone == "stone" else "stone"]) if not goes_on else None
            for i in range(max(int(round(span / 1.0)), 1)):
                x = x0 + (i + 0.5) * span / max(int(round(span / 1.0)), 1)
                box(f"crenel_{s}_{i}", (0.5, 0.3, 0.4), (x, s * 0.8, opening + 1.09), M[stone])
        if tier == 3:
            # Murder holes over the way in, on corbels.
            for i in range(3):
                for s in (-1, 1):
                    box(f"corbel_{s}_{i}", (0.18, 0.25, 0.3), (mid - span / 3 + i * span / 3, s * 0.95, opening + 0.55), M["pale_stone"])
        box("shield", (0.5, 0.05, 0.55), (mid, -0.89, opening + 0.35), M["team"]) if not goes_on & 1 else None
    # The way through, across the whole cell, so that the foundation can lie below it (see Building._show): logs laid
    # side by side in the wooden gate, setts of stone in the others, each a little proud of the next, and a kerb at
    # each end.
    width = span + 0.2
    if tier == 1:
        box("threshold", (width, 2.0, 0.03), (mid, 0, 0.015), M["dark_wood"])
        for i in range(10):
            y = -0.9 + i * 0.2
            r = 0.085 + 0.012 * ((i * 7) % 3)
            rod(f"log_{i}", (mid - width / 2, y, -0.035), (mid + width / 2, y + 0.02 * ((i % 2) * 2 - 1), -0.035), r,
                M["wood" if i % 3 else "dark_wood"], 7)
    else:
        box("threshold", (width, 2.0, 0.04), (mid, 0, 0.02), M["dark_stone"])
        rows = 8
        for j in range(rows):
            y = -0.875 + j * 0.25
            across = max(int(round(width / 0.32)), 2)
            for i in range(across):
                x = mid - width / 2 + (i + 0.5 + (0.5 if j % 2 else 0.0)) * width / across
                if x > mid + width / 2 - 0.1:
                    continue
                lift = 0.012 * (((i * 5 + j * 3) % 4) - 1.5)
                box(f"sett_{j}_{i}", (width / across - 0.03, 0.22, 0.06), (x, y, 0.05 + lift), M["stone" if (i + j) % 3 else "pale_stone"])
        for s in (-1, 1):
            box(f"kerb_{s}", (width, 0.16, 0.1), (mid, s * 0.94, 0.05), M["pale_stone"])


def gate_leaf(M, tier, height=None):
    """One leaf of the gate, 1 m along +x from its hinge, square-cut only, because it is stretched to fit."""
    height = height or OPENING[tier]
    for i in range(4):
        box(f"plank_{i}", (0.24, 0.12, height - 0.06), (0.125 + 0.25 * i, 0, 0.03 + (height - 0.06) / 2), M["wood"] if i % 2 else M["light_wood"])
    for s in (-1, 1):
        for x in (0.05, 0.95):
            box(f"stile_{s}_{x}", (0.09, 0.06, height - 0.06), (x, 0.08 * s, 0.03 + (height - 0.06) / 2), M["dark_wood"])
        box(f"top_rail_{s}", (1.0, 0.06, 0.16), (0.5, 0.08 * s, height - 0.1), M["dark_wood"])
        # A brace across, the way a real door is kept square.
        box(f"brace_{s}", (0.07, 0.05, math.hypot(0.8, height * 0.3)), (0.5, 0.085 * s, height * 0.3), M["dark_wood"],
            rot=(0, math.degrees(math.atan2(0.8, height * 0.3)), 0))
        for k in range(3):
            z = height * (0.14 + 0.32 * k)
            box(f"strap_{s}_{k}", (0.97, 0.05, 0.15), (0.5, 0.1 * s, z), M["dark_iron"])
            if tier > 1:
                for j in range(4):
                    box(f"stud_{s}_{k}_{j}", (0.06, 0.05, 0.08), (0.125 + 0.25 * j, 0.13 * s, z + 0.02), M["iron"])
        box(f"handle_{s}", (0.07, 0.06, 0.3), (0.88, 0.12 * s, height * 0.36), M["iron"])
    if tier == 3:
        for s in (-1, 1):
            box(f"team_panel_{s}", (0.5, 0.02, 0.6), (0.5, 0.135 * s, height * 0.65), M["team"])


RAMPART_TOP = 3.6
GATEHOUSE_LEAF = RAMPART_TOP + 0.6


def gatehouse(M, goes_on=0):
    """The gatehouse around a rampart's gateway: on both faces, towers that rise above the walkway with pointed roofs in
    the owner's colour, and between them a gallery to drop things through. Zero is the walkway; the ground is 3.6 m down.
    Where the row goes on (as for palisade_gate) there are no towers at that end."""
    ground, up = -RAMPART_TOP, 2.7
    for face in (-1, 1):
        y = 1.98 * face
        for side in (0, 1):
            if goes_on & (1 << side):
                continue
            way = side * 2 - 1
            x = 1.72 * way
            box(f"tower_{face}_{side}", (0.95, 0.75, RAMPART_TOP + up), (x, y, ground + (RAMPART_TOP + up) / 2), M["stone"])
            box(f"plinth_{face}_{side}", (1.15, 0.95, 0.8), (x, y, ground + 0.4), M["dark_stone"])
            for k in range(6):
                box(f"course_{face}_{side}_{k}", (0.98, 0.78, 0.05), (x, y, ground + 1.2 + 0.95 * k), M["pale_stone"])
            box(f"tower_cap_{face}_{side}", (1.1, 0.9, 0.22), (x, y, up + 0.11), M["pale_stone"])
            for k in (-1, 1):
                box(f"merlon_{face}_{side}_{k}", (0.36, 0.9, 0.42), (x + 0.35 * k, y, up + 0.43), M["stone"])
            box(f"slit_{face}_{side}", (0.13, 0.08, 0.75), (x, y + 0.38 * face, 1.4), M["hollow"])
            box(f"slit_low_{face}_{side}", (0.13, 0.08, 0.75), (x, y + 0.38 * face, ground + 2.0), M["hollow"])
            _banner(f"banner_{face}_{side}", x, y + 0.4 * face, -0.2, 1.6, M)
            # The arch leans on them.
            box(f"arch_{face}_{side}", (0.95, 0.5, 0.3), (1.05 * way, y, 0.38), M["pale_stone"], rot=(0, 38 * way, 0))
            # A little roof over the top, for those who watch from it.
            for k in (-1, 1):
                rod(f"roof_post_{face}_{side}_{k}", (x + 0.4 * k, y, up + 0.22), (x + 0.4 * k, y, up + 1.3), 0.05, M["dark_wood"], 4)
            pyramid(f"roof_{face}_{side}", (x, y, up + 1.3), 0.62, 0.9, M["team_shingles"])
        x0 = -2.0 if goes_on & 1 else -1.25
        x1 = 2.0 if goes_on & 2 else 1.25
        mid, span = (x0 + x1) / 2, x1 - x0
        box(f"lintel_{face}", (4.0 if goes_on else span + 0.1, 0.6, 0.55), (0 if goes_on else mid, y, 0.7), M["pale_stone"])
        box(f"walk_{face}", (4.0, 0.8, 0.16), (0, y, 1.25 + 0.08), M["stone"])
        # The gallery: corbels with gaps between them, and a breastwork with crenels.
        for i in range(5):
            box(f"corbel_{face}_{i}", (0.22, 0.35, 0.35), (-1.6 + 0.8 * i, y + 0.38 * face, 1.1), M["pale_stone"])
        for i in range(3):
            box(f"crenel_{face}_{i}", (0.6, 0.4, 0.42), (-1.1 + 1.1 * i, y + 0.12 * face, 1.62), M["stone"])
        box(f"crest_{face}", (0.9, 0.06, 0.42), (0, y + 0.32 * face, 0.76), M["team"])
        # The portcullis, drawn up, its teeth showing under the lintel.
        for i in range(7):
            x = -1.05 + 0.35 * i
            box(f"portcullis_bar_{face}_{i}", (0.06, 0.06, 0.5), (x, y - 0.33 * face, 0.4), M["dark_iron"])
            rod(f"portcullis_tooth_{face}_{i}", (x, y - 0.33 * face, 0.15), (x, y - 0.33 * face, 0.02), 0.04, M["dark_iron"], 4, r2=0.0)
        box(f"portcullis_rail_{face}", (2.3, 0.07, 0.08), (0, y - 0.33 * face, 0.5), M["dark_iron"])


def _models():
    out = {}
    for tier in (1, 2, 3):
        out[f"palisade_gate_{tier}"] = (lambda M, t=tier: palisade_gate(M, t, 0))
        for goes_on in (1, 2, 3):
            out[f"joined/palisade_gate_{tier}_{goes_on}"] = (lambda M, t=tier, g=goes_on: palisade_gate(M, t, g))
        out[f"doors/gate_leaf_{tier}"] = (lambda M, t=tier: gate_leaf(M, t))
    out["gatehouse"] = gatehouse
    for goes_on in (1, 2, 3):
        out[f"joined/gatehouse_{goes_on}"] = (lambda M, g=goes_on: gatehouse(M, g))
    out["doors/gatehouse_leaf"] = (lambda M: gate_leaf(M, 3, GATEHOUSE_LEAF))
    return out


MODELS = _models()


def build(name, project=None):
    siege.clear()
    MODELS[name](siege.materials())
    if project:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(project, "art", "blender", f"{name.split('/')[-1]}.blend"))
        bpy.ops.export_scene.gltf(filepath=os.path.join(project, "art", "models", "buildings", f"{name}.glb"), export_format="GLB",
                                  export_apply=True, export_yup=True, export_extras=True)
    return len(bpy.data.objects)


def build_all(project):
    return {name: build(name, project) for name in MODELS}
