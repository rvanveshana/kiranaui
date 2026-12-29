# KiranaUI

> **Reactive, CSS-styled, OS-independent native desktop UI engine** built from scratch in pure Zig — zero Electron, zero WebView, zero Qt/GTK/WinUI widget dependencies.

## Highlights (v0.4.0)

- **True HiDPI Typography & Live Zoom**: Per-Monitor DPI scaling renders logical CSS pixels cleanly at physical monitor resolution (`1.0x`–`2.5x`) with embedded **Noto Sans Regular & Bold** (`stb_truetype`), custom `.ttf`/`.otf` font loading, Unicode fallback chains, bounded 512-glyph cache, and instant `Ctrl +` / `Ctrl -` / `Ctrl 0` zoom.
- **Cross-OS Frameless Browser-Style Chrome (`WindowHeader`)**: Replaces the native OS title bar with a fully customizable CSS-themed header featuring draggable regions, native Aero Snap & 8-way resize, embedded `MenuBar`, zoom/theme controls, and crisp SVG Minimize / Maximize / Close buttons.
- **OOP Parent Class Hierarchy & Lifecycle (`Element` / `OverlayElement`)**: Inherit from `Element` for uniform `on_init()`, `on_mount()`, `on_update()`, and `on_unmount()` hooks plus automatic reactive effect disposal and FFI callback cleanup (zero leaks).
- **Interactive Plotly-Style Charts & Dashboards**: Pure-Zig vector `LineChart`/`AreaChart`, `BarChart`, `DonutChart`, `Sparkline`, and `KpiCard` with continuous hover crosshairs, floating dark tooltips, click selection, Area/Line & Zoom modebar controls, and expanding donut slices.
- **32+ Production Controls & Modular Media**: `MenuBar`, `ContextMenu`, `IconButton`, `Tooltip`, `ColorPicker`, sortable/filterable `DataTable`, `Image` (PNG/JPEG/BMP/GIF via `stb_image`), modular `VideoPlayer` (zero-copy RGBA frame streaming), `Accordion`, `Tabs`, `Modal`, `Toast`, `Input`, `TextArea`, `Select`, `Checkbox`, `Toggle`, `RadioGroup`, `Slider`, `Progress`, `Alert`, `Show`, `For`, and 32 built-in vector SVG icons.
- **Single-Buffer Zero-Copy BGRA & 0.0% Idle CPU**: Event-driven native wait loop (`MsgWaitForMultipleObjects`), ~10–13 MB footprint, and native `.exe` compilation via `kirana build`.
- **Headless Testing & AI-Agent Inspection (`TestDriver`)**: Playwright/Qt-Test style headless runner with semantic JSON scene dumps, `test_id` queries, viewport-clipping assertions, and PNG snapshots.

## Documentation

| Guide | Topics Covered |
|---|---|
| [Architecture](docs/architecture.md) | Layered Zig engine, 450-line modular budget, HiDPI pipeline, zero-copy BGRA, frameless Win32 chrome |
| [Reactivity & Lifecycle](docs/reactivity-and-lifecycle.md) | `signal`, `computed`, `effect`, `batch`, `provide`/`inject`, `Element` & `OverlayElement` OOP lifecycle |
| [Components & Media](docs/components.md) | All 32+ controls, `WindowHeader`, `MenuBar`, `ContextMenu`, `ColorPicker`, `DataTable`, `Image`, `VideoPlayer`, fonts & SVGs |
| [Charts & Dashboards](docs/charts-and-dashboards.md) | Interactive Plotly-style `LineChart`, `BarChart`, `DonutChart`, `Sparkline`, `KpiCard`, hover tooltips & `NODE_CANVAS` |
| [Testing & Building `.exe`](docs/testing-and-building.md) | Headless `TestDriver`, JSON scene inspector, PNG snapshots, `kirana build` standalone `.exe`, Python & WASM |

## Quick Start

```powershell
# 1. Build KiranaUI ReleaseFast shared library & verify Zig engine tests
zig build -Doptimize=ReleaseFast
zig build test --summary all
zig build wasm

# 2. Launch the Frameless Studio Gallery (Dashboard Charts, ColorPicker, Menus, DataTable, VideoPlayer)
$env:KIRANA_STDLIB_DIR = 'D:\PROJECTS\ZIG\ravi\lib'
$env:KIRANA_LIB_DIRS = 'D:\PROJECTS\kiranaLang\kiranaui\bindings\kirana;D:\PROJECTS\kiranaLang\kiranaui\examples'
kirana run examples\widget_gallery.krn

# 3. Compile directly to a standalone native Windows .exe (~1.4 MB)
kirana build examples\widget_gallery.krn -o zig-out\widget_gallery.exe
.\zig-out\widget_gallery.exe zig-out\bin\kiranaui.dll
```
