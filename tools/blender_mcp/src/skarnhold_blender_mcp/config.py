"""Settings, from SKARNHOLD_MCP_* environment variables. Loaded and checked once at startup."""

from __future__ import annotations

import shutil
from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import Field, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

PACKAGE_ROOT = Path(__file__).resolve().parents[2]
BRIDGE_SCRIPT = PACKAGE_ROOT / "blender_side" / "skarnhold_bridge.py"

Mode = Literal["auto", "live", "headless"]


def _find(command: str, fallback: str) -> str:
    """On PATH, else ~/.local/bin (MCP clients often start servers without the user's PATH), else the usual app."""
    local = Path.home() / ".local" / "bin" / command
    return shutil.which(command) or (str(local) if local.exists() else fallback)


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="SKARNHOLD_MCP_")

    blender_bin: Path = Field(
        default_factory=lambda: Path(_find("blender", "/Applications/Blender.app/Contents/MacOS/Blender"))
    )
    godot_bin: Path = Field(
        default_factory=lambda: Path(_find("godot", "/Applications/Godot.app/Contents/MacOS/Godot"))
    )
    project_root: Path = PACKAGE_ROOT.parents[1]
    mode: Mode = "auto"
    live_port: int = 9876
    headless_port: int = 9877
    request_timeout_s: float = 300.0
    startup_timeout_s: float = 90.0

    @model_validator(mode="after")
    def _check(self) -> Settings:
        if not self.blender_bin.exists():
            raise ValueError(f"Blender not found at {self.blender_bin}; set SKARNHOLD_MCP_BLENDER_BIN")
        if not (self.project_root / "project.godot").exists():
            raise ValueError(f"no project.godot in {self.project_root}; set SKARNHOLD_MCP_PROJECT_ROOT")
        return self

    @property
    def preview_dir(self) -> Path:
        return self.project_root / ".godot" / "mcp_previews"


@lru_cache
def get_settings() -> Settings:
    return Settings()
