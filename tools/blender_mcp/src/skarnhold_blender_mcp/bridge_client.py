"""Talks to skarnhold_bridge.py inside Blender: one JSON line out, one back."""

from __future__ import annotations

import itertools
import json
import socket
import threading
from typing import Any


class BridgeError(Exception):
    """Blender refused or failed a command. `kind` is the bridge's error type."""

    def __init__(self, kind: str, message: str, trace: str | None = None) -> None:
        super().__init__(f"{kind}: {message}")
        self.kind = kind
        self.message = message
        self.trace = trace


class BridgeUnavailable(Exception):
    """Nothing answers on the port."""


class BridgeClient:
    def __init__(self, port: int, timeout_s: float, host: str = "127.0.0.1") -> None:
        self.host = host
        self.port = port
        self.timeout_s = timeout_s
        self._socket: socket.socket | None = None
        self._buffer = b""
        self._ids = itertools.count(1)
        self._lock = threading.Lock()

    def is_reachable(self, timeout_s: float = 0.5) -> bool:
        try:
            self.call("ping", timeout_s=timeout_s)
            return True
        except (BridgeUnavailable, BridgeError):
            return False

    def call(self, command: str, params: dict[str, Any] | None = None, timeout_s: float | None = None) -> Any:
        with self._lock:
            for attempt in range(2):
                try:
                    return self._exchange(command, params or {}, timeout_s or self.timeout_s)
                except (ConnectionError, BrokenPipeError, OSError) as error:
                    self.close()
                    if isinstance(error, TimeoutError) or attempt == 1:
                        raise BridgeUnavailable(f"Blender on port {self.port}: {error}") from error
        raise AssertionError("unreachable")

    def close(self) -> None:
        if self._socket is not None:
            try:
                self._socket.close()
            finally:
                self._socket = None
                self._buffer = b""

    def _exchange(self, command: str, params: dict[str, Any], timeout_s: float) -> Any:
        if self._socket is None:
            self._socket = socket.create_connection((self.host, self.port), timeout=min(timeout_s, 5.0))
        self._socket.settimeout(timeout_s)
        request_id = next(self._ids)
        self._socket.sendall((json.dumps({"id": request_id, "command": command, "params": params}) + "\n").encode())
        while b"\n" not in self._buffer:
            chunk = self._socket.recv(1 << 20)
            if not chunk:
                raise ConnectionError("Blender closed the connection")
            self._buffer += chunk
        line, self._buffer = self._buffer.split(b"\n", 1)
        reply = json.loads(line)
        if not reply.get("ok"):
            error = reply.get("error") or {}
            raise BridgeError(error.get("type", "error"), error.get("message", "unknown"), error.get("trace"))
        return reply.get("result")
