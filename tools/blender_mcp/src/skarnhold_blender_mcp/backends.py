"""Where Blender runs. Each backend hands out a BridgeClient; `BackendSelector` picks one per call.

* `LiveBackend`: a Blender window with the bridge started (startup script, or `open_window`).
* `HeadlessBackend`: a Blender without a window that this server starts and owns.

They are separate Blenders with separate scenes. To move work between them, save a .blend in one and open
it in the other.
"""

from __future__ import annotations

import collections
import contextlib
import socket
import subprocess
import threading
import time
from pathlib import Path
from typing import Protocol

from .bridge_client import BridgeClient, BridgeUnavailable
from .config import BRIDGE_SCRIPT, Mode, Settings


class Backend(Protocol):
    name: str

    def client(self) -> BridgeClient: ...

    def is_running(self) -> bool: ...

    def stop(self) -> None: ...


class LiveBackend:
    name = "live"

    def __init__(self, settings: Settings) -> None:
        self._settings = settings
        self._client = BridgeClient(settings.live_port, settings.request_timeout_s)
        self._window: subprocess.Popen[bytes] | None = None

    def is_running(self) -> bool:
        """Whether a window listens. The bridge accepts on its own thread, so this holds even while Blender is busy
        drawing or rendering, and auto mode doesn't slip over to headless for a moment."""
        try:
            with socket.create_connection(("127.0.0.1", self._settings.live_port), timeout=0.5):
                return True
        except OSError:
            return False

    def client(self) -> BridgeClient:
        if not self.is_running():
            raise BridgeUnavailable(
                f"no Blender window answers on port {self._settings.live_port}. Open Blender (with the startup "
                "script installed) or call blender_open_window."
            )
        return self._client

    def open_window(self, blend_file: Path | None = None) -> str:
        """Starts a Blender window with the bridge, unless one already answers."""
        if self.is_running():
            return "a Blender window is already connected"
        command = [str(self._settings.blender_bin)]
        if blend_file is not None:
            command.append(str(blend_file))
        command += ["--python", str(BRIDGE_SCRIPT), "--", "--port", str(self._settings.live_port)]
        self._window = subprocess.Popen(
            command, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True
        )
        deadline = time.monotonic() + self._settings.startup_timeout_s
        while time.monotonic() < deadline:
            if self._window.poll() is not None:
                raise BridgeUnavailable(f"Blender exited at once (code {self._window.returncode})")
            if self._client.is_reachable(timeout_s=10):
                return "opened a Blender window"
            time.sleep(0.5)
        raise BridgeUnavailable("the Blender window did not start the bridge in time")

    def stop(self) -> None:
        """Leaves a window the user opened alone; only lets go of the connection."""
        self._client.close()


class HeadlessBackend:
    name = "headless"

    def __init__(self, settings: Settings) -> None:
        self._settings = settings
        self._process: subprocess.Popen[str] | None = None
        self._client: BridgeClient | None = None
        self._log: collections.deque[str] = collections.deque(maxlen=200)
        self._lock = threading.Lock()

    def is_running(self) -> bool:
        return self._process is not None and self._process.poll() is None

    def client(self) -> BridgeClient:
        with self._lock:
            if not self.is_running() or self._client is None:
                self._start()
            assert self._client is not None
            return self._client

    def recent_log(self) -> str:
        return "\n".join(self._log)

    def stop(self) -> None:
        with self._lock:
            if self._client is not None:
                with contextlib.suppress(Exception):  # it is going away either way
                    self._client.call("quit", timeout_s=5)
                self._client.close()
                self._client = None
            if self._process is not None:
                try:
                    self._process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    self._process.kill()
                self._process = None

    def _start(self) -> None:
        port = _free_port(self._settings.headless_port)
        command = [
            str(self._settings.blender_bin),
            "-b",
            "--factory-startup",
            "--python",
            str(BRIDGE_SCRIPT),
            "--",
            "--port",
            str(port),
        ]
        self._log.clear()
        self._process = subprocess.Popen(
            command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1, start_new_session=True
        )
        ready = threading.Event()
        threading.Thread(target=self._drain, args=(self._process, ready), daemon=True).start()
        if not ready.wait(self._settings.startup_timeout_s):
            self._process.kill()
            raise BridgeUnavailable(f"headless Blender did not start:\n{self.recent_log()}")
        if self._process.poll() is not None:
            raise BridgeUnavailable(f"headless Blender exited:\n{self.recent_log()}")
        self._client = BridgeClient(port, self._settings.request_timeout_s)

    def _drain(self, process: subprocess.Popen[str], ready: threading.Event) -> None:
        """Reads Blender's output for ever, so its pipe never fills and blocks it."""
        assert process.stdout is not None
        for line in process.stdout:
            self._log.append(line.rstrip())
            if line.startswith("SKARNHOLD_BRIDGE_READY"):
                ready.set()
        ready.set()


def _free_port(preferred: int) -> int:
    for port in (preferred, 0):
        with socket.socket() as probe:
            try:
                probe.bind(("127.0.0.1", port))
                return probe.getsockname()[1]
            except OSError:
                continue
    raise BridgeUnavailable("no free port for headless Blender")


class BackendSelector:
    """Strategy: `auto` uses a live window when one answers, and headless Blender otherwise."""

    def __init__(self, live: LiveBackend, headless: HeadlessBackend, mode: Mode) -> None:
        self.live = live
        self.headless = headless
        self.mode: Mode = mode

    def current(self) -> Backend:
        if self.mode == "live":
            return self.live
        if self.mode == "headless":
            return self.headless
        return self.live if self.live.is_running() else self.headless

    def client(self) -> tuple[str, BridgeClient]:
        backend = self.current()
        return backend.name, backend.client()

    def stop_all(self) -> None:
        self.live.stop()
        self.headless.stop()
