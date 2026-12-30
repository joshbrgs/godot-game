"""Facade over the Godot command line: import assets, look at a model as Godot sees it, run tests."""

from __future__ import annotations

import json
import os
import re
import subprocess
from dataclasses import dataclass
from pathlib import Path
from typing import Any

ANSI = re.compile(r"\x1b\[[0-9;]*m")


@dataclass(frozen=True)
class GodotRun:
    code: int
    output: str

    @property
    def ok(self) -> bool:
        return self.code == 0


class GodotError(Exception):
    pass


class GodotCli:
    def __init__(self, binary: Path, project_root: Path) -> None:
        self._binary = binary
        self._root = project_root

    def version(self) -> str:
        return self._run(["--version"], timeout_s=30).output.strip().splitlines()[-1]

    def import_assets(self, timeout_s: float = 600) -> GodotRun:
        return self._run(["--headless", "--path", str(self._root), "--import"], timeout_s)

    def inspect_model(self, res_path: str, timeout_s: float = 300) -> dict[str, Any]:
        """Imports first, so a file just exported from Blender is seen."""
        imported = self.import_assets(timeout_s)
        if not imported.ok:
            raise GodotError(f"import failed:\n{_tail(imported.output)}")
        run = self._run(
            ["--headless", "--path", str(self._root), "-s", "res://tools/inspect_model.gd", "--", res_path], timeout_s
        )
        for line in run.output.splitlines():
            if line.startswith("INSPECT:"):
                result: dict[str, Any] = json.loads(line.removeprefix("INSPECT:"))
                errors = [l for l in run.output.splitlines() if "ERROR" in l or "SCRIPT ERROR" in l]
                if errors:
                    result["godot_errors"] = errors[:20]
                return result
        raise GodotError(f"the inspector printed nothing:\n{_tail(run.output)}")

    def run_tests(self, names: list[str], timeout_s: float = 1800) -> GodotRun:
        args = ["--headless", "--fixed-fps", "30", "--path", str(self._root), "res://tests/test_runner.tscn"]
        if names:
            args += ["--", *names]
        return self._run(args, timeout_s)

    def run_script(self, res_path: str, timeout_s: float = 900, args: list[str] | None = None) -> GodotRun:
        """Runs a SceneTree tool such as res://tools/build_models.gd, with arguments after --."""
        extra = ["--", *args] if args else []
        return self._run(["--headless", "--path", str(self._root), "-s", res_path, *extra], timeout_s)

    def res_path(self, path: Path) -> str:
        relative = path.resolve().relative_to(self._root.resolve())
        return "res://" + relative.as_posix()

    def _run(self, args: list[str], timeout_s: float) -> GodotRun:
        if not self._binary.exists():
            raise GodotError(f"Godot not found at {self._binary}; set SKARNHOLD_MCP_GODOT_BIN")
        try:
            done = subprocess.run(
                [str(self._binary), *args],
                check=False,
                capture_output=True,
                text=True,
                timeout=timeout_s,
                cwd=self._root,
                env={**os.environ, "_ZO_DOCTOR": "0"},
            )
        except subprocess.TimeoutExpired as error:
            out = (error.stdout or b"").decode() if isinstance(error.stdout, bytes) else (error.stdout or "")
            raise GodotError(f"Godot took longer than {timeout_s:.0f}s:\n{_tail(out)}") from error
        return GodotRun(done.returncode, ANSI.sub("", done.stdout + done.stderr))


def _tail(text: str, lines: int = 60) -> str:
    return "\n".join(text.splitlines()[-lines:])
