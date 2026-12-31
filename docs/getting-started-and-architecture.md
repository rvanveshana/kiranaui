# Getting Started & Architecture

**KiranaUI** is a zero-WebView, reactive, CSS-styled native desktop UI framework built first and foremost for **KiranaLang**. Powered by a pure-Zig Flexbox/Grid/SDF rendering core, KiranaUI renders crisp, OS-independent desktop applications directly into a native window framebuffer — with **no Electron, no Chromium, no WebView2/WebKit, and no Qt/GTK/WinUI widget dependencies**.

Compiled KiranaLang desktop apps ship as **~2–4 MB standalone native binaries**, idle at **0.0% CPU**, and use **~11–24 MB of RAM** even for multi-page enterprise studios.

---

## Prerequisites & Installation

To build and run KiranaUI desktop apps in **KiranaLang**, you need:

1. **KiranaLang toolchain** (`kirana` CLI for `run`, `test`, and `build` AOT compilation).
2. **Zig** (only required if compiling `kiranaui.dll` / `libkiranaui.so` / `libkiranaui.dylib` from source).

### Build the Native Engine Library

```powershell
# 1. Build the ReleaseFast shared engine library (outputs to zig-out/bin/ or zig-out/lib/)
zig build -Doptimize=ReleaseFast

# 2. Verify the native Zig core test suite (layout, fonts, SVG, PNG, inspector — zero leaks)
zig build test --summary all
```

### Point KiranaLang to the KiranaUI Library

Set `KIRANA_LIB_DIRS` to include KiranaUI's `lib/` directory:

```powershell
# Windows (PowerShell)
$env:KIRANA_LIB_DIRS = "$PWD\lib"

# Linux / macOS (Bash / zsh)
export KIRANA_LIB_DIRS="$PWD/lib"
```

### Automatic Cross-OS Shared Library Discovery

`kiranaui.loader.open_kiranaui_library()` automatically locates the compiled engine (`kiranaui.dll` on Windows, `libkiranaui.so` on Linux, `libkiranaui.dylib` on macOS) without requiring any command-line library path argument. It searches in order:

1. Explicit `lib_path` argument (if passed to `App(...)`).
2. Executable working directory (`kiranaui.dll`, `libkiranaui.so`, `libkiranaui.dylib`).
3. Distribution & dependency folders (`dist/lib/`, `dist/`, `.kirana/deps/`, `bin/`).
4. Zig build output folders (`zig-out/bin/`, `../zig-out/bin/`, `../../zig-out/bin/`, `zig-out/lib/`).

---

## Your First KiranaUI App

Create `main.krn` and run it with `kirana run main.krn`:

```kirana
# kirana: language=en
from kiranaui import App
from kiranaui.components import Column, Row, Card, Heading, Text, Button, Badge

def main():
    with App("Hello KiranaUI", 720, 440, "dark") as app:
        clicks = app.signal(0)
        status = app.computed(lambda: f"Total clicks: {clicks.get()}")

        ui = Column(app, [
            Card(app, [
                Row(app, [
                    Heading(app, "Welcome to KiranaUI", 22, "flex: 1;"),
                    Badge(app, lambda: f"v{app.version()}", "info")
                ], "gap: 10px;"),
                Text(app, status, "font-size: 15px; color: var(--text-muted);"),
                Row(app, [
                    Button(app, "Increment", lambda: clicks.update(lambda n: n + 1), "primary", "", "plus"),
                    Button(app, "Reset", lambda: clicks.set(0), "outline")
                ], "gap: 10px;")
            ], "width: 460px; padding: 24px;")
        ], "width: 100%; height: 100%; justify-content: center; align-items: center; background: var(--bg);")

        app.mount(ui)
        app.run()

main()
```

> **Resource Safety:** Always wrap `App(...)` in a `with` block. When the window exits, `App.__exit__()` calls `app.destroy()`, deterministically disposing the reactive graph, releasing FFI callbacks, destroying the native window handle, and unloading the shared library.

---

## Project Layout & CLI Scaffolder (`kiranaui new` & `generate`)

Inspired by Angular CLI (`ng new` / `ng g`), KiranaUI ships a **100% pure-Kirana, zero-dependency CLI scaffolder** in `cli/main.krn`. It generates clean modular projects and schematics while honoring custom directories defined in `kirana.json`.

