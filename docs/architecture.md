# KiranaUI Architecture

KiranaUI is a **reactive, CSS-styled, OS-independent native desktop UI engine** built from scratch in pure Zig. It ships zero Electron, zero WebView, and zero OS widget toolkit dependencies (no WinUI, Qt, GTK, or AppKit controls).

## Layered Engine Design

```text
+-----------------------------------------------------------------------+
|  Language Bindings (KiranaLang OOP Element Framework / Python / C)    |
|  - Automatic cross-OS shared library loader (`kiranaui.loader`)       |
|  - Signals, Computed, Effect, batch, DI Context                       |
|  - Element / OverlayElement lifecycle & 38+ composable controls       |
|  - Zero-bloat lazy PageRouter, 9 Interactive Charts, Submenus, Media  |
+-----------------------------------------------------------------------+
|  Flat C99 ABI (`src/c_api.zig`, `src/c_api_media.zig`, `kiranaui.h`)  |
+-----------------------------------------------------------------------+
|  99% OS-Independent Pure-Zig Core Engine                              |
|  - `src/core/`     : color, style, css_parser, node, tree, layout,    |
|                      events (text selection, drag, cursors), app      |
|  - `src/graphics/` : surface, font (stb_truetype + Noto Sans), svg,   |
|                      canvas, media (stb_image), widgets, renderer,png |
|  - `src/testing/`  : semantic JSON tree inspector & test_id resolver  |
+-----------------------------------------------------------------------+
|  1% OS Blank-Surface Shim (`src/platform/platform.zig`, `win32.zig`)  |
|  - Frameless window, DPI query, zero-copy BGRA blit, input, clipboard |
+-----------------------------------------------------------------------+
```

## Zero-Bloat Architecture for Large Multi-Page Applications

Traditional desktop frameworks often keep every hidden tab/page alive in memory, inflating node trees, layout passes, and RAM usage as an app grows to 20–100+ screens.

KiranaUI separates **long-lived state** from **active UI presentation**:
1. **Persistent Reactive Store (`Signals` ~1 KB)**: Hold form fields, filters, fetched records, and tab selections in a lightweight `Store` class (`app.provide("store", StudioStore(app))`).
2. **Lazy Single-Page Mounting (`PageRouter`)**: `PageRouter(app, route_sig, routes)` mounts **only the single currently visible page**. When `route_sig` changes:
   - `root.clear()` recursively disposes all child `Element` effects and removes all FFI callback IDs from `CallbackRegistry`.
   - `Tree.destroySubtree()` frees hidden Zig nodes and recycles their IDs into `free_ids`.
   - Only the newly active page is constructed and laid out.
3. **Inspectable Node Budget**: Call `app.live_node_count()` at any time (or assert on it in CI tests) to verify constant-memory UI switching with zero leaks.

## Automatic Cross-OS Shared Library Discovery

`kiranaui.loader.open_kiranaui_library()` automatically searches for the native engine next to the executable and in standard build folders (`kiranaui.dll` / `libkiranaui.so` / `libkiranaui.dylib`, `zig-out/bin/`, `../zig-out/bin/`, `../../zig-out/bin/`, `bin/`). Compiled `.exe` applications placed beside `kiranaui.dll` run directly with **zero command-line arguments**.

## Modular File-Size Discipline

Every maintained source file across `src/`, `bindings/`, `tests/`, and `tools/` is strictly enforced under **450 lines** by `tools/check_src_sizes.ps1`.

## True HiDPI Logical vs. Physical Pipeline

KiranaUI cleanly separates **logical CSS pixels** from **physical display pixels** using `effective_scale = dpi_scale * ui_scale`:
- **Layout & Events**: Solved in logical CSS pixels (`width / effective_scale`).
- **Rasterization**: `Surface` and `FontEngine` rasterize directly at physical resolution (`font_size * surf.scale`) using embedded Noto Sans or custom `.ttf`/`.otf` fonts.
- **Live User Zoom**: Instant scaling via `app.set_ui_scale(percent)` or `Ctrl +` / `Ctrl -` / `Ctrl 0`.

## Memory Footprint & 0.0% Idle CPU

- **Single-Buffer Zero-Copy BGRA8 Presentation**: Renders natively in BGRA8 directly into `App.framebuffer` and blits via Win32 `StretchDIBits` without duplicate pixel buffers (~8 MB saved at 1080p).
- **Event-Driven Native Wait Loop**: Sleeps inside `MsgWaitForMultipleObjects` when idle (**0.00% idle CPU**).
- **Bounded 512-Glyph Atlas Cache**: Prevents unbounded memory growth under zoom or multilingual text.
