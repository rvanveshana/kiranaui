# KiranaUI — Native Cross-Platform Reactive Desktop UI Framework for KiranaLang

[![Docs](https://img.shields.io/badge/docs-GitHub%20Pages-14b8a6.svg)](https://rvanveshana.github.io/kiranaui/) [![License: MIT](https://img.shields.io/badge/license-MIT-6366f1.svg)](LICENSE) [![Sponsor: RV Anveshana](https://img.shields.io/badge/sponsor-RV%20Anveshana-8b5cf6.svg)](https://rvanveshana.com)

**Author:** Ravikirana Byadarahalli · **Sponsor:** [RV Anveshana](https://rvanveshana.com) · **[Documentation & API Reference](https://rvanveshana.github.io/kiranaui/)**

![KiranaUI Studio Native Desktop Dashboard](docs/assets/ui_dashboard_dark.jpg)

> **KiranaUI** is a lightweight, reactive, CSS-styled native desktop UI framework for **KiranaLang**. It computes Flexbox and CSS Grid layouts in a pure-Zig engine and rasterizes SDF geometry, SVG icons, vector charts, and TrueType/OpenType text directly onto a native surface — with **no Electron, no Chromium, no WebView, and no OS widget toolkits (Qt, GTK, or WinUI)**.

---

## First Steps

Build the native engine, run the test suites, or launch the modular Studio showcase:

```powershell
# 1. Build the ReleaseSafe native engine and run Zig unit tests
zig build -Doptimize=ReleaseSafe
zig build test --summary all

# 2. Run all 9 KiranaLang UI, reactive, chart, media, lifecycle, scalability & scaffolder suites
kirana test

# 3. Launch KiranaUI Studio or compile a standalone native executable
kirana run examples/studio_app/main.krn
kirana build examples/studio_app/main.krn -o zig-out/bin/studio_app.exe
./zig-out/bin/studio_app.exe
```

Minimal reactive app (`main.krn`):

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

## Documentation

### Tutorials

Hands-on walkthroughs building complete native desktop apps step by step:

| Tutorial | What You Build |
| :--- | :--- |
| [0. Start From Zero](docs/tutorials/00-start-from-zero.md) | Complete beginner guide: UI trees, Flexbox & Grid visual diagrams, Signals, keyed `For()` lists & shortcuts |
| [1. Build Your First Desktop App](docs/tutorials/01-first-desktop-app.md) | Scaffold with `kiranaui new`, wire a reactive counter & settings form, run natively and headlessly |
| [2. Build an Interactive Dashboard](docs/tutorials/02-interactive-dashboard.md) | Multi-page Studio shell with persistent `Store`, `WindowHeader`, `PageRouter`, charts & Dark/Light themes |
| [3. Media Studio & VirtualGrid](docs/tutorials/03-media-and-virtual-grid.md) | 12,000-item `VirtualGrid`, synchronized `ImageViewport` zoom/pan, `ColorPicker` & `CommandPalette` |

### How-to Guides

Task-focused recipes for styling, state management, forms, navigation, visualization, testing, and deployment:

| Guide | Topics Covered |
| :--- | :--- |
| [Style with CSS, Themes & Fonts](docs/how-to/style-with-css-and-themes.md) | Flexbox/Grid, `:hover`/`:active`/`:focus`, CSS variables, 4 themes, HiDPI zoom & Kannada/Indic OpenType shaping |
| [Manage Reactive State](docs/how-to/manage-reactive-state.md) | `Signal`, `Computed`, `Effect`, `batch()`, `untrack()`, `on_cleanup()`, DI, `Element` lifecycle, `Show` & `For` |
| [Build Forms & Input Controls](docs/how-to/build-forms-and-inputs.md) | `Input`, `TextArea`, `NumberInput`, `Checkbox`, `Toggle`, `RadioGroup`, `Slider`, `Select`, `ColorPicker`, validation & context menus |
| [Build Navigation, Menus & Overlays](docs/how-to/build-navigation-and-overlays.md) | `TabBar`, `Tabs`, `PageRouter`, `Breadcrumb`, cascading `MenuBar`, `ContextMenu`, `ModalDialog`, `ConfirmDialog`, `ProgressDialog`, `Toast`, `Tooltip` & `CommandPalette` |
| [Render Charts & Canvas Graphics](docs/how-to/render-charts-and-canvas.md) | All 9 interactive vector charts, `KpiCard`, `Sparkline`, and custom `NODE_CANVAS` drawing commands |
| [Test UI Headlessly & Error Boundaries](docs/how-to/test-ui-headlessly.md) | Headless `TestDriver`, `assert_no_clipping()`, node-count leak checks, PNG snapshots & `app.on_error()` |
| [Scaffold & Ship Native Binaries](docs/how-to/scaffold-and-ship-binaries.md) | `kiranaui new` / `generate`, `kirana.json` schematic paths, asset bundling, `kirana build` & WASM builds |

### Topic Guides

Deep dives into how KiranaUI works under the hood:

| Topic | Topics Covered |
| :--- | :--- |
| [Architecture & Rendering Pipeline](docs/topics/architecture-and-rendering.md) | Pure-Zig SDF/TrueType compositor, flat C99 ABI, HiDPI scaling, dirty-rect partial repainting & 0.0% idle CPU |
| [Performance & Scaling Architecture](docs/topics/performance-and-scaling.md) | Dirty-rect partial blitting, per-node CSS caching, generational `NodeId`s, keyed `For()`, zero caps & 8 MB LRU glyph atlas |
| [Reactivity Internals](docs/topics/reactivity-internals.md) | Scoped `ReactiveRoot`, dynamic re-tracking, batched flushing, cycle guard & deterministic subtree disposal |

### Reference & API Reference

Complete reference manuals for every widget, CSS property, theme token, icon, and CLI option — complemented by full KDoc API pages published on **[rvanveshana.github.io/kiranaui](https://rvanveshana.github.io/kiranaui/)**:

| Reference | Scope |
| :--- | :--- |
| [Core, Layout, Navigation & Feedback](docs/reference/widgets-core-and-layout.md) | `App`, `Node`, `Element`, `OverlayElement`, `ReactiveRoot`, layout containers, navigation, menus, dialogs & `TestDriver` |
| [Inputs, ColorPicker & Studio Widgets](docs/reference/widgets-inputs-and-studio.md) | Form controls, `ColorPicker`, `ShortcutManager`, `IconBtn`, `CommandPalette` & `HistogramView` |
| [Data Tables, Charts & Media](docs/reference/widgets-data-charts-and-media.md) | `Table`, `DataTable`, `VirtualGrid`, all 9 charts, `chart_draw*`, `Image`, `VideoPlayer` & `ImageViewport` |
| [CSS Properties, Themes, Icons & CLI](docs/reference/css-properties-and-cli.md) | Every parsed CSS property, all 4 theme token palettes, 45+ built-in SVG icons & `kiranaui` CLI flags |

---

## Project Layout

```text
kiranaui/
├── src/                        # Pure-Zig core engine, graphics compositor, shaper & C99 ABI
├── include/kiranaui.h          # Flat C99 ABI header (C, C++, Rust, Go, Python, WASM)
├── lib/
│   ├── kiranaui.krn            # App controller, window/theme/font APIs & event loop
│   └── kiranaui/               # Reactive runtime, Element lifecycle, 40+ widgets, charts, TestDriver & scaffolder
├── cli/main.krn                # Thin CLI entrypoint (`new`, `generate` / `g`)
├── docs/                       # Structured tutorials, how-to guides, topic guides & references
├── tests/                      # Zig engine tests + 9 KiranaLang headless UI/reactive/scalability/scaffolder suites
└── examples/                   # studio_app, task_studio, and counter runnable apps
```

---

## Sponsors & Support

**KiranaUI** is free, MIT-licensed open-source software maintained independently by **Ravikirana Byadarahalli**. Sponsors receive visible logo, name, and link credit across our documentation sites, repository READMEs, and releases.

| Tier | Sponsors | How to Sponsor |
| :--- | :--- | :--- |
| **Founding & Platinum** | **[RV Anveshana](https://rvanveshana.com)** — *Open-Source Systems & AI Research* | [Contact RV Anveshana](https://rvanveshana.com/contact/) *(corporate sponsorship, invoices & priority support)* |
| **Gold & Community Backers** | *Your name or company logo here!* | [Support via Razorpay (UPI / Card)](https://razorpay.me/@ravikiranabyadarahalli) |

## Contributing

Bug fixes, new widgets, tests, benchmarks, documentation improvements, and examples are welcome. See **[CONTRIBUTING.md](CONTRIBUTING.md)** to get started, or star the repository to support the project.
