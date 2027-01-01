# Use Cases & Architectural Advantages

**KiranaUI** combines modern declarative CSS layout (Flexbox, CSS Grid, theme tokens) and fine-grained reactive Signals with a **widgetless, pure-Zig native surface renderer** — giving **KiranaLang** desktop applications tiny native binaries, flat memory usage, and 0.0% idle CPU with **zero Electron, zero WebView, and zero Qt/GTK/WinUI widget dependencies**.

---

## Framework Comparison: KiranaUI vs. Electron, Tauri, Qt & Flutter

| Metric | **KiranaUI (KiranaLang AOT + Zig)** | Electron | Tauri | Qt (Widgets / QML) | Flutter Desktop |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Typical Idle RAM** | **~11–24 MB** | 180–450 MB | 60–140 MB | 40–90 MB | 55–120 MB |
| **Standalone Bundle Size** | **~2–4 MB total** | 120–250 MB | 10–25 MB | 45–120 MB | 25–60 MB |
| **Idle CPU Usage** | **0.0% (`INFINITE` event wait)** | 0.5–3% | 0.2–1% | 0.1–0.5% | 0.2–1% |
| **Rendering Pipeline** | **Pure-Zig SDF + TrueType surface** | Chromium + Node.js | OS WebView2 / WebKit | Native / Scene Graph | Impeller / Skia |
| **Cross-OS Visual Consistency** | **Pixel-identical** | Pixel-identical | Varies by OS WebView | Varies by platform theme | Pixel-identical |
| **Headless CI UI Testing** | **Built-in (`TestDriver`, <5 ms)** | Playwright + Chromium | WebDriver / OS WebView | QtTest (needs display) | Flutter Driver |
| **Open-Source License** | **MIT** | MIT | MIT / Apache-2.0 | GPL / Commercial | BSD-3 |

---

## Core Architectural Advantages

### 1. Widgetless, Zero-WebView Surface Rendering
WebView wrappers inherit browser engine drift across OS releases (WebView2 vs. WebKitGTK vs. WKWebView), while OS-widget wrappers force lowest-common-denominator styling across WinUI, GTK, and AppKit. KiranaUI renders Flexbox, CSS Grid (`repeat(N, 1fr)`), rounded SDF primitives, `rgba(...)` shadows, linear gradients, embedded Noto Sans + OpenType Indic/Kannada typography, 45+ SVG icons, and 9 interactive charts through one deterministic pure-Zig software compositor.

### 2. Modern Web-Style DX Without Virtual DOM Overhead
- Style every element with familiar CSS (`flex-direction`, `grid-template-columns`, `var(--accent)`, `linear-gradient(...)`, `box-shadow`) and native `.hover_style()` / `.active_style()` / `.focus_style()`.
- Drive UI updates through fine-grained `Signal`, `Computed`, `Effect`, `batch()`, `untrack()`, and `provide()`/`inject()` DI — updating only the single affected native node with deterministic `on_dispose` cleanup.

### 3. Constant-Memory Multi-Page Scaling & True 0.0% Idle CPU
By storing domain state in lightweight `Store` Signals (~1 KB) while `PageRouter` and `VirtualGrid` destroy off-screen UI subtrees, release `media_rgba` pixel buffers immediately, and recycle Zig node IDs, a 50-screen studio or 10,000-photo gallery stays around **~11–24 MB RAM**. When no tick animations are mounted, the native event loop waits indefinitely (`INFINITE`) with zero wakeups until OS input or `app.wakeup()`.

### 4. Built-In Headless QA & Semantic Tree Inspection
`TestDriver` renders directly into an offscreen RGBA framebuffer in milliseconds — supporting `test_id` lookup, synthetic clicks/typing/wheel events, `assert_no_clipping()`, escaped semantic JSON tree dumps, live node-count leak checks, and deterministic PNG screenshots on standard CI runners with no display server required.

### 5. Polyglot C99 ABI & WebAssembly Ready
While **KiranaLang** is the first-class language with full OOP `Element` bindings, KiranaUI exports a clean, bounds-checked flat C99 ABI (`include/kiranaui.h`). The same compiled library can be embedded in **C, C++, Rust, Go, Python (`ctypes`)**, or compiled to **WebAssembly** (`zig build wasm`).

---

## Platform Matrix

