# KiranaUI

> **Reactive, CSS-styled, OS-independent native desktop UI engine** built from scratch in pure Zig — zero Electron, zero WebView, zero Qt/GTK/WinUI widget dependencies.

## Key Capabilities (v0.4.0)

- **True HiDPI Typography (`Noto Sans` Embedded + Custom Fonts + Live Zoom)**: Per-Monitor DPI scaling renders logical CSS pixels cleanly at physical monitor resolution (`1.0x`–`2.5x`) with embedded **Noto Sans Regular & Bold**, user-loadable `.ttf`/`.otf` fonts, fallback chains, bounded 512-glyph cache, and instant `Ctrl +` / `Ctrl -` / `Ctrl 0` zoom.
- **Cross-OS Frameless Browser-Style Chrome (`WindowHeader`)**: Replaces the native OS title bar with a fully customizable CSS-themed header supporting draggable regions, native Aero Snap & 8-way resize, embedded `MenuBar`, browser tabs, zoom/theme controls, and crisp SVG Minimize / Maximize / Close buttons.
- **OOP Parent Class Hierarchy & Deterministic Lifecycle (`Element` / `OverlayElement`)**: Inherit from `Element` for uniform `on_init()`, `on_mount()`, `on_update()`, and `on_unmount()` hooks plus automatic reactive effect disposal and FFI callback unregistration on unmount (zero leaks over long sessions).
- **Low-Memory Zero-Copy Native Architecture**: Single-buffer BGRA8 presentation (eliminating duplicate full-screen copies), event-driven `MsgWaitForMultipleObjects` loop (`0.0%` idle CPU), and tiny ~10–13 MB desktop footprint.
- **32+ Production Controls, Vector Charts & Media**:
  - **Chrome & Menus**: `WindowHeader`, `MenuBar`, `ContextMenu`, `IconButton`, `Tooltip`
  - **Charts & Dashboards (Pure-Zig Vector Canvas)**: `LineChart` / `AreaChart`, `BarChart`, `DonutChart`, `Sparkline`, `KpiCard`
  - **Media**: `Image` (PNG/JPEG/BMP/GIF via `stb_image`), modular `VideoPlayer` (zero-copy RGBA frame streaming + Play/Pause, Seek, Volume, Speed controls)
  - **Data & Pickers**: Sortable/Filterable `DataTable`, interactive `ColorPicker` (RGB sliders, Hex sync, swatch palette), `Accordion`, `Tabs`, `Table`
  - **Layout & Inputs**: `Column`, `Row`, `Grid`, `Card`, `ScrollView`, `Sidebar`, `Divider`, `Spacer`, `Button`, `Input`, `TextArea`, `NumberInput`, `Select`, `Checkbox`, `Toggle`, `RadioGroup`, `Slider`, `Progress`, `Alert`, `Modal`, `Toast`, `Show`, `For`
  - **Vector Icons**: Pure-Zig SVG rasterizer + 32 built-in Lucide-style icons (`kiranaui.icons`).
- **Headless Testing & AI-Agent Inspection (`TestDriver`)**: Playwright / Qt-Test style headless runner with semantic JSON scene-tree dumps, `test_id` lookup, pointer/keyboard/context-menu simulation, scroll-aware viewport-clipping assertions, and built-in PNG screenshot export.

## Build & Test

```bash
# Build ReleaseFast shared & static libraries
zig build -Doptimize=ReleaseFast

# Run Zig core engine unit tests (0 leaks)
zig build test --summary all

# Build WebAssembly module
zig build wasm

# Enforce <= 450 lines/file modular architecture budget
powershell -NoProfile -File tools/check_src_sizes.ps1
```

## Launch Desktop Showcase Apps

```bash
# Full Frameless Studio Gallery (Dashboard Charts, ColorPicker, Menus, DataTable, VideoPlayer, All Controls)
kirana run examples/widget_gallery.krn

# Reactive Task Studio App
kirana run examples/task_studio.krn

# Minimal Reactive Counter (KiranaLang & Python)
kirana run examples/counter.krn
python examples/counter.py
```

## Run Full Automated Headless Test Suites

```bash
kirana test tests/reactive_test.krn
kirana test tests/lifecycle_test.krn
kirana test tests/controls_test.krn
kirana test tests/charts_test.krn
kirana test tests/media_test.krn
kirana test tests/gallery_headless_test.krn
```
