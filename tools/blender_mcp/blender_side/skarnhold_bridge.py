"""Runs inside Blender. Takes commands as JSON lines over a local socket and carries them out with bpy.

Two ways to run it, with the same commands:

* Live, in a Blender window: it is a startup script (installed by `blender-mcp-install`). A thread takes in
  requests and a timer carries them out on Blender's main thread, so you can watch and touch the scene.
* Headless: `blender -b --factory-startup --python skarnhold_bridge.py -- --port 9877`. The main thread
  waits on the socket itself, since nothing else needs it.

Only standard library and bpy: this runs on Blender's own Python. Listens on 127.0.0.1 only. `run_python`
runs whatever it is given, so never bind it anywhere else.

Conventions for Skarnhold (see README in this folder): metres, models stand on z = 0, and face +Y in Blender,
which is -Z in Godot after export.
"""

from __future__ import annotations

import contextlib
import io
import json
import math
import os
import queue
import socket
import sys
import tempfile
import threading
import traceback
from typing import Any, Callable

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

PROTOCOL_VERSION = 1
LIVE_PORT = 9876
HOST = "127.0.0.1"


class CommandError(Exception):
    """A request that can't be carried out. Its type and message go back to the caller."""

    def __init__(self, kind: str, message: str) -> None:
        super().__init__(message)
        self.kind = kind


# Helpers ----------------------------------------------------------------------------------------------------


def _obj(name: str) -> bpy.types.Object:
    found = bpy.data.objects.get(name)
    if found is None:
        raise CommandError("not_found", f"no object called {name!r}")
    return found


def _vec(value: Any, default: tuple[float, float, float]) -> Vector:
    if value is None:
        return Vector(default)
    if isinstance(value, (int, float)):
        return Vector((value, value, value))
    if len(value) != 3:
        raise CommandError("invalid", f"expected 3 numbers, got {value!r}")
    return Vector(value)


def _radians(degrees: Any) -> Euler:
    d = _vec(degrees, (0.0, 0.0, 0.0))
    return Euler((math.radians(d.x), math.radians(d.y), math.radians(d.z)))


def _round(values: Any, digits: int = 4) -> list[float]:
    return [round(float(v), digits) for v in values]


def _triangles(obj: bpy.types.Object) -> int:
    if obj.type != "MESH":
        return 0
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    try:
        return sum(len(p.vertices) - 2 for p in mesh.polygons)
    finally:
        evaluated.to_mesh_clear()


def _world_bounds(objects: list[bpy.types.Object]) -> tuple[Vector, Vector] | None:
    low = Vector((math.inf,) * 3)
    high = Vector((-math.inf,) * 3)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    found = False
    for obj in objects:
        if obj.type not in {"MESH", "CURVE", "SURFACE", "META", "FONT"}:
            continue
        evaluated = obj.evaluated_get(depsgraph)
        for corner in evaluated.bound_box:
            point = evaluated.matrix_world @ Vector(corner)
            low = Vector(map(min, low, point))
            high = Vector(map(max, high, point))
            found = True
    return (low, high) if found else None


def _describe(obj: bpy.types.Object) -> dict[str, Any]:
    info: dict[str, Any] = {
        "name": obj.name,
        "type": obj.type,
        "location": _round(obj.location),
        "rotation_deg": _round((math.degrees(a) for a in obj.rotation_euler), 2),
        "scale": _round(obj.scale),
        "dimensions": _round(obj.dimensions),
        "parent": obj.parent.name if obj.parent else None,
        "visible": obj.visible_get(),
    }
    if obj.type == "MESH":
        info["triangles"] = _triangles(obj)
        info["materials"] = [m.name for m in obj.data.materials if m]
        info["modifiers"] = [{"name": m.name, "type": m.type} for m in obj.modifiers]
    if obj.type == "ARMATURE":
        info["bones"] = [b.name for b in obj.data.bones]
    if obj.animation_data and obj.animation_data.action:
        info["action"] = obj.animation_data.action.name
    return info


