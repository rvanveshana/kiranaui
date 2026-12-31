# Use Cases & Advantages

**KiranaUI** delivers the developer experience of modern web frameworks — Flexbox, CSS Grid, theme tokens, and fine-grained reactive Signals — compiled directly to **native KiranaLang executables** on a pure-Zig rendering engine with **zero WebView, zero Chromium, and zero OS widget toolkit lock-in**.

---

## Framework Comparison: KiranaUI vs. Electron, Tauri, Qt & Flutter

| Metric | **KiranaUI (KiranaLang AOT + Zig)** | Electron | Tauri | Qt (Widgets / QML) | Flutter Desktop |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Typical Idle RAM** | **~11–24 MB** | 180–450 MB | 60–140 MB | 40–90 MB | 55–120 MB |
| **Standalone Bundle Size** | **~2–4 MB total** | 120–250 MB | 10–25 MB | 45–120 MB | 25–60 MB |
| **Idle CPU Usage** | **0.0% (event-driven wait)** | 0.5–3% | 0.2–1% | 0.1–0.5% | 0.2–1% |
| **Browser / WebView Engine** | **None (100% custom renderer)** | Chromium + Node.js | OS WebView2 / WebKit | Optional | Impeller / Skia |
| **Cross-OS Visual Consistency** | **Pixel-identical** | Pixel-identical | Varies by OS WebView | Varies by theme/platform | Pixel-identical |
| **Headless CI UI Testing** | **Built-in (`TestDriver`, <5 ms)** | Playwright + Chromium | WebDriver / OS WebView | QtTest (needs display) | Flutter Driver |
| **Open-Source License** | **MIT** | MIT | MIT / Apache-2.0 | GPL / Commercial | BSD-3 |

---

## Core Architectural Advantages

### 1. Zero-WebView, Pixel-Identical Rendering Across Every OS
WebView-based wrappers inherit browser engine version drift (WebView2 vs. WebKitGTK vs. WKWebView), while OS-native wrappers suffer from WinUI vs. GTK vs. AppKit inconsistencies. KiranaUI renders Flexbox, CSS Grid, rounded SDF surfaces, embedded Noto Sans + OpenType Indic/Kannada typography, 45+ SVG icons, and 9 interactive charts through one deterministic Zig compositor.

### 2. Modern Web-Style DX Without Virtual DOM Overhead
Developers coming from Angular, SolidJS, or modern CSS feel immediately at home:
- Style every element with inline CSS (`flex-direction`, `grid-template-columns`, `var(--accent)`, `linear-gradient(...)`, `box-shadow`) and native `.hover_style()` / `.active_style()` / `.focus_style()`.
- Drive UI updates through fine-grained `Signal`, `Computed`, `Effect`, `batch()`, and `provide()`/`inject()` DI — updating only the single affected native node with zero Virtual DOM reconciliation.

### 3. Constant-Memory Multi-Page Enterprise Scaling
By separating lightweight `Store` Signals (~1 KB) from lazy `PageRouter` views and `VirtualGrid` row recycling, a 50-screen analytics studio or 10,000-photo media desk stays around **~11–24 MB RAM** with **0.0% idle CPU**.

### 4. First-Class Headless QA & AI-Agent Verification
`TestDriver` renders headlessly into an offscreen RGBA framebuffer in milliseconds — supporting `test_id` queries, synthetic clicks/typing/wheel events, `assert_no_clipping()`, semantic JSON scene tree dumps, live native node-count leak checks, and deterministic PNG screenshots right inside standard CI runners.

### 5. Polyglot C99 ABI & WebAssembly Ready
While **KiranaLang** is the first-class flagship language with full OOP `Element` bindings, KiranaUI exposes a flat C99 ABI (`include/kiranaui.h`). The identical compiled shared library also powers:
- **Python** (`ctypes`, see `examples/counter/counter.py`)
- **C / C++ / Rust / Zig** native hosts
- **WebAssembly** (`zig build wasm`) for browser previews

---

## Ideal Real-World Use Cases

| Domain | Why KiranaUI Fits Best | Key Primitives |
| :--- | :--- | :--- |
| **Creative & Media Desktop Studios** | 60fps virtualized thumbnail grids, zero-copy RGBA frame streaming, synchronized zoom/pan cameras, and live color histograms at <30 MB RAM. | `VirtualGrid`, `ImageViewport`, `SyncViewportGroup`, `HistogramView`, `ColorPicker`, `VideoPlayer` |
| **Enterprise Analytics & Observability** | Multi-page executive dashboards with interactive Plotly-style charts, sortable/searchable tables, cascading menus, and instant theme switching. | All 9 Charts, `KpiCard`, `Sparkline`, `DataTable`, `PageRouter`, `MenuBar`, `TabBar` |
| **Developer Tools & Local AI Companions** | Ultra-lightweight desktop UIs for local LLMs, ONNX pipelines, database explorers, and build monitors that don't steal RAM from your models. | `CommandPalette`, `ShortcutManager`, `WindowHeader`, `TextArea`, `ProgressDialog`, `app.on_error()` |
| **Multilingual & Regional Desktop Software** | Built-in OpenType complex script shaping (Kannada, Devanagari, Tamil, Telugu, Malayalam, Bengali, Arabic) with custom `.ttf`/`.otf` fallback chains. | `load_font()`, `set_default_font()`, `add_fallback_font()` |
| **Embedded & Industrial Kiosk UIs** | Single-binary ~3 MB deployment, 0% idle CPU, deterministic memory budget, and built-in headless clipping & regression QA. | `kirana build`, `TestDriver`, `assert_no_clipping()`, `app.live_node_count()` |

---

## Explore the Documentation

1. **[Getting Started & Architecture](getting-started-and-architecture.md)** — Install, scaffold with CLI (`new`/`generate`), configure frameless `WindowHeader` & HiDPI zoom, and compile native binaries.
2. **[Reactivity & Component Lifecycle](reactivity-and-lifecycle.md)** — `Signal`, `Computed`, `Effect`, `batch()`, `untrack()`, `on_cleanup()`, DI, `Element`/`OverlayElement`, `Show`, and `For`.
3. **[Layout, CSS & Theming](layout-css-and-theming.md)** — Flexbox/Grid props, pseudo-styles, 4 built-in themes, `customize_theme()`, and Indic/Kannada OpenType fonts.
4. **[Widget Showcase & Props Reference](widget-showcase-and-props.md)** — Screenshots, runnable examples, and prop tables for every form, feedback, and table widget.
5. **[Navigation, Overlays & Dialogs](navigation-overlays-and-dialogs.md)** — `TabBar`, `PageRouter`, `Breadcrumb`, `MenuBar`, `ContextMenu`, `ModalDialog`, `ConfirmDialog`, `ProgressDialog`, `Toast`, `CommandPalette`, and `ShortcutManager`.
6. **[Charts, Media & Virtualization](charts-media-and-virtualization.md)** — All 9 interactive charts, `Image`, `VideoPlayer`, `ImageViewport`, `HistogramView`, and `VirtualGrid`.
7. **[Testing & Error Boundaries](testing-and-error-boundaries.md)** — Headless `TestDriver` CI testing, `app.on_error()`, and `app.on_close_request()`.
