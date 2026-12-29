# KiranaUI

**KiranaUI** is an open-source, MIT-licensed, OS-independent native desktop UI engine written from scratch in Zig — designed for **KiranaLang** as its flagship ecosystem language, with a flat C99 ABI (`include/kiranaui.h`) so **Python**, C, Rust, Go, and WebAssembly can all drive the exact same UI engine.

## Why KiranaUI?

- **Zero OS Widget Libraries, Zero WebView/Electron**: Renders every pixel (rounded corners, borders, linear gradients, soft drop shadows, typography) identically from scratch across Windows, Linux, macOS, and WASM using only a minimal raw blank OS framebuffer surface.
- **Modern CSS-Like Styling & Layout**: Flexbox (`row`/`column`, `justify-content`, `align-items`, `gap`, `flex-grow`), CSS Grid (`grid-template-columns`), CSS variables (`var(--accent)`), and pseudo-states (`:hover`, `:active`).
- **Decoupled Architecture**: Ships as a standalone shared/static library (`kiranaui.dll` / `libkiranaui.so` / `libkiranaui.dylib` / `kiranaui.wasm`) — zero binary bloat or runtime overhead inside core `kirana`.
- **Multi-Language Flat C-ABI**: Official bindings for **KiranaLang** (`bindings/kirana/kiranaui.krn`) and **Python** (`bindings/python/kiranaui/`).

## Build & Test

```bash
zig build        # Builds shared lib, static lib, and installs include/kiranaui.h
zig build test   # Runs CSS, Flexbox/Grid layout, input, callback, and RGBA pixel tests
zig build wasm   # Builds the identical engine for WebAssembly
```

## Quickstart

### KiranaLang (VM or Native AOT)
```bash
kirana run examples/counter.krn -- zig-out/bin/kiranaui.dll
kirana run examples/counter.krn -- zig-out/bin/kiranaui.dll --headless
```

### Python (`ctypes`)
```bash
python examples/counter.py
python examples/counter.py --headless
```
