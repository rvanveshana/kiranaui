# KiranaUI

[![Docs](https://img.shields.io/badge/docs-GitHub%20Pages-14b8a6.svg)](https://rvanveshana.github.io/kiranaui/) [![Sponsor: RV Anveshana](https://img.shields.io/badge/sponsor-RV%20Anveshana-8b5cf6.svg)](https://rvanveshana.com)

**Author:** Ravikirana Byadarahalli · **Sponsor:** [RV Anveshana](https://rvanveshana.com) · **[Documentation & API Reference](https://rvanveshana.github.io/kiranaui/)**

![KiranaUI Studio Native Desktop Dashboard](docs/assets/ui_dashboard_dark.jpg)

> **Reactive, CSS-styled, OS-independent native desktop UI engine** built for **KiranaLang** with a lightweight native rendering core — zero Electron, zero WebView, zero Qt/GTK/WinUI widget dependencies.

## Highlights

- **Zero-Arg Native Launch & Auto Library Loader**: `App("My App", 1140, 760, "dark")` automatically discovers `kiranaui.dll` / `libkiranaui.so` / `libkiranaui.dylib` next to the `.exe` or in `zig-out/bin/` — run `.\studio_app.exe` with **zero CLI arguments**.
- **Zero-Bloat Lazy `PageRouter` for Huge Apps**: Enterprise apps with 50+ pages mount **only the active page's UI tree** while keeping all user state alive in lightweight `Signals` (~1 KB). Switching pages destroys hidden UI subtrees, recycles Zig node slots, and cleans up FFI callbacks — keeping RAM flat (`~11 MB`) and idle CPU at `0.0%`.
- **Full Desktop Text Editing & Cursors**: Single-line `Input` and multi-line `TextArea` support mouse-drag text selection, `Shift+Arrows`/`Home`/`End` selection, visual selection highlights, a crisp 1.5px proportional caret, `Ctrl+A`/`C`/`X`/`V`, and right-click context actions (`Cut`, `Copy`, `Paste`, `Select All`, `Clear`). Controls automatically switch native cursors (`.ibeam` on text drag, `.size_we` on slider drag, `.hand` on clickable controls).
- **9 Interactive Plotly-Style Vector Charts + KPIs**: Pure-Zig anti-aliased `LineChart`/`AreaChart`, `BarChart`, `HorizontalBarChart`, `StackedBarChart`, `ScatterChart`, `GaugeChart`, `HeatmapChart`, `PieChart`, `DonutChart`, `Sparkline`, and `KpiCard` with hover crosshairs, floating dark tooltips, and Area/Line & Zoom modebar controls.
- **Cross-OS Frameless Chrome, Cascading Submenus & 4 Tab Variants**: Customizable `WindowHeader` (Aero Snap + 8-way resize), `MenuBar` with cascading `"submenu"` flyouts, right-click `ContextMenu`, `TabBar` (`"pill"`, `"underline"`, `"boxed"`, `"vertical"` + icons, badges & closable tabs), `Breadcrumb`, `ColorPicker`, sortable/filterable `DataTable`, `Image`, modular `VideoPlayer`, and 32 built-in SVG icons.
- **True HiDPI Typography & Headless QA (`TestDriver`)**: Embedded Noto Sans Regular/Bold, live `Ctrl+`/`-`/`0` zoom, semantic JSON scene dumps, clipping checks, and PNG snapshots.

## Modular Example Apps

```text
examples/
  studio_app/               # Full modular enterprise Studio App
    main.krn                # Entry point (zero DLL arg required!)
    shell.krn               # Frameless WindowHeader, MenuBar submenus, ContextMenus & PageRouter
    store.krn               # Persistent Signals Store (~1 KB, survives page unmounts)
    pages/
      dashboard.krn         # KPIs + Interactive Line, Bar & Donut charts
      charts_gallery.krn    # HorizontalBar, StackedBar, Scatter, Gauge, Heatmap & Pie charts
      inputs_and_text.krn   # Drag selection, Shift+Arrows, Right-Click Cut/Copy/Paste, Sliders
      tabs_and_router.krn   # 4 TabBar variants, Breadcrumb & live PageRouter node-count monitor
      data_and_overlays.krn # Sortable DataTable, Accordions, For/Show, Alerts, Modal & Toast
      media_and_color.krn   # Live ColorPicker, SVG Icons, IconButtons & VideoPlayer
  task_studio/main.krn      # Reactive Task Studio desktop app
  counter/
    main.krn                # KiranaLang reactive counter
    counter.py              # Python ctypes counter using the identical DLL
```

## Documentation

| Guide | Topics Covered |
|---|---|
| [Getting Started & Architecture](docs/getting-started-and-architecture.md) | Installation, CLI scaffolder (`new`/`generate`), frameless `WindowHeader`, HiDPI scaling & `kirana build` |
| [Reactivity & Lifecycle](docs/reactivity-and-lifecycle.md) | `Signal`, `Computed`, `Effect`, `batch`, `untrack`, `on_cleanup`, DI, `Element`/`OverlayElement`, `Show` & `For` |
| [Layout, CSS & Theming](docs/layout-css-and-theming.md) | Flexbox/Grid props, `:hover`/`:active`/`:focus`, CSS variables, 4 themes, `customize_theme()` & Indic/Kannada OpenType fonts |
| [Widget Showcase & Props](docs/widget-showcase-and-props.md) | Real desktop screenshots & prop tables for `Button`, `Input`, `TextArea`, `Slider`, `Select`, `ColorPicker`, `Spinner`, `DataTable`, `Tooltip` & more |
| [Navigation, Overlays & Dialogs](docs/navigation-overlays-and-dialogs.md) | `Tabs`, `TabBar`, lazy `PageRouter`, `Breadcrumb`, cascading `MenuBar`, `ContextMenu`, `ModalDialog`, `ConfirmDialog`, `ProgressDialog`, `Toast`, `CommandPalette` & `ShortcutManager` |
| [Charts, Media & Virtualization](docs/charts-media-and-virtualization.md) | All 9 interactive vector charts, `Sparkline`, `KpiCard`, `Image`, `VideoPlayer`, synced `ImageViewport`, `HistogramView` & `VirtualGrid` (10k+ items) |
| [Testing & Error Boundaries](docs/testing-and-error-boundaries.md) | Headless CI `TestDriver`, `assert_no_clipping`, PNG snapshots, `app.on_error()` & `app.on_close_request()` |
| [Use Cases & Advantages](docs/use-cases-and-advantages.md) | Benchmarks vs Electron/Tauri/Qt/Flutter, zero-WebView architecture & polyglot C-ABI |

## Quick Start

```powershell
# 1. Build KiranaUI ReleaseFast shared library & verify Zig engine tests
zig build -Doptimize=ReleaseFast
zig build test --summary all
zig build wasm

# 2. Launch the Modular Studio App (zero DLL path argument!)
# PowerShell (Windows):
$env:KIRANA_LIB_DIRS = "$PWD\lib"
kirana run examples/studio_app/main.krn

# Bash / zsh (Linux / macOS):
# export KIRANA_LIB_DIRS="$PWD/lib"
# kirana run examples/studio_app/main.krn

# 3. Compile directly to a standalone native executable & launch with ZERO arguments!
kirana build examples/studio_app/main.krn -o zig-out/bin/studio_app.exe
./zig-out/bin/studio_app.exe
```

---

## Documentation, Author & Sponsor

- **Documentation & API Reference**: [https://rvanveshana.github.io/kiranaui/](https://rvanveshana.github.io/kiranaui/)
- **Author**: Ravikirana Byadarahalli
- **Sponsored by**: **[RV Anveshana](https://rvanveshana.com)** ([https://rvanveshana.com](https://rvanveshana.com))
- **License**: MIT
---

## Sponsors & Support

**KiranaUI** is free, open-source software maintained independently by **Ravikirana Byadarahalli**. Sponsors receive visible logo, name, and link credit across our documentation sites, repository READMEs, and releases.

| Tier | Sponsors | How to Sponsor |
| :--- | :--- | :--- |
| **Founding & Platinum** | **[RV Anveshana](https://rvanveshana.com)** — *Open-Source Systems & AI Research* | [Contact RV Anveshana](https://rvanveshana.com/contact/) *(corporate sponsorship, invoices & priority support)* |
| **Gold & Community Backers** | *Your name or company logo here!* | [Support via Razorpay (UPI / Card)](https://razorpay.me/@ravikiranabyadarahalli) |

## Contributing

Contributions of every kind — bug fixes, new features, tests, benchmarks, documentation improvements, and examples — are warmly welcomed! See **[CONTRIBUTING.md](CONTRIBUTING.md)** to get started, or support the project for free by starring the repository and sharing your feedback.