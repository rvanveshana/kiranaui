# How to Test UI Headlessly and Guard Runtime Errors

Run deterministic UI tests in CI with `TestDriver`, verify zero layout clipping and node-count leak budgets, capture PNG snapshots, and wire production `on_error()` boundaries.

KiranaUI's software compositor renders offscreen without opening an OS window or needing `Xvfb`. Every scenario runs in milliseconds directly inside `kirana test`.

## Write a Headless UI Test with `TestDriver`

Assign stable `test_id` attributes to interactive nodes via `.test_id("...")`, mount your UI without calling `app.run()`, and drive it through `TestDriver(app)` (`kiranaui.testing`):

```kirana
# kirana: language=en
from kirana.testing import TestSuite, assert_eq, assert_true
from kiranaui import App
from kiranaui.testing import TestDriver
from kiranaui.components import Column, Input, Toggle, Button, Text

def test_settings_form():
    with App("Form QA", 800, 500, "dark") as app:
        name = app.signal("Aarav")
        enabled = app.signal(true)
        saved = app.signal("")

        ui = Column(app, [
            Input(app, name, "Name...", lambda txt: saved.set(txt)).test_id("inp-name"),
            Toggle(app, enabled, "Notifications").test_id("tog-notify"),
            Button(app, "Save", lambda: saved.set(f"Saved:{name.get()}"), "primary").test_id("btn-save"),
            Text(app, saved).test_id("lbl-status")
        ], "padding: 20px; gap: 10px; background: var(--bg);")
        app.mount(ui)

        d = TestDriver(app)

        # 1. Render offscreen and verify zero viewport overflow/clipping
        d.render().assert_no_clipping()

        # 2. Type Unicode codepoint '!' (33) and press Enter
        d.type_codes("inp-name", [33]).press_enter()
        d.assert_text("lbl-status", "Aarav!")

        # 3. Verify native clipboard actions
        inp = d.find("inp-name")
        inp.select_all().copy().clear_text()
        assert_eq(inp.get_text(), "")
        inp.paste()
        d.assert_text("inp-name", "Aarav!")

        # 4. Toggle boolean widget (1 -> 0) and click Save
        d.assert_value("tog-notify", 1)
        d.click("tog-notify")
        d.assert_value("tog-notify", 0)
        d.click("btn-save")
        d.assert_text("lbl-status", "Saved:Aarav!")

        # 5. Inspect decoded semantic layout tree and save PNG snapshot
        tree = d.dump_tree()
        assert_true(tree is not none)
        d.screenshot("zig-out/settings_qa.png")

suite = TestSuite("Settings Headless QA")
suite.test("Form interactions, clipboard, bounds & PNG snapshot", test_settings_form)
suite.finish()
```

## Assert Zero Node Leaks Across Navigation and Virtual Scrolling

Check `app.live_node_count()` before and after navigating across `PageRouter` screens or scrolling a `VirtualGrid` to catch leaked subtrees in CI:

```kirana
d.render()
baseline = app.live_node_count()

d.click("nav-charts")
d.render().assert_no_clipping()
d.click("nav-inputs")
d.render().assert_no_clipping()
d.click("nav-dashboard")
d.render()

assert_true(app.live_node_count() <= baseline + 6)
```

## Dispatch Low-Level Pointer, Wheel, and Special Key Events

When testing hover charts, drag gestures, scroll containers, or global shortcuts, combine `TestDriver` with `App`'s synthetic event methods:

```kirana
from kiranaui import POINTER_MOVE, POINTER_DOWN, POINTER_UP, KEY_ESCAPE, KEY_BACKSPACE

# Move pointer over a chart canvas to trigger hover crosshairs
canvas = d.find("line-chart-canvas")
app.dispatch_pointer(canvas.x() + canvas.w() // 2, canvas.y() + canvas.h() // 2, POINTER_MOVE)

# Scroll a ScrollView or VirtualGrid down
app.dispatch_wheel(300, 300, -120)

# Send Escape or Backspace to the focused node / ShortcutManager
app.dispatch_special_key(KEY_ESCAPE)
app.dispatch_special_key(KEY_BACKSPACE)
```

## Inspect Semantic Scene Dumps for Debugging

When `assert_no_clipping()` fails or a click misses an overlapping node, print `d.dump_tree_raw()` (backed by `src/testing/inspector.zig`). Every node includes its `id`, `kind`, `test_id`, computed `x`/`y`/`w`/`h`, `text`, and `clipped_viewport` boolean so you can pinpoint the exact overflowing container without guessing coordinates.

## Wire Global Error Boundaries (`app.on_error()`)

Register `app.on_error(handler)` once during startup to capture unhandled exceptions across:
1. FFI event callbacks (`on_click`, `on_change`, `on_submit`, `on_hover`, `on_context_menu`, `on_global_key`).
2. Reactive `Effect` and `Computed` runs inside `ReactiveRoot`.
3. `app.on_tick()` hooks executed inside `app.run()`.

```kirana
last_err = app.signal("")

def on_runtime_error(err_txt: str):
    print(f"[ERROR BOUNDARY] {err_txt}")
    last_err.set(f"Action failed: {err_txt}")

app.on_error(on_runtime_error)
```

Without an error handler, exceptions are logged to stdout (`[KiranaUI] unhandled error: ...` or `[KiranaUI] unhandled reactive error: ...`) rather than silently ignored, keeping the event loop alive.

## Run Full CI Verification Commands

```powershell
# Native Zig engine tests (layout, CSS, UTF-8 editing, fonts, SVG, PNG, inspector)
zig build test --summary all

# All KiranaLang headless UI, reactive, chart, media, lifecycle, and scaffolder suites
kirana test

# Verify source size budgets and strict KEP-002 KDoc linting
./tools/check_src_sizes.ps1
kirana run path/to/kiranalint/src/main.krn -- --kdoc --strict lib cli
```

## Related Documentation

- `TestDriver` and `App` synthetic input API details: [Core and Layout Reference](../reference/widgets-core-and-layout.md).
- Unsaved-changes close guards (`on_close_request` / `force_close`): [Build Navigation, Menus, and Overlays](build-navigation-and-overlays.md).
