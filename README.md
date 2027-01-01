# KiranaUI — Native Cross-Platform Reactive Desktop UI Framework for KiranaLang

[![Docs](https://img.shields.io/badge/docs-GitHub%20Pages-14b8a6.svg)](https://rvanveshana.github.io/kiranaui/) [![License: MIT](https://img.shields.io/badge/license-MIT-6366f1.svg)](LICENSE) [![Sponsor: RV Anveshana](https://img.shields.io/badge/sponsor-RV%20Anveshana-8b5cf6.svg)](https://rvanveshana.com)

**Author:** Ravikirana Byadarahalli · **Sponsor:** [RV Anveshana](https://rvanveshana.com) · **[Documentation & API Reference](https://rvanveshana.github.io/kiranaui/)**

![KiranaUI Studio Native Desktop Dashboard](docs/assets/ui_dashboard_dark.jpg)

> **KiranaUI** is a lightweight, reactive, CSS-styled native desktop UI framework for **KiranaLang**. It renders declarative Flexbox and CSS Grid interfaces directly onto an OS-independent RGBA/BGRA surface using a pure-Zig SDF and TrueType engine — with **no Electron, no Chromium, no WebView, and no OS widget toolkits (Qt, GTK, or WinUI)**.

---

## Why KiranaUI?

Modern desktop apps usually force a painful tradeoff: ship a 150 MB Chromium bundle with Electron, fight inconsistent OS webviews in Tauri, or wrestle with heavy platform-specific widget toolkits. KiranaUI takes a clean fourth path:

- **Widgetless, Pixel-Identical Surface Rendering**: Flexbox, CSS Grid (`repeat(N, 1fr)`), SDF rounded boxes, `rgba(...)` drop shadows, linear gradients, 45+ Lucide-style SVG icons, and 9 interactive vector charts all render through one deterministic pure-Zig software compositor.
- **Fine-Grained Signals Without a Virtual DOM**: `Signal`, `Computed`, `Effect`, `batch()`, `untrack()`, and `provide()`/`inject()` DI update only the exact native node that changed. Every built-in widget automatically disposes its effects and FFI callbacks when unmounted.
- **True 0.0% Idle CPU & Flat Memory**: When no animations or tick hooks are active, the native event loop sleeps indefinitely (`INFINITE` wait, woken immediately by OS input or `app.wakeup()`). Lazy `PageRouter` and `VirtualGrid` recycle native Zig node slots and release decoded image buffers on unmount, keeping multi-page studios around **~11–24 MB RAM**.
- **Full Desktop Text Editing & Unicode / Indic Shaping**: Single-line `Input` and multi-line `TextArea` support UTF-8 codepoint-safe editing (including Kannada and other Indic scripts), UTF-16 surrogate pairs, mouse-drag and `Shift+Arrows` selection, clipboard shortcuts (`Ctrl+A`/`C`/`X`/`V`), right-click context actions, and Per-Monitor DPI Awareness v2.
- **Zero-Config Native Library Discovery**: `App("My App", 1140, 760, "dark")` resolves `kiranaui.dll` / `libkiranaui.so` / `libkiranaui.dylib` automatically via `kirana.ffi.open("kiranaui")` (with optional `KIRANAUI_LIB` override) — launch compiled apps with **zero CLI arguments**.
- **Built-In Headless CI Testing (`TestDriver`)**: Run full multi-page UI suites headlessly in milliseconds without a display server — with `test_id` queries, synthetic clicks/typing/wheel events, `assert_no_clipping()`, semantic JSON scene dumps, live node-count leak assertions, and PNG snapshots.

---

## Quick Start

```powershell
# 1. Build the KiranaUI native engine library (ReleaseSafe) and verify Zig unit tests
zig build -Doptimize=ReleaseSafe
zig build test --summary all

# 2. Run the full 8-suite KiranaLang test suite (zero manual KIRANA_LIB_DIRS needed!)
kirana test

# 3. Launch the modular KiranaUI Studio example app
kirana run examples/studio_app/main.krn

# 4. Compile to a standalone native desktop binary and launch with zero arguments
kirana build examples/studio_app/main.krn -o zig-out/bin/studio_app.exe
./zig-out/bin/studio_app.exe
```

### Hello World in KiranaLang

```kirana
# kirana: language=en
from kiranaui import App
from kiranaui.components import Column, Row, Card, Heading, Text, Button, Badge

def main():
    with App("Hello KiranaUI", 720, 440, "dark") as app:
        clicks = app.signal(0)
        summary = app.computed(lambda: f"Total clicks: {clicks.get()}")

        ui = Column(app, [
            Card(app, [
                Row(app, [
                    Heading(app, "Welcome to KiranaUI", 22, "flex: 1;"),
                    Badge(app, lambda: f"v{app.version()}", "info")
                ], "gap: 10px;"),
                Text(app, summary, "font-size: 15px; color: var(--text-muted);"),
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

---

## Project & Example Layout

```text
kiranaui/
├── src/                        # Pure-Zig core engine, graphics compositor, shaper & C99 ABI
├── include/kiranaui.h          # Flat C99 ABI header (C, C++, Rust, Python, WASM)
├── lib/
│   ├── kiranaui.krn            # App controller, window/theme/font APIs & event loop
│   └── kiranaui/               # Reactive runtime, Element lifecycle, 40+ widgets, charts, TestDriver & scaffolder
├── cli/main.krn                # Thin CLI entrypoint (`new`, `generate` / `g`)
├── tests/                      # Zig engine tests + 8 KiranaLang headless UI/reactive/scaffolder suites
└── examples/
    ├── studio_app/             # Multi-page frameless Studio showcase (6 lazy-routed pages)
    ├── task_studio/main.krn    # Reactive Task Studio desktop app
    └── counter/main.krn        # Minimal reactive counter example
```

---

## Documentation

| Guide | Topics Covered |
| :--- | :--- |
| [Getting Started & Architecture](docs/getting-started-and-architecture.md) | Installation, zero-arg FFI loader, CLI scaffolder (`new`/`generate`), frameless `WindowHeader`, HiDPI scaling & `kirana build` |
| [Reactivity & Lifecycle](docs/reactivity-and-lifecycle.md) | `Signal`, `Computed`, `Effect`, `batch`, `untrack`, `on_cleanup`, DI, `Element`/`OverlayElement`, `Show`, `For` & automatic disposal |
| [Layout, CSS & Theming](docs/layout-css-and-theming.md) | Flexbox/Grid (`repeat(N, 1fr)`), `rgba()` shadows/gradients, `:hover`/`:active`/`:focus`, 4 themes, `customize_theme()` & Kannada/Indic OpenType fonts |
| [Widget Showcase & Props](docs/widget-showcase-and-props.md) | Desktop screenshots & prop tables for `Button`, `Input`, `TextArea`, `Slider`, `Select`, `ColorPicker`, `Spinner`, `DataTable`, `Tooltip` & more |
| [Navigation, Overlays & Dialogs](docs/navigation-overlays-and-dialogs.md) | `Tabs`, `TabBar`, lazy `PageRouter`, `Breadcrumb`, cascading `MenuBar`, `ContextMenu`, `ModalDialog`, `ConfirmDialog`, `ProgressDialog`, `Toast`, `CommandPalette` & `ShortcutManager` |
| [Charts, Media & Virtualization](docs/charts-media-and-virtualization.md) | All 9 interactive vector charts, `Sparkline`, `KpiCard`, `Image`, `VideoPlayer`, synced `ImageViewport`, `HistogramView` & `VirtualGrid` (10k+ items) |
| [Testing & Error Boundaries](docs/testing-and-error-boundaries.md) | Headless CI `TestDriver`, `assert_no_clipping`, PNG snapshots, `app.on_error()` & `app.on_close_request()` |
| [Use Cases & Advantages](docs/use-cases-and-advantages.md) | Honest architectural comparison vs Electron/Tauri/Qt/Flutter, platform matrix & C99 ABI reuse |

---

## Sponsors & Support

**KiranaUI** is free, MIT-licensed open-source software maintained independently by **Ravikirana Byadarahalli**. Sponsors receive visible logo, name, and link credit across our documentation sites, repository READMEs, and releases.

| Tier | Sponsors | How to Sponsor |
| :--- | :--- | :--- |
| **Founding & Platinum** | **[RV Anveshana](https://rvanveshana.com)** — *Open-Source Systems & AI Research* | [Contact RV Anveshana](https://rvanveshana.com/contact/) *(corporate sponsorship, invoices & priority support)* |
| **Gold & Community Backers** | *Your name or company logo here!* | [Support via Razorpay (UPI / Card)](https://razorpay.me/@ravikiranabyadarahalli) |

## Contributing

Bug fixes, new widgets, tests, benchmarks, documentation improvements, and examples are welcome. See **[CONTRIBUTING.md](CONTRIBUTING.md)** to get started, or star the repository to support the project.
