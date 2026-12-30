# KiranaUI Use Cases & Advantages

## Why KiranaUI vs. Electron, Tauri, Qt & Flutter?

| Framework | Typical Idle RAM | Binary / Bundle Size | Idle CPU | WebView / Browser Engine? | Open-Source License |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **KiranaUI (Pure Zig + Kirana AOT)** | **~11–24 MB** | **~2–4 MB total** | **0.0%** | **None (100% scratch renderer)** | **MIT** |
| Electron | 180–450 MB | 120–250 MB | 0.5–3% | Chromium + Node.js | MIT |
| Tauri | 60–140 MB | 10–25 MB | 0.2–1% | OS WebView2 / WebKit | MIT / Apache-2.0 |
| Qt (Widgets / QML) | 40–90 MB | 45–120 MB | 0.1–0.5% | Optional | GPL / Commercial |
| Flutter Desktop | 55–120 MB | 25–60 MB | 0.2–1% | Impeller / Skia | BSD-3 |

## Core Advantages

1. **Identical Rendering Across Every OS**: Zero platform widget quirks (no WinUI vs. GTK vs. AppKit drift) because Flexbox, CSS Grid, typography (embedded Noto Sans + custom fallbacks), SVG icons, and 2D vector charts are rendered by one unified Zig engine.
2. **Modern Web-Style DX Without Browser Bloat**: Style with familiar CSS (`flex-direction`, `grid-template-columns`, `var(--token)`, hover/focus/active rules) and manage state with fine-grained `Signals` (`signal`, `computed`, `effect`, `batch`).
3. **Built-In Headless QA & AI-Agent Testing**: `TestDriver` dumps semantic JSON widget trees, verifies layout bounds/clipping, simulates clicks/typing/keys, and captures headless PNG screenshots in CI with zero display server required.
4. **Polyglot C-ABI Engine**: First-class KiranaLang OOP bindings plus direct Python `ctypes`, C, Rust, and WebAssembly support using the exact same compiled core.

## Ideal Use Cases

- **Creative & Media Desktop Apps**: Photo studios, video/audio editors, and color grading tools needing 60fps virtualized grids, histograms, and zero-copy RGBA surfaces.
- **Enterprise Analytics & Observability Dashboards**: Multi-page apps with 9 built-in Plotly-style interactive charts, sortable `DataTable`s, and zero-bloat `PageRouter`.
- **Developer Tools & Local AI Studios**: Fast, low-RAM desktop companions for local LLMs/ONNX models, database explorers, and build/test monitors.
