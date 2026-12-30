"""The MCP tools. `main()` is the composition root: settings, backends, Godot, then the server."""

from __future__ import annotations

import time
from pathlib import Path
from typing import Annotated, Any, Literal

from mcp.server.mcpserver import Image, MCPServer
from mcp.server.mcpserver.exceptions import ToolError
from pydantic import Field

from .backends import BackendSelector, HeadlessBackend, LiveBackend
from .bridge_client import BridgeError, BridgeUnavailable
from .config import Mode, Settings, get_settings
from .godot import GodotCli, GodotError, _tail

Vec3 = Annotated[list[float], Field(min_length=3, max_length=3)]
View = Literal["front", "back", "left", "right", "top", "three_quarter", "rts"]

INSTRUCTIONS = """\
Makes models for Skarnhold (a Godot 4.8 RTS/FPS) in Blender and checks them in Godot.

Conventions: metres; models stand on z = 0 with their origin at the bottom centre; they face +Y in Blender
(that becomes -Z, the game's forward, after export). Colours are hex like the palette in
tools/build_models.gd (WOOD 7a5735, IRON 7d858c, STONE 85878a, ...). Mark a material team=True where the
owner's colour should show.

Blender runs either as a window the user watches (live) or in the background (headless). In auto mode the
window is used when one is connected. They have separate scenes: save_blend in one, open_blend in the other.

Work in small steps and look often with render_preview. Finish with validate_model, then export_model, which
writes a .glb under art/models/ and reports what Godot sees. Keep .blend sources under art/blender/.
"""


def _params(scope: dict[str, Any]) -> dict[str, Any]:
    """A tool's own arguments, to pass on to the bridge."""
    return {k: v for k, v in scope.items() if k != "self"}


