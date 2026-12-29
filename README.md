# KiranaUI

> **Reactive, CSS-styled, OS-independent native desktop UI engine** built from scratch in pure Zig — zero Electron, zero WebView, zero Qt/GTK/WinUI widget dependencies.

## Architecture: Best of Modern Web Frameworks, Zero Bloat

KiranaUI combines the strongest ideas from **SolidJS / Angular Signals / Svelte 5 Runes** (fine-grained reactive Signals with zero Virtual DOM diffing), **React / Flutter** (declarative composable widgets & control flow), and **Tailwind / CSS** (Flexbox, Grid, Wrap, CSS custom properties, `:hover`/`:active`/`:focus` pseudo-states, Dark/Light themes) on top of a tiny pure-Zig 2D SDF software rasterizer and 1% blank-surface OS shim:

- **99% OS-Independent Core (Pure Zig)**: Identical layout, widgets, and pixels on Windows, Linux, macOS, and WebAssembly (`zig build wasm`).
- **Fine-Grained Signals (`Signal`, `Computed`, `Effect`, `batch`, `provide`/`inject`)**: Changing state triggers O(1) surgical updates directly to affected native nodes — no VDOM tree diffing.
- **Built-In Interactive Native Widgets**: `Column`, `Row`, `Grid`, `Card`, `ScrollView`, `Divider`, `Text`, `Heading`, `Badge`, `Button`, `Input` (cursor, arrows, Home/End, Delete, Enter submit, placeholder, password mode), `Checkbox`, `Toggle`, `Slider` (mouse drag + keyboard), `Progress`, `Tabs`, `Show`, and `For`.
- **Zero-Leak Node Slot Recycling & Idle-Smart Repaint**: `destroySubtree()` recycles node IDs automatically; the event loop repaints only when dirty for near-0% idle CPU.
- **Flat C99 ABI (`include/kiranaui.h`)**: First-class bindings for **KiranaLang** (`kirana run` VM + `kirana build` Native AOT) and **Python** (`ctypes`), easily wrappable from C, Rust, and Go.

## Build & Test

```bash
# Build native shared library (kiranaui.dll / libkiranaui.so / libkiranaui.dylib) + static lib
zig build -Doptimize=ReleaseFast

# Run Zig core engine & widget unit tests
zig build test

# Build WebAssembly module
zig build wasm
```

## Run KiranaLang Desktop Apps

```bash
# Launch the reactive Task Studio desktop app
kirana run examples/task_studio.krn

# Or run the reactive Counter app
kirana run examples/counter.krn

# Headless verification (CI / automated testing)
kirana run examples/task_studio.krn -- zig-out/bin/kiranaui.dll --headless
kirana run examples/counter.krn -- zig-out/bin/kiranaui.dll --headless
```

## Reactive Example (KiranaLang)

```kirana
from kiranaui import App
from kiranaui.reactive import signal, computed, effect
from kiranaui.components import Column, Row, Card, Heading, Badge, Button, Toggle

count = signal(0)
dark_mode = signal(true)
doubled = computed(lambda: count.get() * 2)

with App("zig-out/bin/kiranaui.dll", "KiranaUI Counter", 520, 360, "dark") as app:
    app.track_effect(effect(lambda: app.set_theme("dark" if dark_mode.get() else "light")))
    root = Column(app, [
        Card(app, [
            Row(app, [Heading(app, "KiranaUI", 18), Toggle(app, dark_mode, "Dark")], "justify-content: space-between;"),
            Heading(app, lambda: f"Count: {count.get()}", 28),
            Badge(app, lambda: f"Doubled: {doubled.get()}", "accent"),
            Button(app, "+ Increment", lambda: count.update(lambda c: c + 1), "primary")
        ], "width: 360px; align-items: center;")
    ], "justify-content: center; align-items: center; background: var(--bg);")
    app.mount(root)
    app.run()
```
