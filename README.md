# KiranaUI

> **Reactive, CSS-styled, OS-independent native desktop UI engine** built from scratch in pure Zig — zero Electron, zero WebView, zero Qt/GTK/WinUI widget dependencies.

## Key Capabilities (v0.3.0)

- **Crisp TrueType Typography (`Noto Sans` Embedded + Custom Fonts)**: Ships with embedded **Noto Sans Regular & Bold** (via `stb_truetype` glyph atlas cache) so apps render sharp anti-aliased text identically on every machine. Load custom `.ttf`/`.otf` fonts and fallback chains at runtime via `app.load_font()`, `app.set_default_font()`, `app.add_fallback_font()`, and CSS `font-family`.
- **Pure-Zig Vector SVG Icon Rasterizer**: Render custom `<svg>` icons (lines, circles, polylines, polygons, rects, quadratic/cubic paths, `currentColor`) directly onto the native surface — plus 21 built-in Lucide-style icons in `kiranaui.icons`.
- **Fine-Grained Reactive Signals**: `app.signal()`, `app.computed()`, `app.effect()`, `app.batch()`, and `app.provide()`/`app.inject()` update affected native nodes in O(1) with zero Virtual DOM diffing and automatic cleanup on disposal.
- **22+ Production UI Controls**:
  - **Layout**: `Column`, `Row`, `Grid`, `Card`, `ScrollView`, `Sidebar`, `Divider`, `Spacer`
  - **Inputs**: `Button` (6 variants + vector icons), `Input` (cursor, selection, clipboard `Ctrl+C`/`V`/`X`, password mode), `TextArea` (multi-line word wrap), `NumberInput`, `Select`, `Checkbox`, `Toggle`, `RadioGroup`, `Slider`
  - **Display & Data**: `Heading`, `Text`, `Icon`, `Badge`, `Progress`, `Alert`, `Tabs`, `NavItem`, `Accordion`, `Table`
  - **Overlays & Control Flow**: `Modal`, `Toast` (`position: absolute` + sorted `z-index`), `Show`, `For`
- **0.0% Idle CPU & Tiny Footprint**: Event-driven native loop (`MsgWaitForMultipleObjects` on Win32) with dirty-flag invalidation, Per-Monitor DPI awareness, smart cursors, and ~14 MB total RSS.
- **Headless Testing & AI-Agent Inspection (`TestDriver`)**: Playwright / Qt-Test style headless runner with semantic JSON scene-tree dumps (`dump_tree_json`), `test_id` lookup, pointer/keyboard simulation, viewport-clipping assertions, and built-in pure-Zig PNG screenshot export (`save_png`).
- **Flat C99 ABI (`include/kiranaui.h`)**: First-class bindings for **KiranaLang** (`kirana run` VM + `kirana build` Native AOT) and **Python** (`bindings/python/kiranaui`), plus WebAssembly (`zig build wasm`).

## Modular Folder Structure

Every source file is strictly modular and enforced under 450 lines via `tools/check_src_sizes.ps1`:

```text
kiranaui/
  assets/fonts/        # Embedded NotoSans-Regular.ttf & NotoSans-Bold.ttf
  include/             # C99 public ABI header (kiranaui.h)
  src/
    core/              # color, style, css_parser, tree, layout, events, app
    graphics/          # surface, font, svg, widgets, renderer, png
    platform/          # platform interface + OS backends (win32)
    testing/           # semantic JSON inspector & test_id resolver
    c_api.zig          # C-ABI exports
  bindings/
    kirana/            # Official KiranaLang framework (reactive, theme, icons, layout, inputs, feedback, control_flow, testing)
    python/            # Zero-dependency Python ctypes bindings
  examples/            # widget_gallery.krn, task_studio.krn, counter.krn, counter.py
  tests/               # reactive_test.krn, gallery_headless_test.krn
```

## Build & Test

```bash
# Build ReleaseFast shared library (kiranaui.dll / libkiranaui.so / libkiranaui.dylib)
zig build -Doptimize=ReleaseFast

# Run Zig core engine & layout/SVG/PNG/inspector unit tests
zig build test --summary all

# Build WebAssembly module
zig build wasm

# Enforce <= 450 lines/file architecture budget
powershell -NoProfile -File tools/check_src_sizes.ps1
```

## Launch Desktop Showcase Apps

```bash
# All-Controls Modern Widget Gallery (Sidebar, Inputs, Sliders, Table, Accordion, Modal, Toast, Themes, SVG Icons)
kirana run examples/widget_gallery.krn

# Reactive Task Studio App
kirana run examples/task_studio.krn

# Minimal Reactive Counter (KiranaLang & Python)
kirana run examples/counter.krn
python examples/counter.py
```

## Headless Automated Testing (CI & AI Agents)

```bash
# Run reactive Signals unit suite
kirana test tests/reactive_test.krn

# Run full headless Widget Gallery QA suite (clicks, typing, JSON tree & PNG export)
kirana test tests/gallery_headless_test.krn
```

```kirana
from kiranaui import App
from kiranaui.testing import TestDriver
from gallery_sections import mount_gallery

with App("zig-out/bin/kiranaui.dll", "QA", 1080, 720, "dark") as app:
    mount_gallery(app)
    driver = TestDriver(app)
    driver.render().assert_no_clipping()
    driver.click("nav-inputs").type_codes("input-fullname", [33])
    driver.click("nav-feedback").click("feedback-open-modal")
    driver.screenshot("zig-out/modal.png")
```

## Quick Start (KiranaLang)

```kirana
from kiranaui import App
from kiranaui.components import Column, Row, Card, Heading, Badge, Button, Toggle

with App("zig-out/bin/kiranaui.dll", "KiranaUI Counter", 520, 360, "dark") as app:
    count = app.signal(0)
    dark_mode = app.signal(true)
    doubled = app.computed(lambda: count.get() * 2)
    app.effect(lambda: app.set_theme("dark" if dark_mode.get() else "light"))

    root = Column(app, [
        Card(app, [
            Row(app, [Heading(app, "KiranaUI", 18), Toggle(app, dark_mode, "Dark")], "justify-content: space-between;"),
            Heading(app, lambda: f"Count: {count.get()}", 28),
            Badge(app, lambda: f"Doubled: {doubled.get()}", "accent"),
            Button(app, "Increment", lambda: count.update(lambda c: c + 1), "primary", "", "plus")
        ], "width: 360px; align-items: center;")
    ], "justify-content: center; align-items: center; background: var(--bg);")
    app.mount(root)
    app.run()
```
