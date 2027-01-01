# Getting Started & Architecture

**KiranaUI** is a zero-WebView, reactive, CSS-styled native desktop UI framework built for **KiranaLang**. Rather than wrapping Chromium or binding OS-specific widget toolkits (WinUI, GTK, AppKit, Qt), KiranaUI computes Flexbox and CSS Grid layouts in a pure-Zig core and rasterizes anti-aliased SDF geometry, SVG icons, vector charts, and TrueType/OpenType text directly onto a native window surface.

Compiled KiranaLang desktop apps ship as **~2–4 MB standalone native binaries**, sleep at **0.0% idle CPU**, and stay around **~11–24 MB of RAM** even for multi-page studio applications.

---

## Prerequisites & Installation

1. **KiranaLang toolchain** (`kirana` CLI for `run`, `test`, `check`, and `build` AOT compilation).
2. **Zig 0.17+** (only required when compiling `kiranaui.dll` / `libkiranaui.so` / `libkiranaui.dylib` from source).

### Build & Verify the Native Engine

```powershell
# 1. Build the ReleaseSafe shared + static engine library (outputs to zig-out/bin/ or zig-out/lib/)
zig build -Doptimize=ReleaseSafe

# 2. Run the native Zig engine unit tests (layout, CSS, UTF-8 editing, fonts, SVG, PNG, inspector)
zig build test --summary all

# 3. Run all 8 KiranaLang UI, reactive, chart, media, lifecycle, and scaffolder test suites
kirana test
```

### Zero-Config Cross-OS Shared Library Discovery

`kiranaui.loader.open_kiranaui_library()` resolves the native shared library (`kiranaui.dll` on Windows, `libkiranaui.so` on Linux, `libkiranaui.dylib` on macOS) automatically without requiring command-line DLL arguments:

1. **Explicit path** passed to `App(..., lib_path="/path/to/lib")`.
2. **`KIRANAUI_LIB` environment variable** (if set).
3. **Built-in `kirana.ffi.open("kiranaui")` auto-discovery**, which checks next to the executable, `zig-out/bin/`, `zig-out/lib/`, `dist/`, `.kirana/deps/`, and system library paths.

> **Platform Support Notes:** The rendering engine, layout solver, CSS parser, SVG rasterizer, charts, media blitter, and headless `TestDriver` are 100% OS-independent and run on Windows, Linux, macOS, and WebAssembly (`zig build wasm`). Interactive desktop window presentation uses the native Win32 surface shim on Windows (with Per-Monitor DPI Awareness v2 and Uniscribe OpenType shaping); on Linux and macOS, the built-in headless surface runs offscreen tests/snapshots cleanly and exits `app.run()` immediately rather than spinning.

---

## Your First KiranaUI App

Save this as `main.krn` and run `kirana run main.krn`:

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

> **Resource Safety:** Always open `App(...)` with a `with` block. When the window closes, `App.__exit__()` calls `app.destroy()` to dispose the reactive root, unregister FFI callbacks, destroy the native window, and close the shared library handle.

---

## Project Layout & CLI Scaffolder (`new` & `generate`)

KiranaUI ships a pure-Kirana scaffolder package in `lib/kiranaui/scaffolder/` exposed through the thin CLI entrypoint `cli/main.krn`. It generates starter apps and schematics while honoring custom directory paths configured in `kirana.json`.

### 1. Scaffold a New Project (`new`)

```powershell
# Tier 1: Single-file starter + kirana.json
kirana run cli/main.krn -- new quick_tool --template minimal

# Tier 2 (Default): Modular desktop app (config, models, services, stores, components, views)
kirana run cli/main.krn -- new my_app

# Tier 3: Frameless Studio shell (Activity Rail, Shortcuts, PageRouter, CommandPalette)
kirana run cli/main.krn -- new photo_desk --template studio --dir ./projects
```

### Standard Modular Project Structure (`--template app` / `studio`)