| Target | Core Layout, CSS, SVG, Charts, Fonts & Headless `TestDriver` | Interactive Window Surface | Complex Script Shaping |
| :--- | :---: | :---: | :---: |
| **Windows (`x86_64`)** | Full | Native Win32 BGRA surface (Per-Monitor DPI v2, frameless chrome, Aero Snap, OS dialogs) | Native Uniscribe OpenType (Kannada, Devanagari, Tamil, Telugu, Malayalam, Bengali, Arabic) |
| **Linux (`x86_64`)** | Full | Headless software surface (exits `app.run()` cleanly; CI & offscreen rendering ready) | Validated UTF-8 + `stb_truetype` glyph fallback |
| **macOS** | Full | Headless software surface (exits `app.run()` cleanly; CI & offscreen rendering ready) | Validated UTF-8 + `stb_truetype` glyph fallback |
| **WebAssembly (`wasm32`)** | Full (`zig build wasm`) | Browser canvas via exported RGBA framebuffer | Validated UTF-8 + fallback |

---

## Ideal Real-World Use Cases

| Domain | Why KiranaUI Fits Best | Key Primitives |
| :--- | :--- | :--- |
| **Creative & Media Desktop Studios** | 60fps virtualized thumbnail grids, zero-copy RGBA frame streaming, synchronized zoom/pan cameras, and live color histograms at ~15–25 MB RAM. | `VirtualGrid`, `ImageViewport`, `SyncViewportGroup`, `HistogramView`, `ColorPicker`, `VideoPlayer` |
| **Enterprise Analytics & Observability** | Multi-page executive dashboards with interactive Plotly-style charts, sortable/searchable tables, cascading menus, and live theme switching. | All 9 Charts, `KpiCard`, `Sparkline`, `DataTable`, `PageRouter`, `MenuBar`, `TabBar` |
| **Developer Tools & Local AI Companions** | Ultra-lightweight desktop UIs for local LLMs, ONNX pipelines, database explorers, and build monitors that preserve RAM for your models. | `CommandPalette`, `ShortcutManager`, `WindowHeader`, `TextArea`, `ProgressDialog`, `app.on_error()` |
| **Multilingual & Regional Desktop Software** | Native Kannada and Indic OpenType shaping, UTF-8 codepoint-safe editing, and Unicode file path support on Windows. | `load_font()`, `set_default_font()`, `add_fallback_font()` |
| **Embedded & Industrial Kiosk UIs** | Single-folder ~3 MB deployment, 0.0% idle CPU, deterministic memory budget, and built-in headless clipping & regression QA. | `kirana build`, `TestDriver`, `assert_no_clipping()`, `app.live_node_count()` |

---

## Explore the Documentation

1. **[Getting Started & Architecture](getting-started-and-architecture.md)** — Install, scaffold with CLI (`new`/`generate`), configure frameless `WindowHeader` & HiDPI zoom, and compile native binaries.
2. **[Reactivity & Component Lifecycle](reactivity-and-lifecycle.md)** — `Signal`, `Computed`, `Effect`, `batch()`, `untrack()`, `on_cleanup()`, DI, `Element`/`OverlayElement`, `Show`, and `For`.
3. **[Layout, CSS & Theming](layout-css-and-theming.md)** — Flexbox/Grid props, `rgba()` shadows/gradients, pseudo-styles, 4 themes, `customize_theme()`, and Kannada/Indic OpenType fonts.
4. **[Widget Showcase & Props Reference](widget-showcase-and-props.md)** — Screenshots, runnable examples, and prop tables for every form, feedback, and table widget.
5. **[Navigation, Overlays & Dialogs](navigation-overlays-and-dialogs.md)** — `TabBar`, `PageRouter`, `Breadcrumb`, `MenuBar`, `ContextMenu`, `ModalDialog`, `ConfirmDialog`, `ProgressDialog`, `Toast`, `CommandPalette`, and `ShortcutManager`.
6. **[Charts, Media & Virtualization](charts-media-and-virtualization.md)** — All 9 interactive charts, `Image`, `VideoPlayer`, `ImageViewport`, `HistogramView`, and `VirtualGrid`.
7. **[Testing & Error Boundaries](testing-and-error-boundaries.md)** — Headless `TestDriver` CI testing, `app.on_error()`, and `app.on_close_request()`.
