"""Official Python binding for KiranaUI — Reactive CSS-styled OS-independent native desktop UI."""

from __future__ import annotations

import ctypes
from typing import Callable

from ._ffi import CALLBACK_TYPE, load_library
from .reactive import Computed, Effect, Signal, batch, computed, effect, signal

NODE_BOX = 0
NODE_TEXT = 1
NODE_BUTTON = 2
NODE_INPUT = 3
NODE_CHECKBOX = 4
NODE_SLIDER = 5
NODE_PROGRESS = 6
NODE_SCROLL = 7
NODE_TOGGLE = 8
NODE_TEXTAREA = 9
NODE_RADIO = 10
NODE_SVG = 11

EVENT_CLICK = 1
EVENT_HOVER = 2
EVENT_CHANGE = 3
EVENT_SUBMIT = 4
EVENT_FOCUS = 5
EVENT_BLUR = 6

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

    def placeholder(self, value: str) -> Node:
        self._app._lib.kui_node_set_placeholder(self._app._handle, self.id, value.encode("utf-8"))
        return self

    def test_id(self, value: str) -> Node:
        self._app._lib.kui_node_set_test_id(self._app._handle, self.id, value.encode("utf-8"))
        return self

    def svg(self, xml: str) -> Node:
        self._app._lib.kui_node_set_svg(self._app._handle, self.id, xml.encode("utf-8"))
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

    def focus_style(self, css: str) -> Node:
        self._app._lib.kui_node_set_focus_style(self._app._handle, self.id, css.encode("utf-8"))
        return self

    def set_value(self, value: int) -> Node:
        self._app._lib.kui_node_set_value(self._app._handle, self.id, int(value))
        return self

    def get_value(self) -> int:
        return int(self._app._lib.kui_node_get_value(self._app._handle, self.id))

    def set_range(self, min_val: int, max_val: int) -> Node:
        self._app._lib.kui_node_set_range(self._app._handle, self.id, int(min_val), int(max_val))
        return self

    def add(self, *children: Node) -> Node:
        for child in children:
            self._app._lib.kui_node_append(self._app._handle, self.id, child.id)
        return self

    def clear(self) -> Node:
        self._app._lib.kui_node_clear(self._app._handle, self.id)
        return self

    def destroy(self) -> None:
        self._app._lib.kui_node_destroy(self._app._handle, self.id)

    def on_click(self, handler: Callable[[int, int], None]) -> Node:
        cid = self._app._register_handler(handler)
        self._app._lib.kui_node_on_event(self._app._handle, self.id, EVENT_CLICK, cid)
        return self

    def on_change(self, handler: Callable[[int, int], None]) -> Node:
        cid = self._app._register_handler(handler)
        self._app._lib.kui_node_on_event(self._app._handle, self.id, EVENT_CHANGE, cid)
        return self

    def on_submit(self, handler: Callable[[int, int], None]) -> Node:
        cid = self._app._register_handler(handler)
        self._app._lib.kui_node_on_event(self._app._handle, self.id, EVENT_SUBMIT, cid)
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

    def _create(self, kind: int, css: str = "") -> Node:
        n = Node(self, int(self._lib.kui_node_create(self._handle, kind)))
        return n.style(css) if css else n

    def box(self, css: str = "") -> Node:
        return self._create(NODE_BOX, css)

    def scroll(self, css: str = "") -> Node:
        return self._create(NODE_SCROLL, css)

    def text(self, content: str, css: str = "") -> Node:
        return self._create(NODE_TEXT, css).text(content)

    def button(self, label: str, css: str = "") -> Node:
        return self._create(NODE_BUTTON, css).text(label)

    def input(self, css: str = "") -> Node:
        return self._create(NODE_INPUT, css)

    def checkbox(self, label: str = "", css: str = "") -> Node:
        n = self._create(NODE_CHECKBOX, css)
        return n.text(label) if label else n

    def toggle(self, label: str = "", css: str = "") -> Node:
        n = self._create(NODE_TOGGLE, css)
        return n.text(label) if label else n

    def slider(self, min_val: int = 0, max_val: int = 100, css: str = "") -> Node:
        return self._create(NODE_SLIDER, css).set_range(min_val, max_val)

    def progress(self, max_val: int = 100, css: str = "") -> Node:
        return self._create(NODE_PROGRESS, css).set_range(0, max_val)

    def textarea(self, css: str = "") -> Node:
        return self._create(NODE_TEXTAREA, css)

    def radio(self, label: str = "", css: str = "") -> Node:
        n = self._create(NODE_RADIO, css)
        return n.text(label) if label else n

    def svg(self, xml: str, css: str = "") -> Node:
        return self._create(NODE_SVG, css).svg(xml)

    def load_font(self, name: str, path: str, bold: bool = False) -> bool:
        fn = self._lib.kui_app_load_font_bold if bold else self._lib.kui_app_load_font
        return int(fn(self._handle, name.encode("utf-8"), path.encode("utf-8"))) == 1

    def set_default_font(self, name: str) -> bool:
        return int(self._lib.kui_app_set_default_font(self._handle, name.encode("utf-8"))) == 1

    def save_png(self, path: str) -> bool:
        return int(self._lib.kui_app_save_png(self._handle, path.encode("utf-8"))) == 1

    def dump_tree_json(self) -> str:
        raw = self._lib.kui_app_dump_tree_json(self._handle, 0)
        return raw.decode("utf-8") if raw else "{}"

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

    def dispatch_wheel(self, x: int, y: int, delta: int) -> App:
        self._lib.kui_app_dispatch_wheel(self._handle, x, y, delta)
        return self

    def dispatch_key(self, codepoint: int) -> App:
        self._lib.kui_app_dispatch_key(self._handle, codepoint)
        return self

    def dispatch_special_key(self, key_code: int) -> App:
        self._lib.kui_app_dispatch_special_key(self._handle, key_code)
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


__all__ = [
    "App", "Node", "Signal", "Computed", "Effect",
    "signal", "computed", "effect", "batch",
    "NODE_BOX", "NODE_TEXT", "NODE_BUTTON", "NODE_INPUT", "NODE_CHECKBOX",
    "NODE_SLIDER", "NODE_PROGRESS", "NODE_SCROLL", "NODE_TOGGLE",
    "EVENT_CLICK", "EVENT_HOVER", "EVENT_CHANGE", "EVENT_SUBMIT", "EVENT_FOCUS", "EVENT_BLUR",
    "POINTER_MOVE", "POINTER_DOWN", "POINTER_UP",
]
