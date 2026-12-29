"""Low-level ctypes loader for libkiranaui (works on Windows, Linux, and macOS)."""

import ctypes
import os
import sys
from pathlib import Path

CALLBACK_TYPE = ctypes.CFUNCTYPE(None, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64)


def default_library_name() -> str:
    if sys.platform == "win32":
        return "kiranaui.dll"
    if sys.platform == "darwin":
        return "libkiranaui.dylib"
    return "libkiranaui.so"


def resolve_library_path(lib_path: str | None = None) -> str:
    if lib_path:
        return lib_path
    env = os.environ.get("KIRANAUI_LIB")
    if env:
        return env
    name = default_library_name()
    repo_root = Path(__file__).resolve().parents[3]
    for candidate in (
        repo_root / "zig-out" / "bin" / name,
        repo_root / "zig-out" / "lib" / name,
        Path.cwd() / name,
    ):
        if candidate.exists():
            return str(candidate)
    return name


def load_library(lib_path: str | None = None) -> ctypes.CDLL:
    lib = ctypes.CDLL(resolve_library_path(lib_path))

    lib.kui_version.restype = ctypes.c_char_p
    lib.kui_version.argtypes = []

    lib.kui_app_create.restype = ctypes.c_void_p
    lib.kui_app_create.argtypes = [ctypes.c_char_p, ctypes.c_int64, ctypes.c_int64]

    lib.kui_app_destroy.restype = None
    lib.kui_app_destroy.argtypes = [ctypes.c_void_p]

    for fn_name in ("kui_app_load_font", "kui_app_load_font_bold", "kui_app_set_var"):
        fn = getattr(lib, fn_name)
        fn.restype = ctypes.c_int64
        fn.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_char_p]

    for fn_name in ("kui_app_set_title", "kui_app_set_default_font", "kui_app_add_fallback_font",
                    "kui_app_save_png", "kui_app_find_by_test_id"):
        fn = getattr(lib, fn_name)
        fn.restype = ctypes.c_int64
        fn.argtypes = [ctypes.c_void_p, ctypes.c_char_p]

    lib.kui_app_dump_tree_json.restype = ctypes.c_char_p
    lib.kui_app_dump_tree_json.argtypes = [ctypes.c_void_p, ctypes.c_int64]

    lib.kui_app_set_callback.restype = ctypes.c_int64
    lib.kui_app_set_callback.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int64]

    lib.kui_app_mount.restype = ctypes.c_int64
    lib.kui_app_mount.argtypes = [ctypes.c_void_p, ctypes.c_int64]

    lib.kui_app_layout.restype = ctypes.c_int64
    lib.kui_app_layout.argtypes = [ctypes.c_void_p]

    lib.kui_app_render_rgba.restype = ctypes.c_int64
    lib.kui_app_render_rgba.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t]

    lib.kui_node_create.restype = ctypes.c_int64
    lib.kui_node_create.argtypes = [ctypes.c_void_p, ctypes.c_int64]

    for fn_name in ("kui_node_append", "kui_node_remove", "kui_node_set_value", "kui_node_set_scroll"):
        fn = getattr(lib, fn_name)
        fn.restype = ctypes.c_int64
        fn.argtypes = [ctypes.c_void_p, ctypes.c_int64, ctypes.c_int64]

    for fn_name in ("kui_node_clear", "kui_node_destroy", "kui_node_get_value", "kui_node_get_scroll",
                    "kui_node_get_x", "kui_node_get_y", "kui_node_get_w", "kui_node_get_h"):
        fn = getattr(lib, fn_name)
        fn.restype = ctypes.c_int64
        fn.argtypes = [ctypes.c_void_p, ctypes.c_int64]

    for fn_name in ("kui_node_set_range", "kui_node_set_flags", "kui_node_on_event",
                    "kui_app_dispatch_pointer", "kui_app_dispatch_wheel"):
        fn = getattr(lib, fn_name)
        fn.restype = ctypes.c_int64
        fn.argtypes = [ctypes.c_void_p, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]

    for fn_name in ("kui_node_set_text", "kui_node_set_placeholder", "kui_node_set_test_id",
                    "kui_node_set_svg", "kui_node_set_style", "kui_node_set_hover_style",
                    "kui_node_set_active_style", "kui_node_set_focus_style"):
        fn = getattr(lib, fn_name)
        fn.restype = ctypes.c_int64
        fn.argtypes = [ctypes.c_void_p, ctypes.c_int64, ctypes.c_char_p]

    lib.kui_node_get_text.restype = ctypes.c_char_p
    lib.kui_node_get_text.argtypes = [ctypes.c_void_p, ctypes.c_int64]

    for fn_name in ("kui_app_dispatch_key", "kui_app_dispatch_special_key"):
        fn = getattr(lib, fn_name)
        fn.restype = ctypes.c_int64
        fn.argtypes = [ctypes.c_void_p, ctypes.c_int64]

    for fn_name in ("kui_app_open_window", "kui_app_step", "kui_app_run"):
        fn = getattr(lib, fn_name)
        fn.restype = ctypes.c_int64
        fn.argtypes = [ctypes.c_void_p]

    return lib