def _link(obj: bpy.types.Object, collection: str | None) -> None:
    if collection:
        target = bpy.data.collections.get(collection)
        if target is None:
            target = bpy.data.collections.new(collection)
            bpy.context.scene.collection.children.link(target)
    else:
        target = bpy.context.scene.collection
    target.objects.link(obj)


def _override(**extra: Any) -> Any:
    """A context for operators that works both from a timer in a window and headless."""
    window = bpy.context.window or (bpy.context.window_manager.windows[0] if bpy.context.window_manager.windows else None)
    base: dict[str, Any] = {"scene": bpy.context.scene, "view_layer": bpy.context.view_layer}
    if window is not None:
        base["window"] = window
    base.update(extra)
    return bpy.context.temp_override(**base)


# Commands ---------------------------------------------------------------------------------------------------


def ping(_: dict[str, Any]) -> dict[str, Any]:
    return {
        "protocol": PROTOCOL_VERSION,
        "blender": bpy.app.version_string,
        "background": bpy.app.background,
        "file": bpy.data.filepath or None,
    }


def scene_info(_: dict[str, Any]) -> dict[str, Any]:
    objects = [_describe(o) for o in bpy.context.scene.objects]
    bounds = _world_bounds(list(bpy.context.scene.objects))
    return {
        "file": bpy.data.filepath or None,
        "unit_scale": bpy.context.scene.unit_settings.scale_length,
        "objects": objects,
        "total_triangles": sum(o.get("triangles", 0) for o in objects),
        "bounds": {"min": _round(bounds[0]), "max": _round(bounds[1])} if bounds else None,
        "materials": [m.name for m in bpy.data.materials],
        "collections": [c.name for c in bpy.data.collections],
    }


def object_info(params: dict[str, Any]) -> dict[str, Any]:
    obj = _obj(params["name"])
    info = _describe(obj)
    info["custom_properties"] = {k: str(obj[k]) for k in obj.keys() if not k.startswith("_")}
    if obj.type == "MESH":
        info["vertices"] = len(obj.data.vertices)
        info["faces"] = len(obj.data.polygons)
        info["modifiers"] = [
            {"name": m.name, "type": m.type, **{p.identifier: str(getattr(m, p.identifier)) for p in m.bl_rna.properties
                                                if not p.is_readonly and p.identifier not in {"name", "type"}}}
            for m in obj.modifiers
        ]
    return info


_SHAPES = {"cube", "cylinder", "cone", "uv_sphere", "ico_sphere", "plane", "circle", "torus"}


def create_primitive(params: dict[str, Any]) -> dict[str, Any]:
    """Shapes are made with bmesh, so this needs no viewport. Sizes are in metres."""
    shape = params.get("shape", "cube")
    if shape not in _SHAPES:
        raise CommandError("invalid", f"shape must be one of {sorted(_SHAPES)}")
    size = _vec(params.get("size"), (1.0, 1.0, 1.0))
    segments = int(params.get("segments", 16))
    bm = bmesh.new()
    try:
        if shape == "cube":
            bmesh.ops.create_cube(bm, size=1.0)
            bmesh.ops.scale(bm, vec=size, verts=bm.verts)
        elif shape in {"cylinder", "cone"}:
            top = float(params.get("radius_top", 0.0 if shape == "cone" else 0.5))
            bottom = float(params.get("radius_bottom", 0.5))
            bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=bottom, radius2=top, depth=1.0)
            bmesh.ops.scale(bm, vec=Vector((size.x, size.y, size.z)), verts=bm.verts)
        elif shape == "uv_sphere":
            bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=max(segments // 2, 3), radius=0.5)
            bmesh.ops.scale(bm, vec=size, verts=bm.verts)
        elif shape == "ico_sphere":
            bmesh.ops.create_icosphere(bm, subdivisions=int(params.get("subdivisions", 2)), radius=0.5)
            bmesh.ops.scale(bm, vec=size, verts=bm.verts)
        elif shape == "plane":
            bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
            bmesh.ops.scale(bm, vec=Vector((size.x, size.y, 1.0)), verts=bm.verts)
        elif shape == "circle":
            bmesh.ops.create_circle(bm, cap_ends=True, segments=segments, radius=0.5)
            bmesh.ops.scale(bm, vec=Vector((size.x, size.y, 1.0)), verts=bm.verts)
        elif shape == "torus":
            _torus(bm, float(params.get("radius_major", 0.5)), float(params.get("radius_minor", 0.1)),
                   segments, max(segments // 2, 4))
        if params.get("origin") == "bottom" and bm.verts:
            lowest = min(v.co.z for v in bm.verts)
            bmesh.ops.translate(bm, vec=Vector((0, 0, -lowest)), verts=bm.verts)
        name = params.get("name") or shape
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
    finally:
        bm.free()
    if params.get("smooth"):
        mesh.shade_smooth()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = _vec(params.get("location"), (0, 0, 0))
    obj.rotation_euler = _radians(params.get("rotation_deg"))
    obj.scale = _vec(params.get("scale"), (1, 1, 1))
    _link(obj, params.get("collection"))
    if params.get("parent"):
        obj.parent = _obj(params["parent"])
    if params.get("material"):
        _assign(obj, _material(params["material"], params.get("color")))
    return _describe(obj)


def _torus(bm: bmesh.types.BMesh, major: float, minor: float, around: int, through: int) -> None:
    rings = []
    for i in range(around):
        a = 2 * math.pi * i / around
        ring = []
        for j in range(through):
            b = 2 * math.pi * j / through
            r = major + minor * math.cos(b)
            ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), minor * math.sin(b))))
        rings.append(ring)
    for i in range(around):
        for j in range(through):
            bm.faces.new((rings[i][j], rings[(i + 1) % around][j], rings[(i + 1) % around][(j + 1) % through],
                          rings[i][(j + 1) % through]))