### 1. Scaffold a New Project (`new`)

```powershell
# Tier 1: Single-file starter + kirana.json
kirana run cli/main.krn -- new quick_tool --template minimal

# Tier 2 (Default): Modular desktop app (config, models, services, stores, components, views)
kirana run cli/main.krn -- new my_app

# Tier 3: Full frameless Studio shell (Activity Rail, Shortcuts, PageRouter, CommandPalette)
kirana run cli/main.krn -- new photo_desk --template studio --dir ./projects
```

### Standard Modular Project Structure (`--template app` / `studio`)

```text
my_app/
├── kirana.json                  # Entry point, build binary name, paths & schematic directories
├── .gitignore
├── assets/                      # Icons, fonts, images
├── docs/                        # Project documentation
├── tests/                       # Headless TestDriver & unit test suites
└── src/
    ├── main.krn                 # App initialization & mount entry point
    ├── config/
    │   └── settings.krn         # Environment & window configuration
    ├── models/                  # Domain data models
    ├── services/                # Business logic, storage & I/O services
    ├── stores/
    │   └── app_store.krn        # Persistent Signals store (~1 KB)
    ├── components/              # Reusable Element widgets
    └── views/
        ├── shell.krn            # WindowHeader, Sidebar, PageRouter & overlays
        └── home_view.krn        # Routed page views (workspace_view.krn in studio template)
```

### 2. Generate Schematics (`g` / `generate`)

Run inside a project directory (or pass `--dir <project_root>`):

| Command | Short Alias | Generated File(s) |
| :--- | :--- | :--- |
| `generate view settings` | `g v settings` | `src/views/settings_view.krn` |
| `generate component metric_card` | `g c metric_card` | `src/components/metric_card.krn` |
| `generate service export` | `g s export` | `src/services/export_service.krn` + `tests/export_service_test.krn` |
| `generate store filters` | `g st filters` | `src/stores/filters_store.krn` |
| `generate model project` | `g m project` | `src/models/project.krn` |

### 3. Customizing Directory Paths via `kirana.json`

KiranaUI never locks you into rigid folder names. Override `paths` or `schematics` in `kirana.json` and `generate` adapts automatically:

```json
{
  "name": "my_app",
  "version": "0.1.0",
  "entry": "src/main.krn",
  "language": "en",
  "paths": {
    "src": "app",
    "deps": ".kirana/deps",
    "devDeps": ".kirana/dev_deps",
    "tests": "spec",
    "out": "dist"
  },
  "build": {
    "binName": "MyApp"
  },
  "schematics": {
    "views": "app/pages",
    "components": "app/ui",
    "services": "app/services",
    "stores": "app/state",
    "models": "app/models"
  }
}
```

### 4. Compile a Standalone `kiranaui-cli` Binary

```powershell
$env:KIRANA_LIB_DIRS = "cli;cli/commands"
kirana build cli/main.krn -o dist/kiranaui-cli.exe
.\dist\kiranaui-cli.exe new hello_studio --template studio
```

---

## Window Creation, Frameless Chrome, Icons & DPI Scaling

### `App` Constructor & Window Control API

```kirana
App(title_or_lib: str, width = 960, height = 640, theme = "dark", lib_path = "")
```

`App` supports both modern `(title, width, height, theme, lib_path)` and legacy `(lib_path, title, width, height, theme)` signatures (auto-detected when the first argument ends with `.dll`, `.so`, or `.dylib`).

