"""Links the bridge into Blender's startup scripts, so every Blender window you open accepts the MCP server.

    uv run blender-mcp-install            # link
    uv run blender-mcp-install --remove   # unlink

A link rather than a copy: changes to blender_side/skarnhold_bridge.py reach Blender on its next start.
Set SKARNHOLD_MCP_DISABLE=1 when starting Blender to leave the bridge off for that session.
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

from .config import BRIDGE_SCRIPT, get_settings

LINK_NAME = "skarnhold_bridge.py"


def startup_dir(blender: Path) -> Path:
    probe = "import bpy; print('STARTUP_DIR', bpy.utils.user_resource('SCRIPTS', path='startup', create=True))"
    done = subprocess.run(
        [str(blender), "-b", "--factory-startup", "--python-expr", probe],
        check=False,
        capture_output=True,
        text=True,
        timeout=120,
    )
    for line in done.stdout.splitlines():
        if line.startswith("STARTUP_DIR "):
            return Path(line.removeprefix("STARTUP_DIR ").strip())
    raise SystemExit(f"could not ask Blender for its startup folder:\n{done.stdout}\n{done.stderr}")


def main() -> None:
    settings = get_settings()
    folder = startup_dir(settings.blender_bin)
    link = folder / LINK_NAME
    if "--remove" in sys.argv:
        if link.is_symlink() or link.exists():
            link.unlink()
            print(f"removed {link}")
        else:
            print(f"nothing at {link}")
        return
    if link.exists() and not link.is_symlink():
        raise SystemExit(f"{link} exists and is not our link; move it away first")
    if link.is_symlink():
        link.unlink()
    link.symlink_to(BRIDGE_SCRIPT)
    print(f"linked {link} -> {BRIDGE_SCRIPT}")
    print(f"Blender windows opened from now on listen on 127.0.0.1:{settings.live_port}")