def transform(params: dict[str, Any]) -> dict[str, Any]:
    obj = _obj(params["name"])
    if "location" in params:
        obj.location = _vec(params["location"], (0, 0, 0))
    if "rotation_deg" in params:
        obj.rotation_euler = _radians(params["rotation_deg"])
    if "scale" in params:
        obj.scale = _vec(params["scale"], (1, 1, 1))
    if "new_name" in params:
        obj.name = params["new_name"]
    if "parent" in params:
        obj.parent = _obj(params["parent"]) if params["parent"] else None
    return _describe(obj)


def delete(params: dict[str, Any]) -> dict[str, Any]:
    names = params.get("names") or []
    removed = []
    for name in names:
        obj = bpy.data.objects.get(name)
        if obj is not None:
            bpy.data.objects.remove(obj, do_unlink=True)
            removed.append(name)
    return {"removed": removed, "missing": [n for n in names if n not in removed]}


def duplicate(params: dict[str, Any]) -> dict[str, Any]:
    source = _obj(params["name"])
    copy = source.copy()
    if source.data is not None and not params.get("linked", False):
        copy.data = source.data.copy()
    copy.name = params.get("new_name") or f"{source.name}.copy"
    for collection in source.users_collection:
        collection.objects.link(copy)
    if "location" in params:
        copy.location = _vec(params["location"], (0, 0, 0))
    if "rotation_deg" in params:
        copy.rotation_euler = _radians(params["rotation_deg"])
    if "scale" in params:
        copy.scale = _vec(params["scale"], (1, 1, 1))
    return _describe(copy)


def clear_scene(params: dict[str, Any]) -> dict[str, Any]:
    count = len(bpy.data.objects)
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    if params.get("purge", True):
        for collection in list(bpy.data.collections):
            bpy.data.collections.remove(collection)
        bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
    return {"removed_objects": count}


