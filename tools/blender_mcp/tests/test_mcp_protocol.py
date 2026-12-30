"""Starts the server as Claude Code would (uv, stdio, from the project root) and calls tools over MCP."""

from __future__ import annotations

import os

import anyio
import pytest
from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client

from skarnhold_blender_mcp.config import get_settings

pytestmark = pytest.mark.blender


async def _session_calls() -> dict[str, object]:
    root = get_settings().project_root
    env = dict(os.environ)
    env["PATH"] = ":".join(p for p in env["PATH"].split(":") if ".local/bin" not in p)  # as a GUI-started client
    params = StdioServerParameters(
        command="uv", args=["run", "--directory", "tools/blender_mcp", "blender-mcp"], env=env, cwd=str(root)
    )
    seen: dict[str, object] = {}
    async with stdio_client(params) as (read, write), ClientSession(read, write) as session:
        await session.initialize()
        seen["tools"] = len((await session.list_tools()).tools)
        await session.call_tool("blender_set_mode", {"mode": "headless"})
        await session.call_tool("create_primitive", {"shape": "cube", "name": "crate", "origin": "bottom"})
        preview = await session.call_tool("render_preview", {"views": ["front", "top"], "resolution": 64})
        seen["preview_error"] = preview.is_error
        seen["preview_types"] = [c.type for c in preview.content]
        missing = await session.call_tool("transform", {"name": "ghost", "location": [0, 0, 0]})
        seen["missing_error"] = missing.is_error
        seen["missing_text"] = missing.content[0].text
    return seen


def test_tools_work_over_stdio() -> None:
    seen = anyio.run(_session_calls)
    assert seen["tools"] == 29
    assert not seen["preview_error"]
    assert seen["preview_types"] == ["image", "image", "text"]
    assert seen["missing_error"] and "no object called 'ghost'" in str(seen["missing_text"])
