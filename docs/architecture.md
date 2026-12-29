# KiranaUI Architecture

KiranaUI is a **reactive, CSS-styled, OS-independent native desktop UI engine** built from scratch in pure Zig. It ships zero Electron, zero WebView, and zero OS widget toolkit dependencies (no WinUI, Qt, GTK, or AppKit controls).

## Layered Engine Design

```text
+-----------------------------------------------------------------------+
|  Language Bindings (KiranaLang OOP Element Framework / Python / C)    |
|  - Signals, Computed, Effect, batch, DI Context                       |
|  - Element / OverlayElement lifecycle & 32+ composable controls       |
|  - Interactive Charts, Frameless Chrome, Menus, ColorPicker, Media    |
+-----------------------------------------------------------------------+
|  Flat C99 ABI (`src/c_api.zig`, `src/c_api_media.zig`, `kiranaui.h`)  |
+-----------------------------------------------------------------------+
|  99% OS-Independent Pure-Zig Core Engine                              |
|  - `src/core/`     : color, style, css_parser, node, tree, layout,    |
|                      events, app                                      |
|  - `src/graphics/` : surface, font (stb_truetype + Noto Sans), svg,   |
|                      canvas, media (stb_image), widgets, renderer,png |
|  - `src/testing/`  : semantic JSON tree inspector & test_id resolver  |
+-----------------------------------------------------------------------+
|  1% OS Blank-Surface Shim (`src/platform/platform.zig`, `win32.zig`)  |
|  - Frameless window, DPI query, zero-copy BGRA blit, input, clipboard |
+-----------------------------------------------------------------------+
```

## Modular File-Size Discipline

Every maintained source file across `src/`, `bindings/`, `tests/`, and `tools/` is strictly enforced under **450 lines** by `tools/check_src_sizes.ps1`. This prevents monolithic files, encourages clear single-responsibility modules, and keeps both Zig and KiranaLang codebases easy to audit and extend.

## True HiDPI Logical vs. Physical Pipeline

KiranaUI cleanly separates **logical CSS pixels** from **physical display pixels** using `effective_scale = dpi_scale * ui_scale`:

1. **Layout & Events (Logical Coordinates)**: `layout.zig` solves Flexbox, Grid, ScrollView, and `position: absolute` overlays in logical CSS pixels (`width / effective_scale`). Incoming OS pointer/wheel events are divided by `effective_scale` before hit-testing.
2. **Rasterization (Physical Coordinates)**: `Surface` scales rects, radii, borders, shadows, lines, circles, arcs, and gradients by `surf.scale`. `FontEngine` rasterizes TrueType outlines at `font_size * surf.scale` directly from embedded Noto Sans or custom `.ttf`/`.otf` fonts so typography remains razor-sharp at 100%, 125%, 150%, and 200% (4K/Retina).
3. **Live User Zoom**: Apps can scale dynamically at any time via `app.set_ui_scale(percent)` or keyboard shortcuts `Ctrl +`, `Ctrl -`, and `Ctrl 0`.

## Memory Footprint & 0.0% Idle CPU

- **Single-Buffer Zero-Copy BGRA8 Presentation**: On desktop windows, `Surface` renders natively in BGRA8 directly into `App.framebuffer` and presents via Win32 `StretchDIBits` without allocating a duplicate pixel buffer (~8 MB saved at 1080p, ~32 MB at 4K).
- **Event-Driven Native Wait Loop**: When no tree mutation or input event is pending (`!tree.dirty and !needs_present`), the platform shim sleeps inside `MsgWaitForMultipleObjects`, consuming **0.00% idle CPU**.
- **Bounded Glyph Atlas Cache**: `FontEngine` caps cached glyph bitmaps at 512 entries so continuous zoom changes or multi-script rendering never grow memory unboundedly.
- **Deterministic Node Slot Recycling & Cleanup**: `Tree.destroySubtree()` recycles node IDs into `free_ids`, while `Node.destroy()` recursively unregisters FFI callback IDs and disposes scoped reactive effects.

## Cross-OS Frameless Window Chrome

When `app.set_frameless(true)` is enabled (used automatically by `WindowHeader`):
- On Win32, `WM_NCCALCSIZE` removes the native OS title bar while retaining native Aero Snap, `Win+Arrow` tiling, smooth 8-direction border resizing (`WM_NCHITTEST`), and DWM drop shadow (`DwmExtendFrameIntoClientArea`).
- Any UI node tagged with `.drag_region(true)` reports `HTCAPTION` on empty space while interactive child controls (buttons, menus, inputs, tabs) automatically remain clickable (`HTCLIENT`).