```text
my_app/
├── kirana.json                  # Entry point, binary name, paths & schematic overrides
├── .gitignore
├── assets/                      # Icons, fonts, images
├── docs/                        # Project documentation
├── tests/                       # Headless TestDriver & unit test suites
└── src/
    ├── main.krn                 # App initialization & mount entry point
    ├── config/
    │   └── settings.krn         # Window size, title & default theme
    ├── models/                  # Domain data models
    ├── services/                # Business logic, storage & I/O services
    ├── stores/
    │   └── app_store.krn        # Persistent Signals store (`route`, `palette_open` in studio)
    ├── components/              # Reusable Element widgets
    └── views/
        ├── shell.krn            # WindowHeader, navigation, PageRouter & overlays
        └── home_view.krn        # Initial route view (`workspace_view.krn` in studio)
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

Override `paths` or `schematics` in `kirana.json` and the generator resolves them dynamically:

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
kirana build cli/main.krn -o dist/kiranaui-cli.exe
./dist/kiranaui-cli.exe new hello_studio --template studio
```

---

## Window Control, Frameless Chrome, Icons & HiDPI Scaling

### `App` Constructor & Core Methods

```kirana
App(title_or_lib: str, width = 960, height = 640, theme = "dark", lib_path = "")
```

| Method | Signature | Description |
| :--- | :--- | :--- |
| `set_title` | `app.set_title(title: str)` | Updates the native window title bar and taskbar caption. |
| `set_icon` | `app.set_icon(path: str) -> bool` | Loads a PNG/JPEG/BMP image file as the window & taskbar icon (supports UTF-8 / Unicode paths). |
| `set_frameless` | `app.set_frameless(enabled: bool = true)` | Removes OS titlebar chrome while preserving Aero Snap and 8-way edge resizing. |
| `minimize` / `toggle_maximize` | `app.minimize()` / `app.toggle_maximize()` | Minimizes or toggles maximized window state. |
| `is_maximized` | `app.is_maximized() -> bool` | Returns `true` when the window is maximized. |
| `close_window` / `force_close` | `app.close_window()` / `app.force_close()` | Requests close (honoring `on_close_request`) or closes immediately. |
| `set_ui_scale` / `get_ui_scale` | `app.set_ui_scale(percent: int)` | Scales the entire UI crisply (`100` = 1.0x, `125` = 1.25x, `150` = 1.5x). |
| `set_theme` / `customize_theme` | `app.set_theme(mode: str)` | Switches between `"dark"`, `"light"`, `"studio"`, and `"emerald"` or applies custom CSS variables. |
| `live_node_count` | `app.live_node_count() -> int` | Returns the number of currently allocated native UI nodes. |
| `wakeup` | `app.wakeup()` | Wakes the event loop immediately from `INFINITE` 0% idle sleep after background work. |
| `on_tick` / `off_tick` | `app.on_tick(handler)` / `app.off_tick(handler)` | Registers or removes per-frame tick hooks; idle wait automatically returns to `INFINITE` when no hooks remain. |
| `on_global_key` | `app.on_global_key(handler)` | Registers a window-wide key listener `handler(key_code)` (including `Ctrl+A..Z`). |
| `pick_file` / `pick_folder` | `app.pick_file(title="Select File") -> str` | Opens native OS file/folder dialogs synchronously (returns `""` on cancel). |

### Frameless `WindowHeader` & `WindowControls`

`WindowHeader` (`kiranaui.chrome`, re-exported from `kiranaui.components`) enables frameless mode automatically, marks empty header areas as native drag regions (`drag_region(true)`), and renders theme-synced minimize/maximize/close SVG controls (`win-btn-min`, `win-btn-max`, `win-btn-close`).

