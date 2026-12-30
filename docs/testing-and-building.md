# Headless Testing, AI-Agent QA & Building Native `.exe` Apps

Desktop UIs are notoriously hard to test. KiranaUI solves this natively with a built-in **headless compositor**, **semantic JSON scene inspector**, **PNG snapshot encoder**, **live node-count tracker**, and **Playwright/Qt-Test style `TestDriver`**.

## Headless `TestDriver` (`kiranaui.testing`)

Tests run in milliseconds without opening any OS window — ideal for CI pipelines and AI-agent visual verification:

```kirana
from kiranaui import App
from kiranaui.testing import TestDriver
from shell import mount_studio_app

with App("Studio QA", 1140, 760, "dark") as app:
    st = mount_studio_app(app)
    d = TestDriver(app)

    # Render headlessly & verify zero non-scrollable viewport clipping
    d.render().assert_no_clipping()
    base_nodes = app.live_node_count()

    # Click controls by test_id, test text selection/clipboard & PageRouter recycling
    d.click("nav-inputs")
    inp = app.find_by_test_id("input-fullname")
    inp.select_all()
    inp.copy()
    inp.clear_text()
    inp.paste()

    # Save crisp PNG screenshot directly from the software framebuffer
    d.screenshot("zig-out/qa_snapshot.png")
```

### Running All Built-In Test Suites

```powershell
# 1. Zig core engine tests (layout, fonts, SVG, PNG, inspector — 0 memory leaks)
zig build test --summary all

# 2. KiranaUI reactive, OOP lifecycle, controls, 9 charts, media & full studio suites
$env:KIRANA_STDLIB_DIR = 'D:\PROJECTS\ZIG\ravi\lib'
$env:KIRANA_LIB_DIRS = 'D:\PROJECTS\kiranaLang\kiranaui\bindings\kirana;D:\PROJECTS\kiranaLang\kiranaui\examples\studio_app'
kirana test tests/reactive_test.krn
kirana test tests/lifecycle_test.krn
kirana test tests/controls_test.krn
kirana test tests/charts_test.krn
kirana test tests/media_test.krn
kirana test tests/gallery_headless_test.krn
```

## Compiling Standalone Native `.exe` Desktop Apps (`kirana build`)

With KiranaLang's AOT `RtObject` backend and KiranaUI's automatic shared library loader, compiled native desktop apps run with **zero command-line arguments**:

```powershell
# 1. Build the KiranaUI shared engine library (places kiranaui.dll in zig-out/bin/)
zig build -Doptimize=ReleaseFast

# 2. Compile the modular Studio App directly beside kiranaui.dll
$env:KIRANA_STDLIB_DIR = 'D:\PROJECTS\ZIG\ravi\lib'
$env:KIRANA_LIB_DIRS = 'D:\PROJECTS\kiranaLang\kiranaui\bindings\kirana'
kirana build examples\studio_app\main.krn -o zig-out\bin\studio_app.exe

# 3. Launch native desktop app with ZERO arguments!
.\zig-out\bin\studio_app.exe

# Or run headlessly for automated CI verification
.\zig-out\bin\studio_app.exe --headless
```

## Cross-Language Support (Python, C, Rust, WASM)

Because the entire engine exposes a clean C99 ABI ([kiranaui.h](../include/kiranaui.h)), the exact same library powers other languages:

```bash
# Python zero-dependency ctypes binding
python examples/counter/counter.py

# WebAssembly browser build
zig build wasm
```
