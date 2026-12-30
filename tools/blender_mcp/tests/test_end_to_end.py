"""Drives a real headless Blender and Godot, as the MCP tools would. Slow: run with `uv run pytest -m blender`."""

from __future__ import annotations

import shutil
from collections.abc import Iterator
from pathlib import Path

import pytest
from mcp.server.mcpserver.exceptions import ToolError

from skarnhold_blender_mcp.backends import BackendSelector, HeadlessBackend, LiveBackend
from skarnhold_blender_mcp.config import get_settings
from skarnhold_blender_mcp.godot import GodotCli
from skarnhold_blender_mcp.server import Tools

pytestmark = pytest.mark.blender
SCRATCH = "tests/_mcp_tmp"


@pytest.fixture(scope="module")
def tools() -> Iterator[Tools]:
    settings = get_settings()
    selector = BackendSelector(LiveBackend(settings), HeadlessBackend(settings), "headless")
    yield Tools(settings, selector, GodotCli(settings.godot_bin, settings.project_root))
    selector.stop_all()
    shutil.rmtree(settings.project_root / SCRATCH, ignore_errors=True)


def test_a_model_reaches_godot_facing_forward(tools: Tools) -> None:
    tools.clear_scene()
    tools.create_primitive("cube", "body", size=[1, 1, 1], origin="bottom", material="wood", color="7a5735")
    # A nose at the front: +Y in Blender has to be -Z, the game's forward, in Godot.
    tools.create_primitive("cube", "nose", size=[0.2, 1, 0.2], location=[0, 1, 0.5], material="iron", color="7d858c")

    checked = tools.validate_model(max_triangles=100, expected_size=[1, 2, 1])
    assert checked["ok"], checked

    result = tools.export_model(f"{SCRATCH}/facing.glb")
    godot = result["godot"]
    assert godot["ok"], godot
    assert godot["triangles"] == 24
    low_z = godot["aabb_position"][2]
    high_z = low_z + godot["aabb_size"][2]
    assert low_z == pytest.approx(-1.5, abs=0.01) and high_z == pytest.approx(0.5, abs=0.01), godot
    assert godot["aabb_position"][1] == pytest.approx(0.0, abs=0.01), "stands on the ground"


def test_previews_are_pictures(tools: Tools) -> None:
    out = tools.render_preview(["front", "rts"], resolution=128)
    pictures = [Path(p.path) for p in out[:-1]]
    assert len(pictures) == 2
    assert all(p.read_bytes()[:4] == b"\x89PNG" for p in pictures)


def test_validation_catches_floating_and_scaled_models(tools: Tools) -> None:
    tools.clear_scene()
    tools.create_primitive("cube", "crate", location=[0, 0, 2])
    tools.transform("crate", scale=[2, 1, 1])
    checked = tools.validate_model()
    assert not checked["ok"]
    assert any("ground" in issue for issue in checked["issues"])
    assert any("scale" in warning for warning in checked["warnings"])


def test_blender_errors_come_back_as_tool_errors(tools: Tools) -> None:
    with pytest.raises(ToolError, match="no object called"):
        tools.transform("nobody", location=[0, 0, 0])
    with pytest.raises(ToolError, match="ZeroDivisionError"):
        tools.run_python("1 / 0")
    assert tools.scene_info()["blender"] == "headless", "Blender survives both"


def test_exports_stay_inside_the_project(tools: Tools) -> None:
    with pytest.raises(ToolError, match="outside the project"):
        tools.export_model("../../elsewhere.glb")


def test_a_model_is_baked_for_the_game_shader(tools: Tools) -> None:
    tools.clear_scene()
    tools.create_primitive("cube", "cart", size=[1, 2, 0.5], origin="bottom", material="wood", color="7a5735")
    tools.create_primitive("cube", "cover", size=[1, 2, 0.1], location=[0, 0, 0.6], material="hide", color="bfbfbf")
    tools.set_material("hide", ["cover"], team=True)
    tools.create_primitive("cylinder", "arm", size=[0.2, 0.2, 1.5], location=[0, 0, 0.8], material="wood")
    tools.run_python(
        "o = D.objects['arm']; o['skarnhold_part'] = 'ARM'; o['skarnhold_pivot_y'] = 1.2; o['skarnhold_swing'] = 0.3"
    )
    tools.export_model(f"{SCRATCH}/cart.glb", inspect=False)
    baked = tools.bake_model(f"{SCRATCH}/cart.glb")
    assert baked["res"] == f"res://{SCRATCH}/cart.res"
    seen = tools.godot_inspect_model(baked["res"])
    assert seen["ok"] and seen["triangles"] == 12 + 12 + 60, seen