| Method | Signature | Description |
| :--- | :--- | :--- |
| `set_title` | `app.set_title(title: str)` | Updates the native OS window title bar and taskbar caption. |
| `set_icon` | `app.set_icon(path: str) -> bool` | Loads a PNG/ICO/BMP image file as the native OS window & taskbar icon. |
| `set_frameless` | `app.set_frameless(enabled: bool = true)` | Strips default OS window chrome while preserving Aero Snap and 8-way resize. |
| `minimize` | `app.minimize()` | Minimizes the window to the taskbar/dock. |
| `toggle_maximize` | `app.toggle_maximize()` | Toggles between maximized and restored window states. |
| `is_maximized` | `app.is_maximized() -> bool` | Returns `true` if the window is currently maximized. |
| `close_window` | `app.close_window()` | Requests close (triggers `on_close_request` interceptor if registered). |
| `force_close` | `app.force_close()` | Immediately closes the window, bypassing any `on_close_request` guard. |
| `set_ui_scale` | `app.set_ui_scale(percent: int)` | Dynamically scales the entire UI (`100` = 1.0x, `125` = 1.25x, `150` = 1.5x). |
| `get_ui_scale` | `app.get_ui_scale() -> int` | Returns the current UI zoom percentage. |
| `set_theme` | `app.set_theme(mode: str)` | Switches between `"dark"`, `"light"`, `"studio"`, and `"emerald"` palettes. |
| `live_node_count` | `app.live_node_count() -> int` | Returns the live count of allocated native Zig UI nodes. |
| `wakeup` | `app.wakeup()` | Wakes the event loop from 0% idle sleep after background work. |
| `on_tick` | `app.on_tick(handler)` | Registers a callback run on each event-loop iteration after events dispatch. |
| `on_global_key` | `app.on_global_key(handler)` | Registers a window-wide keyboard listener `handler(key_code)`. |
| `pick_file` / `pick_folder` | `app.pick_file(title="Select File") -> str` | Opens native OS file/folder dialogs synchronously (returns `""` on cancel). |

### Cross-OS Frameless `WindowHeader` & `WindowControls`

`WindowHeader` (in `kiranaui.chrome` and re-exported from `kiranaui.components`) automatically calls `app.set_frameless(true)`, configures draggable titlebar regions (`drag_region(true)`), and renders theme-synced minimize/maximize/close SVG controls (`win-btn-min`, `win-btn-max`, `win-btn-close`).

```kirana
WindowHeader(
    app,
    title: str = "",
    left_children = none,
    center_children = none,
    right_children = none,
    height: int = 42,
    show_controls: bool = true
)
```

| Parameter | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `title` | `str` | `""` | Rendered as a 14px `Heading` when `left_children` is `none`. |
| `left_children` | `list` / `none` | `none` | Left draggable slot (app logo, `MenuBar`, workspace switcher). |
| `center_children` | `list` / `none` | `none` | Flexible centered draggable slot (page title, search trigger). |
| `right_children` | `list` / `none` | `none` | Interactive right slot (zoom buttons, theme switcher) placed before caption controls. |
| `height` | `int` | `42` | Titlebar height in logical pixels. |
| `show_controls` | `bool` | `true` | Appends `WindowControls(app)` (`minimize`, `maximize`, `close`) on the far right. |

```kirana
from kiranaui import App
from kiranaui.components import WindowHeader, Column, Row, Icon, Heading, Text, Button

with App("Kirana Studio", 1140, 760, "studio") as app:
    app.set_icon("assets/app_icon.png")
    zoom = app.signal(100)

    def step_zoom(delta: int):
        nz = zoom.get() + delta
        if nz >= 75 and nz <= 200:
            zoom.set(nz)
            app.set_ui_scale(nz)

    brand = Row(app, [
        Icon(app, "zap", 16, "var(--accent)"),
        Heading(app, "Kirana Studio", 13)
    ], "gap: 8px;")

    zoom_bar = Row(app, [
        Button(app, "-", lambda: step_zoom(-15), "ghost", "padding: 3px 8px;"),
        Text(app, lambda: f"{zoom.get()}%", "font-size: 12px; color: var(--text-muted);"),
        Button(app, "+", lambda: step_zoom(15), "ghost", "padding: 3px 8px;")
    ], "gap: 2px;")

    header = WindowHeader(app, "", [brand], [
        Text(app, "Workspace", "font-size: 12px; color: var(--text-muted);")
    ], [zoom_bar], 44, true)

    app.mount(Column(app, [header], "width: 100%; height: 100%; background: var(--bg);"))
    app.run()
```

### True HiDPI Logical vs. Physical Scaling Pipeline

KiranaUI cleanly separates **logical CSS pixels** from **physical display pixels** via `effective_scale = os_dpi_scale * (ui_scale / 100.0)`:

- **Layout & Hit-Testing**: Computed in logical CSS pixels so component sizes stay predictable across 1080p, 1440p, and 4K Retina displays.
- **Rasterization**: Vector SDF primitives, SVG icons, charts, and TrueType/OpenType glyphs rasterize directly at physical pixel resolution (`font_size * surf.scale`).
- **Live User Zoom**: Calling `app.set_ui_scale(percent)` (or pressing `Ctrl++` / `Ctrl+-` / `Ctrl+0`) re-scales the entire interface crisply with zero blurriness.