```kirana
from kiranaui import App
from kiranaui.components import WindowHeader, Column, Row, Icon, Heading, Text, Button

with App("Kirana Studio", 1140, 760, "studio") as app:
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

KiranaUI computes `effective_scale = os_dpi_scale * (ui_scale / 100.0)` using **Per-Monitor DPI Awareness v2** on Windows:

- **Layout & Hit-Testing**: Run in logical CSS pixels so layouts stay consistent across 1080p, 1440p, and 4K displays.
- **Rasterization**: Rounded SDF shapes, filled SVG polygons, vector charts, and TrueType/OpenType glyphs rasterize directly at physical pixel coordinates (`surf.scale`).
- **Live User Zoom**: Press `Ctrl++` / `Ctrl+-` / `Ctrl+0` or call `app.set_ui_scale(percent)` for crisp, blur-free scaling at any time.

---

## Layered Engine Architecture

```text
+-------------------------------------------------------------------------+
|  KiranaLang Framework (`lib/kiranaui.krn`, `lib/kiranaui/*`)            |
|  - Auto cross-OS FFI loader (`loader.krn`)                              |
|  - Fine-grained reactive graph (`reactive.krn`: Signal/Computed/Effect) |
|  - Element / OverlayElement deterministic lifecycle (`element.krn`)     |
|  - 40+ composable widgets, lazy PageRouter, 9 vector charts, TestDriver |
|  - Pure-Kirana CLI scaffolder (`lib/kiranaui/scaffolder/`)              |
+-------------------------------------------------------------------------+
|  Flat C99 ABI (`src/c_api.zig`, `c_api_media.zig`, `c_api_studio.zig`)  |
|  - Bounds-checked C header (`include/kiranaui.h`) for C/Rust/Python/WASM|
+-------------------------------------------------------------------------+
|  OS-Independent Pure-Zig Core Engine                                    |
|  - `src/core/`     : color, style, css_parser, node, tree, layout,      |
|                      events (UTF-8 editing, selection, cursors), app    |
|  - `src/graphics/` : surface, font (stb_truetype + Noto Sans), shaper   |
|                      (OpenType Indic/Kannada), svg, canvas, media, png  |
|  - `src/testing/`  : semantic JSON scene inspector & test_id lookup     |
+-------------------------------------------------------------------------+
|  Minimal OS Blank-Surface Shim (`src/platform/platform.zig`, `win32.zig`)|
|  - Per-Monitor DPI v2, zero-copy BGRA blit, mouse capture, OS dialogs   |
+-------------------------------------------------------------------------+
```

### Key Runtime Guarantees

- **Single-Buffer Zero-Copy BGRA8 Presentation**: Renders natively in BGRA8 directly into `App.framebuffer` and presents without duplicate color-conversion buffers.
- **0.0% Idle CPU**: Sleeps with `INFINITE` wait (`0xFFFFFFFF`) when no tick handlers are registered, waking instantaneously on OS input or `app.wakeup()`.
- **Deterministic Memory Recycling**: `PageRouter`, `Show`, `For`, and `VirtualGrid` destroy unmounted subtrees (`destroySubtree`), freeing `media_rgba` pixel buffers immediately, recycling Zig `NodeId` slots, disposing tracked reactive `Effect`s, and unregistering FFI callbacks.
- **Bounded Glyph Atlas Cache**: Caps cached rasterized glyph bitmaps at 1,024 entries to keep memory bounded across dynamic zoom levels and multilingual scripts.

---

## Compiling to a Standalone Native Binary (`kirana build`)

```powershell
# 1. Build the ReleaseSafe KiranaUI shared engine library
zig build -Doptimize=ReleaseSafe

# 2. AOT-compile your KiranaLang desktop app directly beside kiranaui.dll
kirana build examples/studio_app/main.krn -o zig-out/bin/studio_app.exe

# 3. Launch the standalone native desktop executable (zero CLI arguments!)
./zig-out/bin/studio_app.exe

# 4. Run headless smoke verification in CI
./zig-out/bin/studio_app.exe --headless
```

### Distribution Layout

```text
MyApp/
├── MyApp.exe          # AOT-compiled KiranaLang binary (~1.5 MB)
├── kiranaui.dll       # Pure-Zig native UI engine (~1.7 MB; .so / .dylib on Linux/macOS)
└── assets/            # Optional custom icons, fonts, or images
```

---

## Next Steps

- **[Reactivity & Component Lifecycle](reactivity-and-lifecycle.md)** — Master `Signal`, `Computed`, `Effect`, `batch()`, `provide()`/`inject()`, `Element`, `Show`, and `For`.
- **[Layout, CSS & Theming](layout-css-and-theming.md)** — Explore Flexbox/Grid layout, `rgba()` shadows/gradients, pseudo-styles, themes, and Kannada/Indic OpenType fonts.
- **[Widget Showcase & Props Reference](widget-showcase-and-props.md)** — Visual gallery and prop reference for every KiranaUI widget.
