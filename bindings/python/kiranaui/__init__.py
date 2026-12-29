"""Official Python binding for KiranaUI — CSS-styled OS-independent native desktop UI."""

from __future__ import annotations

import ctypes
from typing import Callable

from ._ffi import CALLBACK_TYPE, load_library

NODE_BOX = 0
NODE_TEXT = 1
NODE_BUTTON = 2
NODE_INPUT = 3

EVENT_CLICK = 1
EVENT_HOVER = 2
EVENT_CHANGE = 3

POINTER_MOVE = 0
POINTER_DOWN = 1
POINTER_UP = 2


class Node:
    def __init__(self, app: App, node_id: int) -> None:
        self._app = app
        self.id = node_id

    def text(self, value: str) -> Node:
        self._app._lib.kui_node_set_text(self._app._handle, self.id, value.encode("utf-8"))
        return self

    def get_text(self) -> str:
        raw = self._app._lib.kui_node_get_text(self._app._handle, self.id)
        return raw.decode("utf-8") if raw else ""

    def style(self, css: str) -> Node:
        self._app._lib.kui_node_set_style(self._app._handle, self.id, css.encode("utf-8"))
        return self

    def hover_style(self, css: str) -> Node:
        self._app._lib.kui_node_set_hover_style(self._app._handle, self.id, css.encode("utf-8"))
        return self

    def active_style(self, css: str) -> Node:
        self._app._lib.kui_node_set_active_style(self._app._handle, self.id, css.encode("utf-8"))
        return self

    def add(self, *children: Node) -> Node:
        for child in children:
            self._app._lib.kui_node_append(self._app._handle, self.id, child.id)
        return self

    def on_click(self, handler: Callable[[int, int], None]) -> Node:
        cid = self._app._register_handler(handler)
        self._app._lib.kui_node_on_event(self._app._handle, self.id, EVENT_CLICK, cid)
        return self

    def on_change(self, handler: Callable[[int, int], None]) -> Node:
        cid = self._app._register_handler(handler)
        self._app._lib.kui_node_on_event(self._app._handle, self.id, EVENT_CHANGE, cid)
        return self

    @property
    def rect(self) -> tuple[int, int, int, int]:
        lib, h = self._app._lib, self._app._handle
        return (
            int(lib.kui_node_get_x(h, self.id)),
            int(lib.kui_node_get_y(h, self.id)),
            int(lib.kui_node_get_w(h, self.id)),
            int(lib.kui_node_get_h(h, self.id)),
        )


class App:
    def __init__(self, title: str, width: int = 800, height: int = 600, lib_path: str | None = None) -> None:
        self._lib = load_library(lib_path)
        self.width = width
        self.height = height
        self._handle = self._lib.kui_app_create(title.encode("utf-8"), width, height)
        if not self._handle:
            raise RuntimeError("Failed to create KiranaUI app")
        self._handlers: dict[int, Callable[[int, int], None]] = {}
        self._next_cb = 1
        self._c_cb = CALLBACK_TYPE(self._dispatch_callback)
        self._lib.kui_app_set_callback(self._handle, ctypes.cast(self._c_cb, ctypes.c_void_p), 0)

    def _register_handler(self, fn: Callable[[int, int], None]) -> int:
        cid = self._next_cb
        self._next_cb += 1
        self._handlers[cid] = fn
        return cid

    def _dispatch_callback(self, cb_id: int, event_kind: int, node_id: int) -> None:
        handler = self._handlers.get(cb_id)
        if handler is not None:
            handler(event_kind, node_id)

    @property
    def version(self) -> str:
        return self._lib.kui_version().decode("utf-8")

    def set_var(self, name: str, value: str) -> App:
        self._lib.kui_app_set_var(self._handle, name.encode("utf-8"), value.encode("utf-8"))
        return self

    def box(self, css: str = "") -> Node:
        n = Node(self, int(self._lib.kui_node_create(self._handle, NODE_BOX)))
        return n.style(css) if css else n

    def text(self, content: str, css: str = "") -> Node:
        n = Node(self, int(self._lib.kui_node_create(self._handle, NODE_TEXT))).text(content)
        return n.style(css) if css else n

    def button(self, label: str, css: str = "") -> Node:
        n = Node(self, int(self._lib.kui_node_create(self._handle, NODE_BUTTON))).text(label)
        return n.style(css) if css else n

    def input(self, css: str = "") -> Node:
        n = Node(self, int(self._lib.kui_node_create(self._handle, NODE_INPUT)))
        return n.style(css) if css else n

    def mount(self, root: Node) -> App:
        self._lib.kui_app_mount(self._handle, root.id)
        return self

    def layout(self) -> App:
        self._lib.kui_app_layout(self._handle)
        return self

    def render_rgba(self) -> bytes:
        size = self.width * self.height * 4
        buf = (ctypes.c_uint8 * size)()
        written = self._lib.kui_app_render_rgba(self._handle, buf, size)
        return bytes(buf[:written])

    def dispatch_pointer(self, x: int, y: int, action: int) -> int:
        return int(self._lib.kui_app_dispatch_pointer(self._handle, x, y, action))

    def dispatch_key(self, codepoint: int) -> App:
        self._lib.kui_app_dispatch_key(self._handle, codepoint)
        return self

    def run(self) -> None:
        self._lib.kui_app_run(self._handle)

    def close(self) -> None:
        if self._handle:
            self._lib.kui_app_destroy(self._handle)
            self._handle = None

    def __enter__(self) -> App:
        return self

    def __exit__(self, *_: object) -> None:
        self.close()