def _material(name: str, color: Any = None, roughness: float | None = None, metallic: float | None = None,
              emission: Any = None, emission_strength: float | None = None) -> bpy.types.Material:
    material = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    material.use_nodes = True
    bsdf = next((n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        bsdf = material.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
    if color is not None:
        rgba = _color(color)
        bsdf.inputs["Base Color"].default_value = rgba
        material.diffuse_color = rgba
    if roughness is not None:
        bsdf.inputs["Roughness"].default_value = roughness
        material.roughness = roughness
    if metallic is not None:
        bsdf.inputs["Metallic"].default_value = metallic
        material.metallic = metallic
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = _color(emission)
        bsdf.inputs["Emission Strength"].default_value = 1.0 if emission_strength is None else emission_strength
    return material


def _color(value: Any) -> tuple[float, float, float, float]:
    """Hex like "7a5735" (the palette in tools/build_models.gd) or 3/4 floats, in sRGB."""
    if isinstance(value, str):
        text = value.lstrip("#")
        if len(text) not in {6, 8}:
            raise CommandError("invalid", f"colour {value!r} is not hex")
        parts = [int(text[i:i + 2], 16) / 255 for i in range(0, len(text), 2)]
    else:
        parts = [float(v) for v in value]
    if len(parts) == 3:
        parts.append(1.0)
    linear = [_to_linear(c) for c in parts[:3]]
    return (linear[0], linear[1], linear[2], parts[3])


def _to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _assign(obj: bpy.types.Object, material: bpy.types.Material, faces: list[int] | None = None) -> None:
    if obj.type != "MESH":
        raise CommandError("invalid", f"{obj.name} is a {obj.type}, not a mesh")
    slots = obj.data.materials
    index = next((i for i, m in enumerate(slots) if m == material), None)
    if index is None:
        if faces is None and len(slots) <= 1:
            slots.clear()
        slots.append(material)
        index = len(slots) - 1
    for poly in obj.data.polygons:
        if faces is None or poly.index in faces:
            poly.material_index = index


def set_material(params: dict[str, Any]) -> dict[str, Any]:
    material = _material(params["material"], params.get("color"), params.get("roughness"), params.get("metallic"),
                         params.get("emission"), params.get("emission_strength"))
    if params.get("team"):
        material["skarnhold_team"] = True
    assigned = []
    for name in params.get("objects") or []:
        _assign(_obj(name), material, params.get("faces"))
        assigned.append(name)
    return {"material": material.name, "assigned_to": assigned}


def add_modifier(params: dict[str, Any]) -> dict[str, Any]:
    obj = _obj(params["name"])
    kind = params["type"].upper()
    modifier = obj.modifiers.new(params.get("modifier_name") or kind.title(), kind)
    for key, value in (params.get("settings") or {}).items():
        if not hasattr(modifier, key):
            raise CommandError("invalid", f"{kind} has no setting {key!r}")
        current = getattr(modifier, key)
        if isinstance(current, bpy.types.Object) or (current is None and key in {"object", "offset_object", "target", "mirror_object"}):
            value = _obj(value) if value else None
        setattr(modifier, key, value)
    return _describe(obj)


def apply_modifiers(params: dict[str, Any]) -> dict[str, Any]:
    """Bakes modifiers into the mesh without operators, so it works headless."""
    done = []
    for name in params.get("names") or [o.name for o in bpy.context.scene.objects if o.type == "MESH" and o.modifiers]:
        obj = _obj(name)
        if obj.type != "MESH" or not obj.modifiers:
            continue
        evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh = bpy.data.meshes.new_from_object(evaluated, preserve_all_data_layers=True)
        old = obj.data
        obj.modifiers.clear()
        obj.data = mesh
        mesh.name = old.name
        if old.users == 0:
            bpy.data.meshes.remove(old)
        done.append(name)
    return {"applied": done}


def join(params: dict[str, Any]) -> dict[str, Any]:
    target = _obj(params["target"])
    others = [_obj(n) for n in params["others"]]
    everyone = [target, *others]
    if any(o.type != "MESH" for o in everyone):
        raise CommandError("invalid", "only meshes can be joined")
    with _override(active_object=target, object=target, selected_objects=everyone, selected_editable_objects=everyone):
        bpy.ops.object.join()
    return _describe(target)


def apply_transforms(params: dict[str, Any]) -> dict[str, Any]:
    """Bakes location/rotation/scale into the mesh data so the object sits at the origin with scale 1."""
    done = []
    for name in params.get("names") or []:
        obj = _obj(name)
        keep_location = params.get("keep_location", True)
        matrix = obj.matrix_basis.copy()
        if keep_location:
            loc, rot, scale = matrix.decompose()
            matrix = rot.to_matrix().to_4x4() @ Matrix.Diagonal((*scale, 1.0))
        if obj.data is not None and hasattr(obj.data, "transform"):
            obj.data.transform(matrix)
        if keep_location:
            obj.rotation_euler = (0, 0, 0)
            obj.scale = (1, 1, 1)
        else:
            obj.matrix_basis = Matrix.Identity(4)
        done.append(name)
    return {"applied": done}


def set_origin(params: dict[str, Any]) -> dict[str, Any]:
    """Moves an object's origin without moving its mesh: to the bottom centre (Skarnhold's convention), the middle, or a point."""
    obj = _obj(params["name"])
    if obj.type != "MESH":
        raise CommandError("invalid", "only meshes")
    where = params.get("where", "bottom")
    points = [v.co for v in obj.data.vertices]
    if not points:
        raise CommandError("invalid", "the mesh is empty")
    low = Vector(map(min, *points)) if len(points) > 1 else points[0].copy()
    high = Vector(map(max, *points)) if len(points) > 1 else points[0].copy()
    if where == "bottom":
        pivot = Vector(((low.x + high.x) / 2, (low.y + high.y) / 2, low.z))
    elif where == "center":
        pivot = (low + high) / 2
    else:
        pivot = obj.matrix_world.inverted() @ _vec(where, (0, 0, 0))
    obj.data.transform(Matrix.Translation(-pivot))
    obj.matrix_world = obj.matrix_world @ Matrix.Translation(pivot)
    if params.get("to_world_origin"):
        obj.location = (0, 0, 0)
    return _describe(obj)


def run_python(params: dict[str, Any]) -> dict[str, Any]:
    """Runs code with bpy, bmesh, math and mathutils at hand. Set `result` to return a value."""
    namespace: dict[str, Any] = {"bpy": bpy, "bmesh": bmesh, "math": math, "Vector": Vector, "Matrix": Matrix,
                                 "Euler": Euler, "C": bpy.context, "D": bpy.data, "result": None}
    output = io.StringIO()
    with contextlib.redirect_stdout(output):
        exec(compile(params["code"], "<mcp>", "exec"), namespace)
    result = namespace.get("result")
    try:
        json.dumps(result)
    except TypeError:
        result = repr(result)
    return {"stdout": output.getvalue()[-20000:], "result": result}


_VIEWS = {
    "front": (0.0, 1.0, 0.18),
    "back": (0.0, -1.0, 0.18),
    "left": (-1.0, 0.0, 0.18),
    "right": (1.0, 0.0, 0.18),
    "top": (0.0, 0.02, 1.0),
    "three_quarter": (0.85, 1.0, 0.6),
    "rts": (0.0, 0.75, 1.0),
}


def render_preview(params: dict[str, Any]) -> dict[str, Any]:
    """Renders with Workbench from a temporary camera that frames the given objects, then puts everything back.

    `front` looks at the model's front, which faces +Y. `rts` is roughly the game's view from above.
    """
    scene = bpy.context.scene
    names = params.get("objects")
    targets = [_obj(n) for n in names] if names else [o for o in scene.objects if o.visible_get()]
    bounds = _world_bounds(targets)
    if bounds is None:
        raise CommandError("invalid", "nothing to look at")
    center = (bounds[0] + bounds[1]) / 2
    radius = max((bounds[1] - bounds[0]).length / 2, 0.05)
    resolution = int(params.get("resolution", 640))
    out_dir = params.get("output_dir") or tempfile.mkdtemp(prefix="skarnhold_preview_")
    os.makedirs(out_dir, exist_ok=True)

    render = scene.render
    saved = {
        "camera": scene.camera, "engine": render.engine, "x": render.resolution_x, "y": render.resolution_y,
        "pct": render.resolution_percentage, "path": render.filepath, "fmt": render.image_settings.file_format,
        "transparent": render.film_transparent, "light": scene.display.shading.light,
        "color_type": scene.display.shading.color_type, "cavity": scene.display.shading.show_cavity,
        "shadows": scene.display.shading.show_shadows,
    }
    camera_data = bpy.data.cameras.new("_mcp_preview")
    camera = bpy.data.objects.new("_mcp_preview", camera_data)
    scene.collection.objects.link(camera)
    hidden = [o for o in scene.objects if o.type == "MESH" and o not in targets and not o.hide_render] if names else []
    paths = []
    try:
        for o in hidden:
            o.hide_render = True
        render.engine = "BLENDER_WORKBENCH"
        render.resolution_x = render.resolution_y = resolution
        render.resolution_percentage = 100
        render.image_settings.file_format = "PNG"
        render.film_transparent = False
        shading = scene.display.shading
        shading.light = "STUDIO"
        shading.color_type = "MATERIAL"
        shading.show_cavity = True
        shading.show_shadows = True
        scene.camera = camera
        camera_data.lens = 50
        distance = radius / math.sin(camera_data.angle / 2) * 1.08
        camera_data.clip_end = distance + radius * 4
        camera_data.clip_start = max(distance - radius * 4, 0.01)
        for view in params.get("views") or ["three_quarter"]:
            if view not in _VIEWS:
                raise CommandError("invalid", f"view must be one of {sorted(_VIEWS)}")
            direction = Vector(_VIEWS[view]).normalized()
            camera.location = center + direction * distance
            camera.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
            path = os.path.join(out_dir, f"{view}.png")
            render.filepath = path
            with _override():
                bpy.ops.render.render(write_still=True)
            paths.append(path)
    finally:
        for o in hidden:
            o.hide_render = False
        bpy.data.objects.remove(camera, do_unlink=True)
        bpy.data.cameras.remove(camera_data)
        scene.camera = saved["camera"]
        render.engine = saved["engine"]
        render.resolution_x, render.resolution_y = saved["x"], saved["y"]
        render.resolution_percentage = saved["pct"]
        render.filepath = saved["path"]
        render.image_settings.file_format = saved["fmt"]
        render.film_transparent = saved["transparent"]
        scene.display.shading.light = saved["light"]
        scene.display.shading.color_type = saved["color_type"]
        scene.display.shading.show_cavity = saved["cavity"]
        scene.display.shading.show_shadows = saved["shadows"]
    return {"images": paths, "bounds": {"min": _round(bounds[0]), "max": _round(bounds[1])}}


def export_gltf(params: dict[str, Any]) -> dict[str, Any]:
    """Writes a .glb for Godot. +Y up in glTF, so a model facing +Y here faces -Z in Godot."""
    path = params["path"]
    if not path.lower().endswith((".glb", ".gltf")):
        raise CommandError("invalid", "path must end in .glb or .gltf")
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    names = params.get("objects")
    view_layer = bpy.context.view_layer
    before = {o.name: o.select_get() for o in view_layer.objects}
    try:
        if names:
            chosen = [_obj(n) for n in names]
            for o in view_layer.objects:
                o.select_set(False)
            for o in chosen:
                o.select_set(True)
                for child in o.children_recursive:
                    child.select_set(True)
        with _override():
            bpy.ops.export_scene.gltf(
                filepath=path,
                export_format="GLB" if path.lower().endswith(".glb") else "GLTF_SEPARATE",
                use_selection=bool(names),
                export_apply=True,
                export_yup=True,
                export_animations=bool(params.get("animations", True)),
                export_skins=True,
                export_extras=True,
            )
    finally:
        for o in view_layer.objects:
            o.select_set(before.get(o.name, False))
    return {"path": path, "bytes": os.path.getsize(path)}


def import_file(params: dict[str, Any]) -> dict[str, Any]:
    path = params["path"]
    if not os.path.exists(path):
        raise CommandError("not_found", f"{path} does not exist")
    before = set(bpy.data.objects)
    ext = os.path.splitext(path)[1].lower()
    with _override():
        if ext in {".glb", ".gltf"}:
            bpy.ops.import_scene.gltf(filepath=path)
        elif ext == ".fbx":
            bpy.ops.import_scene.fbx(filepath=path)
        elif ext == ".obj":
            bpy.ops.wm.obj_import(filepath=path)
        elif ext == ".stl":
            bpy.ops.wm.stl_import(filepath=path)
        else:
            raise CommandError("invalid", f"can't import {ext}")
    added = [o for o in bpy.data.objects if o not in before]
    return {"imported": [_describe(o) for o in added]}


def validate(params: dict[str, Any]) -> dict[str, Any]:
    """Checks what tends to go wrong on the way to Skarnhold: scale, ground, origin, budget, bones."""
    names = params.get("objects")
    targets = [_obj(n) for n in names] if names else [o for o in bpy.context.scene.objects if not o.name.startswith("_mcp")]
    issues: list[str] = []
    warnings: list[str] = []
    meshes = [o for o in targets if o.type == "MESH"]
    triangles = sum(_triangles(o) for o in meshes)
    budget = params.get("max_triangles")
    if budget is not None and triangles > budget:
        issues.append(f"{triangles} triangles is over the budget of {budget}")
    for o in meshes:
        if any(abs(s - 1.0) > 1e-4 for s in o.scale):
            warnings.append(f"{o.name} has scale {_round(o.scale, 3)}: apply it so normals and physics agree")
        if any(s < 0 for s in o.scale):
            issues.append(f"{o.name} has negative scale, which flips its faces")
        if not o.data.polygons:
            issues.append(f"{o.name} has no faces")
        if not o.data.materials:
            warnings.append(f"{o.name} has no material")
    bounds = _world_bounds(targets)
    if bounds:
        low, high = bounds
        if params.get("grounded", True) and abs(low.z) > float(params.get("ground_tolerance", 0.02)):
            issues.append(f"lowest point is at z = {low.z:.3f}, not on the ground (0)")
        center = (low + high) / 2
        if params.get("centered", True) and Vector((center.x, center.y)).length > max((high - low).length * 0.15, 0.05):
            warnings.append(f"the model's middle is at {_round(center.xy, 3)}, off the origin")
        size = high - low
        expected = params.get("expected_size")
        if expected:
            for axis, want in zip("xyz", expected):
                got = size["xyz".index(axis)]
                if want and abs(got - want) > want * 0.1:
                    issues.append(f"{axis} size is {got:.2f} m, expected about {want} m")
    else:
        size = Vector()
        issues.append("no geometry")
    required = params.get("required_bones") or []
    if required:
        bones = {b.name for o in targets if o.type == "ARMATURE" for b in o.data.bones}
        missing = [b for b in required if b not in bones]
        if missing:
            issues.append(f"missing bones: {missing}")
    return {
        "ok": not issues,
        "issues": issues,
        "warnings": warnings,
        "triangles": triangles,
        "size": _round(size, 3),
        "objects": [o.name for o in targets],
    }


def save_blend(params: dict[str, Any]) -> dict[str, Any]:
    path = params.get("path") or bpy.data.filepath
    if not path:
        raise CommandError("invalid", "the scene has no file yet: give a path")
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    with _override():
        bpy.ops.wm.save_as_mainfile(filepath=path, copy=bool(params.get("copy", False)))
    return {"path": path}


def open_blend(params: dict[str, Any]) -> dict[str, Any]:
    path = params["path"]
    if not os.path.exists(path):
        raise CommandError("not_found", f"{path} does not exist")
    with _override():
        bpy.ops.wm.open_mainfile(filepath=path)
    return {"path": path, "objects": [o.name for o in bpy.context.scene.objects]}


COMMANDS: dict[str, Callable[[dict[str, Any]], dict[str, Any]]] = {
    f.__name__: f for f in [
        ping, scene_info, object_info, create_primitive, transform, delete, duplicate, clear_scene, set_material,
        add_modifier, apply_modifiers, join, apply_transforms, set_origin, run_python, render_preview, export_gltf,
        import_file, validate, save_blend, open_blend,
    ]
}


def handle(line: bytes) -> bytes:
    request_id = None
    try:
        request = json.loads(line)
        request_id = request.get("id")
        command = COMMANDS.get(request.get("command", ""))
        if command is None:
            raise CommandError("unknown_command", f"unknown command {request.get('command')!r}")
        reply = {"id": request_id, "ok": True, "result": command(request.get("params") or {})}
    except CommandError as error:
        reply = {"id": request_id, "ok": False, "error": {"type": error.kind, "message": str(error)}}
    except Exception as error:  # noqa: BLE001 - everything goes back to the caller rather than killing Blender
        reply = {"id": request_id, "ok": False,
                 "error": {"type": type(error).__name__, "message": str(error), "trace": traceback.format_exc()[-4000:]}}
    return (json.dumps(reply) + "\n").encode()


# Transport --------------------------------------------------------------------------------------------------


def _lines(conn: socket.socket):
    buffer = b""
    while True:
        chunk = conn.recv(65536)
        if not chunk:
            return
        buffer += chunk
        while b"\n" in buffer:
            line, buffer = buffer.split(b"\n", 1)
            if line.strip():
                yield line


def serve_blocking(port: int) -> None:
    """Headless: the main thread serves one connection at a time until told to quit."""
    server = socket.create_server((HOST, port))
    print(f"SKARNHOLD_BRIDGE_READY {port}", flush=True)
    while True:
        conn, _ = server.accept()
        with conn:
            for line in _lines(conn):
                if json.loads(line).get("command") == "quit":
                    conn.sendall(b'{"ok": true, "result": {"quitting": true}}\n')
                    return
                conn.sendall(handle(line))


class LiveServer:
    """In a window: a thread takes requests, a timer carries them out on the main thread."""

    def __init__(self, port: int) -> None:
        self.port = port
        self.inbox: queue.Queue[tuple[bytes, queue.Queue[bytes]]] = queue.Queue()
        self.running = False
        self._socket: socket.socket | None = None

    def start(self) -> None:
        if self.running:
            return
        self._socket = socket.create_server((HOST, self.port))
        self._socket.settimeout(0.5)
        self.running = True
        threading.Thread(target=self._accept, daemon=True, name="skarnhold-mcp").start()
        bpy.app.timers.register(self._drain, persistent=True)
        print(f"Skarnhold MCP bridge listening on {HOST}:{self.port}")

    def stop(self) -> None:
        self.running = False
        if self._socket:
            self._socket.close()
        if bpy.app.timers.is_registered(self._drain):
            bpy.app.timers.unregister(self._drain)

    def _accept(self) -> None:
        while self.running:
            try:
                conn, _ = self._socket.accept()
            except (socket.timeout, OSError):
                continue
            threading.Thread(target=self._serve, args=(conn,), daemon=True).start()

    def _serve(self, conn: socket.socket) -> None:
        with conn:
            try:
                for line in _lines(conn):
                    answer: queue.Queue[bytes] = queue.Queue(maxsize=1)
                    self.inbox.put((line, answer))
                    conn.sendall(answer.get())
            except OSError:
                pass

    def _drain(self) -> float | None:
        if not self.running:
            return None
        try:
            while True:
                line, answer = self.inbox.get_nowait()
                answer.put(handle(line))
        except queue.Empty:
            pass
        return 0.05


def _port_from_argv(default: int) -> int:
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--port" in args:
        return int(args[args.index("--port") + 1])
    return default


_live: LiveServer | None = None


def start_live(port: int = LIVE_PORT) -> None:
    """Starts the bridge in this window, unless another Blender already listens on the port."""
    global _live
    if _live is not None and _live.running:
        return
    try:
        _live = LiveServer(port)
        _live.start()
    except OSError as error:
        _live = None
        print(f"Skarnhold MCP bridge not started on port {port}: {error}")


def register() -> None:
    """Called when Blender loads this from scripts/startup. Headless runs start their own server instead."""
    if not bpy.app.background and os.environ.get("SKARNHOLD_MCP_DISABLE") != "1":
        bpy.app.timers.register(lambda: start_live(int(os.environ.get("SKARNHOLD_MCP_PORT", LIVE_PORT))) and None,
                                first_interval=0.5)


def unregister() -> None:
    if _live is not None:
        _live.stop()


if __name__ == "__main__":
    if bpy.app.background:
        serve_blocking(_port_from_argv(9877))
    else:
        start_live(_port_from_argv(LIVE_PORT))
