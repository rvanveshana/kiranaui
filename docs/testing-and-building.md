# Headless Testing, AI-Agent QA & Building Native `.exe` Apps

Desktop UIs are notoriously hard to test. KiranaUI solves this natively with a built-in **headless compositor**, **semantic JSON scene inspector**, **PNG snapshot encoder**, and **Playwright/Qt-Test style `TestDriver`**.

## Headless `TestDriver` (`kiranaui.testing`)

Tests run in milliseconds without opening any OS window — ideal for CI pipelines and AI-agent visual verification:

```kirana
from kiranaui import App
from kiranaui.testing import TestDriver
from gallery_sections import mount_gallery

with App("zig-out/bin/kiranaui.dll", "QA", 1120, 740, "dark") as app:
    st = mount_gallery(app)
    d = TestDriver(app)

    # Render headlessly & verify zero non-scrollable viewport clipping
    d.render().assert_no_clipping()

    # Click controls by test_id, type keycodes, assert reactive text/values
    d.click("nav-inputs")
    d.type_codes("input-fullname", [33])
    d.assert_text("inputs-echo", "Live greeting: Hello, Aarav Rao! (architect, team of 6)")

    # Dump structured semantic scene tree JSON (rects, text, focus, hover, clipping)
    tree = d.dump_tree()

    # Save crisp PNG screenshot directly from the software framebuffer
    d.screenshot("zig-out/qa_snapshot.png")
```

### Running All Built-In Test Suites

```powershell
# 1. Zig core engine tests (layout, fonts, SVG, PNG, inspector — 0 memory leaks)
zig build test --summary all

# 2. KiranaUI reactive, OOP lifecycle, controls, interactive charts, media & full gallery suites
$env:KIRANA_STDLIB_DIR = 'D:\PROJECTS\ZIG\ravi\lib'
$env:KIRANA_LIB_DIRS = 'D:\PROJECTS\kiranaLang\kiranaui\bindings\kirana;D:\PROJECTS\kiranaLang\kiranaui\examples'
kirana test tests/reactive_test.krn
kirana test tests/lifecycle_test.krn
kirana test tests/controls_test.krn
kirana test tests/charts_test.krn
kirana test tests/media_test.krn
kirana test tests/gallery_headless_test.krn
```

## Compiling Standalone Native `.exe` Desktop Apps (`kirana build`)

With KiranaLang's AOT `RtObject` backend, any KiranaUI application compiles directly into a fast native executable:

```powershell
# 1. Build the KiranaUI shared engine library
zig build -Doptimize=ReleaseFast

# 2. Compile your KiranaUI app to a standalone native Windows executable (~1.4 MB)
$env:KIRANA_STDLIB_DIR = 'D:\PROJECTS\ZIG\ravi\lib'
$env:KIRANA_LIB_DIRS = 'D:\PROJECTS\kiranaLang\kiranaui\bindings\kirana;D:\PROJECTS\kiranaLang\kiranaui\examples'
kirana build examples\widget_gallery.krn -o zig-out\widget_gallery.exe

# 3. Launch native desktop app (keep kiranaui.dll next to the .exe or pass its path)
.\zig-out\widget_gallery.exe zig-out\bin\kiranaui.dll

# Or run headlessly for smoke verification
.\zig-out\widget_gallery.exe zig-out\bin\kiranaui.dll --headless
```

## Cross-Language Support (Python, C, Rust, WASM)

Because the entire engine exposes a clean C99 ABI ([kiranaui.h](../include/kiranaui.h)), the exact same DLL powers other languages:

```bash
# Python zero-dependency ctypes binding
python examples/counter.py

# WebAssembly browser build
zig build wasm
```
