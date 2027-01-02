# Architecture and Rendering Pipeline

Understand KiranaUI's zero-WebView pure-Zig SDF software compositor, flat C99 ABI bridge, Flexbox/Grid layout pass, two-pass z-index renderer, and 0.0% idle CPU design.

Rather than embedding Chromium (Electron), delegating to inconsistent OS webviews (Tauri), or wrapping platform widget toolkits (Qt, GTK, WinUI), KiranaUI computes CSS layouts and rasterizes every primitive directly onto a single RGBA/BGRA surface in pure Zig.

## Layered System Architecture

```mermaid
flowchart TD
    A["KiranaLang Framework (lib/kiranaui.krn, lib/kiranaui/*)"] --> B["Flat C99 ABI (src/c_api.zig, c_api_media.zig, c_api_studio.zig)"]
    B --> C["Pure-Zig Core (src/core/: css_parser, style, tree, layout, events, app)"]
    C --> D["Pure-Zig Compositor (src/graphics/: surface, renderer, widgets, canvas, svg, media, font, shaper)"]
    C --> E["Headless Inspector (src/testing/inspector.zig)"]
    D --> F["Platform Blank-Surface Shim (src/platform/win32.zig / headless / wasm32)"]
```

### 1. KiranaLang Framework Layer (`lib/`)

- **`kiranaui.krn` + `app_nodes.krn`**: Owns `App` (inheriting `AppBase`), FFI handle management, `CallbackRegistry` dispatch, theme application, font loading, tick hooks, and event loop execution.
- **`loader.krn`**: Resolves `kiranaui.dll` / `libkiranaui.so` / `libkiranaui.dylib` automatically via explicit path -> `KIRANAUI_LIB` -> `kirana.ffi.open("kiranaui")`.
- **`reactive.krn` + `element.krn` + `node.krn`**: Fine-grained reactive graph (`ReactiveRoot`, `Signal`, `Computed`, `Effect`) paired with deterministic `Element` / `OverlayElement` lifecycle hooks and `Node.release_handles()` cleanup.
- **Widgets & Scaffolder**: 40+ composable widgets, 9 vector charts, `VirtualGrid`, `ImageViewport`, `TestDriver`, and the pure-Kirana scaffolder (`lib/kiranaui/scaffolder/`).

### 2. Flat C99 ABI Bridge (`src/c_api*.zig` & `include/kiranaui.h`)

All communication between KiranaLang (or C, C++, Rust, Go, Python, or WASM callers) and the Zig engine crosses a flat, bounds-checked C99 ABI:
- **`src/c_api.zig`**: App lifecycle, window actions, CSS variables, font loading, node CRUD (`kui_node_create`, `kui_node_destroy`, `kui_node_clear_destroy`), layout, rendering (`kui_app_render_rgba`, `kui_app_save_png`), and synthetic input dispatch.
- **`src/c_api_media.zig`**: Raster image decoding (`stb_image`), stateless RGBA8 frame uploads (`kui_media_upload_frame`), and float zoom/pan transforms (`kui_media_set_view`).
- **`src/c_api_studio.zig`**: Frameless drag regions, global key hooks, close-request hooks, idle timeout control, and native OS file/folder dialogs.

Callbacks flow back from Zig through a single C trampoline (`CallbackFn(cb_id, ev_kind, arg)`) into `CallbackRegistry`, which queues and drains handlers safely inside `App.run()` (and synthetic dispatch methods) under the `app.on_error()` boundary.

## Frame Lifecycle: Layout, Two-Pass Painting, and Hit-Testing

```mermaid
flowchart LR
    S["1. Incremental Style Update (style_dirty nodes only)"] --> L["2. Flexbox & Grid Layout (tracks prev_rect deltas)"]
    L --> P1["3. Pass 1: Dirty-Rect Normal Flow (z-index <= 0)"]
    P1 --> P2["4. Pass 2: Dynamic Sorted Overlays (z-index > 0)"]
    P2 --> B["5. Partial BGRA8 Blit / RGBA8 Export"]
```

### Logical vs. Physical HiDPI Scaling

`App.effectiveScale()` computes `clamp(dpi_scale * ui_scale, 0.5, 4.0)` using Per-Monitor DPI Awareness v2 on Windows:
- **Layout and hit-testing** execute in logical CSS pixels (`logicalWidth = width / effectiveScale()`), keeping geometry identical across 1080p, 1440p, and 4K monitors.
- **Rasterization** draws directly into physical pixels (`Surface.scale = effectiveScale()`). Signed Distance Field (SDF) rounded rectangles, drop shadows, SVG paths, vector canvas commands, and TrueType glyphs all rasterize natively at full DPI without upscaling blur.

### Dirty-Rect Two-Pass Z-Index Compositing (`src/graphics/renderer.zig`)