class Tools:
    """Holds the dependencies; each method is one MCP tool."""

    def __init__(self, settings: Settings, selector: BackendSelector, godot: GodotCli) -> None:
        self._settings = settings
        self._selector = selector
        self._godot = godot

    # Plumbing ---------------------------------------------------------------------------------------------

    def _call(self, command: str, params: dict[str, Any] | None = None) -> dict[str, Any]:
        try:
            backend, client = self._selector.client()
            result = client.call(command, {k: v for k, v in (params or {}).items() if v is not None})
        except BridgeError as error:
            detail = f"\n{error.trace}" if error.trace and error.kind not in {"invalid", "not_found"} else ""
            raise ToolError(f"Blender: {error}{detail}") from error
        except BridgeUnavailable as error:
            raise ToolError(str(error)) from error
        if isinstance(result, dict):
            result["blender"] = backend
        return result

    def _inside_project(self, path: Path) -> Path:
        resolved = (path if path.is_absolute() else self._settings.project_root / path).resolve()
        if not resolved.is_relative_to(self._settings.project_root.resolve()):
            raise ToolError(f"{path} is outside the project")
        return resolved

    # Blender: which one ----------------------------------------------------------------------------------

    def blender_status(self) -> dict[str, Any]:
        """Which Blender is in use (live window or headless), whether each runs, and the Godot version."""
        status: dict[str, Any] = {
            "mode": self._selector.mode,
            "using": self._selector.current().name,
            "live_window_connected": self._selector.live.is_running(),
            "headless_running": self._selector.headless.is_running(),
        }
        try:
            status["godot"] = self._godot.version()
        except GodotError as error:
            status["godot"] = str(error)
        return status

    def blender_set_mode(self, mode: Mode) -> dict[str, Any]:
        """auto: the window if one is connected, else headless. live: only the window. headless: only background."""
        self._selector.mode = mode
        return self.blender_status()

    def blender_open_window(self, blend_file: str | None = None) -> str:
        """Opens a Blender window with the bridge, optionally with a .blend (e.g. one saved from headless)."""
        path = self._inside_project(Path(blend_file)) if blend_file else None
        try:
            return self._selector.live.open_window(path)
        except BridgeUnavailable as error:
            raise ToolError(str(error)) from error

    def blender_stop_headless(self) -> str:
        """Quits the background Blender. Unsaved work in it is lost."""
        self._selector.headless.stop()
        return "headless Blender stopped"

    # Blender: the scene ----------------------------------------------------------------------------------

    def scene_info(self) -> dict[str, Any]:
        """Every object with its place, size, triangles and materials, plus the scene's bounds."""
        return self._call("scene_info")

    def object_info(self, name: str) -> dict[str, Any]:
        """One object in detail, with every modifier setting."""
        return self._call("object_info", {"name": name})

    def create_primitive(
        self,
        shape: Literal["cube", "cylinder", "cone", "uv_sphere", "ico_sphere", "plane", "circle", "torus"],
        name: str,
        size: Vec3 | None = None,
        location: Vec3 | None = None,
        rotation_deg: Vec3 | None = None,
        origin: Literal["center", "bottom"] = "center",
        segments: int = 16,
        radius_top: float | None = None,
        radius_bottom: float | None = None,
        material: str | None = None,
        color: str | None = None,
        parent: str | None = None,
        collection: str | None = None,
        smooth: bool = False,
    ) -> dict[str, Any]:
        """Adds a shape. size is its full extent in metres along x, y, z (default 1 m). Cylinders and cones use
        radius_top/radius_bottom in units of size (0.5 = full width). origin=bottom puts the origin at its base."""
        return self._call("create_primitive", _params(locals()))

    def transform(
        self,
        name: str,
        location: Vec3 | None = None,
        rotation_deg: Vec3 | None = None,
        scale: Vec3 | None = None,
        new_name: str | None = None,
        parent: str | None = None,
    ) -> dict[str, Any]:
        """Moves, turns, scales, renames or reparents an object (parent="" clears it)."""
        return self._call("transform", _params(locals()))

    def duplicate(
        self,
        name: str,
        new_name: str,
        location: Vec3 | None = None,
        rotation_deg: Vec3 | None = None,
        scale: Vec3 | None = None,
        linked: bool = False,
    ) -> dict[str, Any]:
        """Copies an object; linked=True shares its mesh."""
        return self._call("duplicate", _params(locals()))

    def delete_objects(self, names: list[str]) -> dict[str, Any]:
        """Removes objects by name."""
        return self._call("delete", {"names": names})

    def clear_scene(self) -> dict[str, Any]:
        """Removes every object, collection and unused data. Start of a new model."""
        return self._call("clear_scene", {"purge": True})

    def set_material(
        self,
        material: str,
        objects: list[str],
        color: str | None = None,
        roughness: float | None = None,
        metallic: float | None = None,
        emission: str | None = None,
        emission_strength: float | None = None,
        team: bool = False,
        faces: list[int] | None = None,
    ) -> dict[str, Any]:
        """Creates or updates a material (hex colour) and puts it on the objects, or on some faces only.
        team=True marks it as the owner's colour."""
        return self._call("set_material", _params(locals()))

    def add_modifier(
        self, name: str, type: str, settings: dict[str, Any] | None = None, modifier_name: str | None = None
    ) -> dict[str, Any]:
        """Adds a modifier by Blender type (BEVEL, MIRROR, ARRAY, SOLIDIFY, BOOLEAN, SUBSURF, DECIMATE,
        WEIGHTED_NORMAL...). settings are its properties, e.g. {"width": 0.02, "segments": 2}; object references
        take object names."""
        return self._call("add_modifier", _params(locals()))

    def apply_modifiers(self, names: list[str] | None = None) -> dict[str, Any]:
        """Bakes modifiers into the meshes (all objects if none named)."""
        return self._call("apply_modifiers", {"names": names})

    def join_objects(self, target: str, others: list[str]) -> dict[str, Any]:
        """Merges meshes into target, keeping their materials."""
        return self._call("join", {"target": target, "others": others})

    def apply_transforms(self, names: list[str], keep_location: bool = True) -> dict[str, Any]:
        """Bakes rotation and scale into the mesh so scale reads 1 (and location too unless keep_location)."""
        return self._call("apply_transforms", {"names": names, "keep_location": keep_location})

    def set_origin(
        self, name: str, where: Literal["bottom", "center"] = "bottom", to_world_origin: bool = True
    ) -> dict[str, Any]:
        """Puts an object's origin at the bottom centre of its mesh (the game's convention), and by default moves
        it to the world origin."""
        return self._call("set_origin", _params(locals()))

    def run_python(self, code: str) -> dict[str, Any]:
        """Runs Python inside Blender with bpy, bmesh, math, Vector, Matrix, Euler, C (context) and D (data).
        Assign `result` to return a value; print() output comes back too. For anything the other tools lack."""
        return self._call("run_python", {"code": code})

    def render_preview(
        self, views: list[View] | None = None, objects: list[str] | None = None, resolution: int = 512
    ) -> list[Any]:
        """Renders the model (or some objects) from framed viewpoints and returns the pictures. front looks at the
        model's front (+Y); rts is roughly the game's camera. Default: three_quarter."""
        out = self._settings.preview_dir / time.strftime("%Y%m%d-%H%M%S")
        result = self._call(
            "render_preview",
            {"views": views or ["three_quarter"], "objects": objects, "resolution": resolution, "output_dir": str(out)},
        )
        images: list[Any] = [Image(path=p) for p in result["images"]]
        return [*images, {"bounds": result["bounds"], "blender": result["blender"]}]

    def validate_model(
        self,
        objects: list[str] | None = None,
        max_triangles: int | None = None,
        expected_size: Vec3 | None = None,
        grounded: bool = True,
        required_bones: list[str] | None = None,
    ) -> dict[str, Any]:
        """Checks for Skarnhold: standing on z = 0, centred, scale applied, materials, triangle budget, size in metres
        (a 0 in expected_size skips that axis), bones."""
        return self._call("validate", _params(locals()))

    def export_model(
        self, path: str, objects: list[str] | None = None, animations: bool = True, inspect: bool = True
    ) -> dict[str, Any]:
        """Writes a .glb into the project, e.g. art/models/siege/ram.glb, then (inspect=True) has Godot import it
        and report triangles, size, bones and animations as the game sees them."""
        target = self._inside_project(Path(path))
        if target.suffix.lower() != ".glb":
            raise ToolError("export to a .glb")
        result = self._call("export_gltf", {"path": str(target), "objects": objects, "animations": animations})
        if inspect:
            try:
                result["godot"] = self._godot.inspect_model(self._godot.res_path(target))
            except GodotError as error:
                result["godot"] = {"ok": False, "error": str(error)}
        return result

    def import_file(self, path: str) -> dict[str, Any]:
        """Brings a .glb, .gltf, .fbx, .obj or .stl into the scene, e.g. a CC0 base character."""
        return self._call("import_file", {"path": str(Path(path).expanduser().resolve())})

    def save_blend(self, path: str | None = None) -> dict[str, Any]:
        """Saves the scene, e.g. art/blender/ram.blend (that folder is hidden from Godot). No path: save in place."""
        return self._call("save_blend", {"path": str(self._inside_project(Path(path))) if path else None})

    def open_blend(self, path: str) -> dict[str, Any]:
        """Opens a .blend in the Blender in use, replacing its scene."""
        return self._call("open_blend", {"path": str(self._inside_project(Path(path)))})

    # Godot --------------------------------------------------------------------------------------------------

    def godot_import(self) -> dict[str, Any]:
        """Imports new and changed assets, as opening the editor would."""
        run = self._godot_run(lambda: self._godot.import_assets())
        return {"ok": run.ok, "output": _tail(run.output, 30)}

    def godot_inspect_model(self, path: str) -> dict[str, Any]:
        """What Godot sees in a model file (res:// or project-relative path)."""
        res = path if path.startswith("res://") else self._godot.res_path(self._inside_project(Path(path)))
        try:
            return self._godot.inspect_model(res)
        except GodotError as error:
            raise ToolError(str(error)) from error

    def godot_run_tests(self, names: list[str] | None = None, timeout_s: int = 1800) -> dict[str, Any]:
        """Runs the game's tests (tests/test_runner.tscn), all or by name. The whole suite takes a while."""
        run = self._godot_run(lambda: self._godot.run_tests(names or [], timeout_s))
        return {"ok": run.ok, "exit_code": run.code, "output": _tail(run.output, 120)}

    def godot_run_script(self, path: str, timeout_s: int = 900) -> dict[str, Any]:
        """Runs a SceneTree tool script headless, e.g. res://tools/build_models.gd."""
        run = self._godot_run(lambda: self._godot.run_script(path, timeout_s))
        return {"ok": run.ok, "exit_code": run.code, "output": _tail(run.output, 80)}

    def bake_model(self, glb_path: str, res_path: str | None = None) -> dict[str, Any]:
        """Turns an exported .glb into a mesh for shaders/model.gdshader (tools/bake_blender_model.gd), which is what
        unit and building data point at (body_mesh). Material colours become vertex colours, team=True materials the
        owner's colour, and objects with the custom properties skarnhold_part (LEG_A, LEG_B, ARM), skarnhold_pivot_y,
        skarnhold_pivot_z and skarnhold_swing move like ModelKit parts. Default output: the same path as .res."""
        glb = self._inside_project(Path(glb_path))
        res = self._inside_project(Path(res_path)) if res_path else glb.with_suffix(".res")
        imported = self._godot_run(lambda: self._godot.import_assets())
        if not imported.ok:
            raise ToolError(f"import failed:\n{_tail(imported.output)}")
        run = self._godot_run(
            lambda: self._godot.run_script(
                "res://tools/bake_blender_model.gd", 300, [self._godot.res_path(glb), self._godot.res_path(res)]
            )
        )
        lines = [line for line in run.output.splitlines() if "triangles" in line or "ERROR" in line]
        if not run.ok:
            raise ToolError(f"baking failed:\n{_tail(run.output)}")
        return {"ok": True, "res": self._godot.res_path(res), "report": lines}

    def _godot_run(self, action: Any) -> Any:
        try:
            return action()
        except GodotError as error:
            raise ToolError(str(error)) from error


RETURNS_IMAGES = {"render_preview"}


def build_server(tools: Tools) -> MCPServer:
    server = MCPServer("skarnhold-blender", instructions=INSTRUCTIONS)
    for name in [n for n in dir(Tools) if not n.startswith("_")]:
        # Pictures can't go in structured output; they go back as image content.
        server.tool(name=name, structured_output=False if name in RETURNS_IMAGES else None)(getattr(tools, name))
    return server


def main() -> None:
    settings = get_settings()
    selector = BackendSelector(LiveBackend(settings), HeadlessBackend(settings), settings.mode)
    godot = GodotCli(settings.godot_bin, settings.project_root)
    server = build_server(Tools(settings, selector, godot))
    try:
        server.run()
    finally:
        selector.stop_all()