---

## Layered Engine Architecture

```text
+-------------------------------------------------------------------------+
|  KiranaLang OOP Framework (`lib/kiranaui/`)                             |
|  - Auto cross-OS library loader (`loader.krn`)                          |
|  - Fine-grained reactive graph (`reactive.krn`: Signal/Computed/Effect) |
|  - Element / OverlayElement deterministic lifecycle (`element.krn`)     |
|  - 40+ composable widgets, lazy PageRouter, 9 vector charts, TestDriver |
+-------------------------------------------------------------------------+
|  Flat C99 ABI (`src/c_api.zig`, `src/c_api_media.zig`, `kiranaui.h`)    |
|  - Also consumable from C, Rust, Python ctypes, and WebAssembly         |
+-------------------------------------------------------------------------+
|  99% OS-Independent Pure-Zig Core Engine                                |
|  - `src/core/`     : color, style, css_parser, node, tree, layout,      |
|                      events (text selection, drag, cursors), app        |
|  - `src/graphics/` : surface, font (stb_truetype + Noto Sans), shaper   |
|                      (OpenType Indic/Kannada), svg, canvas, media, png  |
|  - `src/testing/`  : semantic JSON scene inspector & test_id lookup     |
+-------------------------------------------------------------------------+
|  1% OS Blank-Surface Shim (`src/platform/platform.zig`, `win32.zig`)    |
|  - Frameless window, DPI awareness, zero-copy BGRA blit, OS dialogs     |
+-------------------------------------------------------------------------+
```

### Performance & Memory Architecture

- **Single-Buffer Zero-Copy BGRA8 Presentation**: Renders natively in BGRA8 directly into `App.framebuffer` and blits to the OS window without duplicate pixel conversion buffers (~8 MB saved at 1080p).
- **0.0% Idle CPU**: Uses an event-driven native wait loop (`MsgWaitForMultipleObjects` on Windows) so idle apps consume zero CPU wakeups.
- **Zero-Bloat Node Recycling**: Destroying subtrees via `PageRouter`, `Show`, `For`, or `VirtualGrid` recycles native Zig node IDs back into `free_ids` and unregisters every FFI callback handle in `CallbackRegistry`.
- **Bounded Glyph Atlas Cache**: Caps cached rasterized glyphs (512-glyph LRU atlas) to prevent unbounded RAM growth across dynamic zoom levels and multilingual text.

---

## Compiling to a Standalone Native Binary (`kirana build`)

KiranaLang compiles your desktop application ahead-of-time (AOT) into a native executable. Place the binary alongside `kiranaui.dll` (or `libkiranaui.so` / `libkiranaui.dylib`) and launch with **zero arguments**:

```powershell
# 1. Build the ReleaseFast KiranaUI shared engine library
zig build -Doptimize=ReleaseFast

# 2. AOT-compile your KiranaLang desktop app directly beside kiranaui.dll
$env:KIRANA_LIB_DIRS = "$PWD\lib"
kirana build examples/studio_app/main.krn -o zig-out/bin/studio_app.exe

# 3. Launch the standalone native desktop executable (zero CLI arguments!)
.\zig-out\bin\studio_app.exe

# 4. Optional: run headless smoke verification in CI
.\zig-out\bin\studio_app.exe --headless
```

### Packaging for Distribution

To distribute your application to end users, ship a single compact folder containing:

```text
MyApp/
├── MyApp.exe          # AOT-compiled KiranaLang binary (~1.5 MB)
├── kiranaui.dll       # Pure-Zig native UI engine (~1.7 MB)
└── assets/            # Optional custom icons, fonts, or images
```

---

## Next Steps

- **[Reactivity & Component Lifecycle](reactivity-and-lifecycle.md)** — Master `Signal`, `Computed`, `Effect`, `batch()`, `provide()`/`inject()`, `Element`, `Show`, and `For`.
- **[Layout, CSS & Theming](layout-css-and-theming.md)** — Explore Flexbox/Grid layout, pseudo-styles, themes, and custom Indic/Kannada OpenType fonts.
- **[Widget Showcase & Props Reference](widget-showcase-and-props.md)** — Visual gallery and exact API reference for every KiranaUI widget.