1. **Dirty-rect tracking:** Every visual mutation (hover, focus, text edit, slider drag, scroll, media pan, or node move/destroy) unions the node's previous and current `visualBounds()` (including drop-shadow blur) into `tree.dirty_rect`.
2. **Pass 1 (Normal flow):** Clears only `dirty_rect` (`Surface.clearRect`) and walks `tree.root`, culling subtrees outside `dirty_rect` and skipping nodes with `display == .none`, `opacity <= 0.0`, or `z_index > 0`. Applies clip-rect intersection (`Rect.intersect`) for scroll and `overflow: hidden` containers.
3. **Pass 2 (Dynamic sorted overlays):** Collects all overlay roots with `z_index > 0` dynamically via `tree.collectOverlaysDyn` (with no fixed overlay count cap), sorts them ascending by `z_index`, and paints overlapping overlays over `dirty_rect`. Pointer hit-testing queries overlays in reverse z-order so clicks inside modals or popups never bleed through.

### Single-Buffer Zero-Copy Partial BGRA8 Presentation

`App.renderFrameWithFormat(is_bgra)` renders directly into `App.framebuffer` in native BGRA8 channel order for Win32 GDI presentation (avoiding a second RGBA-to-BGRA conversion buffer), and `Win32Window.presentBgraRect` blits only the painted sub-rectangle when doing an incremental update. Offscreen `app.render_rgba()` and `app.save_png()` render in RGBA8.

## True 0.0% Idle CPU Design

Desktop tools spend most of their lifetime waiting for user input. KiranaUI avoids polling timers when nothing is animating:

- **`App._sync_idle_wait()`**: Whenever `self._tick_handlers` is empty, KiranaUI calls `kui_app_set_idle_ms(handle, -1)` which sets `App.idle_wait_ms = 0xFFFFFFFF` (`INFINITE` OS wait).
- **Waking from sleep:** Any OS input event, window resize, close request, or programmatic `app.wakeup()` wakes the wait instantaneously.
- **Active tick hooks:** Registering an `app.on_tick(fn)` callback (for example, `Spinner`) switches the idle timeout to `33 ms` (~30 Hz). Removing the last hook via `app.off_tick(fn)` restores `INFINITE` sleep automatically.

## Deterministic Memory Recycling

- **Generational `NodeId` slot reuse:** `Node.destroy()` and `Node.clear_destroy()` call into Zig's subtree destroyer, releasing `media_rgba` buffers immediately, incrementing the slot's 22-bit generation counter (preventing ABA stale-handle bugs), and returning the slot to `tree.free_slots`. `PageRouter`, `Show`, keyed `For`, and `VirtualGrid` all rely on this to keep multi-screen and 10,000-item apps around ~11–24 MB RAM.
- **Byte-bounded LRU glyph atlas:** Rasterized glyph bitmaps in `FontEngine` are bounded by an 8 MB memory budget (`max_cache_bytes`), evicting only the oldest 25% of glyphs by recency tick instead of wiping the entire cache on overflow.
- **Per-window Win32 isolation:** Each `Win32Window` stores its window state in per-`HWND` `GWLP_USERDATA` with zero process-global window state, supporting independent multi-window layouts cleanly.
- **OpenType complex script shaping (`src/graphics/shaper.zig`):** Embedded Noto Sans Regular/Bold covers Latin text with zero external files. Text containing Indic/RTL codepoints (`U+0590..U+1FFF`, `ZWJ`/`ZWNJ`) routes through Win32 Uniscribe (`usp10.dll` + `gdi32.dll`) on Windows with EM-to-vertical-metrics calibration matching `stb_truetype`, and falls back to validated UTF-8 codepoint rendering on Linux, macOS, and WASM.

## Platform Target Comparison

| Target | Core Layout, CSS, SDF, Charts, SVG & `TestDriver` | Window Presentation | Complex Script Shaping |
| :--- | :---: | :--- | :--- |
| **Windows (`x86_64`)** | Full | Native Win32 BGRA8 surface, Per-Monitor DPI v2, frameless Aero Snap, OS dialogs | Win32 Uniscribe OpenType |
| **Linux (`x86_64`)** | Full | Headless software surface (`app.run()` exits cleanly; offscreen CI ready) | Validated UTF-8 + `stb_truetype` |
| **macOS** | Full | Headless software surface (`app.run()` exits cleanly; offscreen CI ready) | Validated UTF-8 + `stb_truetype` |
| **WebAssembly (`wasm32`)** | Full (`zig build wasm`) | Exported RGBA framebuffer | Validated UTF-8 + `stb_truetype` |

## Related Documentation

- Deep dive into dirty-rect partial repainting, zero-cap scaling, and keyed reconciliation: [Performance and Scaling Architecture](performance-and-scaling.md).
- How fine-grained reactivity connects to native node updates: [Reactivity Internals](reactivity-internals.md).
- Supported CSS declarations and theme tokens: [CSS Properties and CLI Reference](../reference/css-properties-and-cli.md).
