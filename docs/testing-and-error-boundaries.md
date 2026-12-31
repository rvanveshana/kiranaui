# Testing, Error Boundaries & Lifecycle Guards

Desktop applications are historically difficult to test in headless CI environments. KiranaUI eliminates flaky pixel-coordinate scripts and virtual display servers (`Xvfb`) by building a **headless software compositor**, **semantic JSON layout inspector**, **PNG snapshot encoder**, and **Playwright/Qt-Test style `TestDriver`** directly into the core engine — running full multi-page UI scenarios in **under 5 milliseconds** in pure **KiranaLang**.

In addition, KiranaUI provides production **global error boundaries** (`app.on_error()`) and **unsaved-changes close interceptors** (`app.on_close_request()` / `app.force_close()`).

---

## Headless CI Testing with `TestDriver` (`kiranaui.testing`)

`TestDriver` operates directly on any mounted `App` without ever calling `app.run()` or opening a native OS window. Assign stable `test_id` attributes to interactive widgets via `.test_id("...")`, then drive clicks, typing, scrolling, and assertions deterministically.

### `TestDriver` Complete API Reference

| Method | Signature | Returns | Description |
| :--- | :--- | :--- | :--- |
| `render` | `d.render()` | `TestDriver` | Executes layout and renders the UI tree into the offscreen RGBA framebuffer. |
| `find` | `d.find(tid: str)` | `Node` | Runs layout and returns the mounted `Node` with `test_id == tid` (raises if missing). |
| `click` | `d.click(tid: str)` | `TestDriver` | Locates `tid`, dispatches pointer down + up at its computed center, drains callbacks, and re-layouts. |
| `type_codes` | `d.type_codes(tid: str, codes)` | `TestDriver` | Clicks/focuses `tid` and dispatches each integer Unicode codepoint in `codes` (e.g. `[65, 66]` for `"AB"`). |
| `press_enter` | `d.press_enter()` | `TestDriver` | Dispatches `KEY_ENTER` (code `7`) to the currently focused input/control and re-layouts. |
| `get_text` | `d.get_text(tid: str)` | `str` | Reads the current rendered UTF-8 text of widget `tid`. |
| `get_value` | `d.get_value(tid: str)` | `int` | Reads the current integer state of a checkbox, toggle, radio, slider, or progress node. |
| `assert_text` | `d.assert_text(tid: str, expected: str)` | `TestDriver` | Raises an assertion error if `get_text(tid) != expected`. |
| `assert_value` | `d.assert_value(tid: str, expected: int)` | `TestDriver` | Raises an assertion error if `get_value(tid) != expected`. |
| `assert_no_clipping` | `d.assert_no_clipping()` | `TestDriver` | Inspects the semantic layout tree and fails if **any** visible node has `"clipped_viewport": true`. |
| `dump_tree` | `d.dump_tree()` | `dict` | Returns the decoded semantic UI tree (IDs, kinds, `test_id`s, computed `x/y/w/h`, text, clipping flags). |
| `dump_tree_raw` | `d.dump_tree_raw()` | `str` | Returns the raw JSON string from `app.dump_tree_json()`. |
| `screenshot` | `d.screenshot(path: str)` | `TestDriver` | Encodes and writes the offscreen framebuffer directly to a crisp `.png` file on disk. |

### Low-Level Synthetic Event Helpers on `App`

For advanced gestures (mouse wheel scrolling, special keys, right-click menus, or custom drag coordinates), combine `TestDriver` with direct `App` dispatch methods:

- `app.dispatch_pointer(x, y, action)` (`POINTER_MOVE=0`, `POINTER_DOWN=1`, `POINTER_UP=2`)
- `app.dispatch_wheel(x, y, delta)` (negative `delta` scrolls down, positive scrolls up)
- `app.dispatch_key(codepoint)` & `app.dispatch_special_key(key_code)` (`KEY_LEFT=1`, `KEY_RIGHT=2`, `KEY_HOME=3`, `KEY_END=4`, `KEY_DELETE=5`, `KEY_TAB=6`, `KEY_ENTER=7`, `KEY_ESCAPE=8`, `KEY_BACKSPACE=9`)
- `app.live_node_count()` — assert constant node budgets across `PageRouter` switches to catch memory leaks in CI!

### Full Headless CI Test Suite Example

```kirana
# kirana: language=en
from kirana.testing import TestSuite, assert_eq, assert_true
from kiranaui import App
from kiranaui.testing import TestDriver
from kiranaui.components import Column, Row, Input, Button, Text, Toggle

def mount_form(app):
    name = app.signal("Aarav")
    enabled = app.signal(true)
    submitted = app.signal("")

    ui = Column(app, [
        Input(app, name, "Name...", lambda txt: submitted.set(txt)).test_id("inp-name"),
        Toggle(app, enabled, "Active").test_id("tog-active"),
        Button(app, "Save", lambda: submitted.set(f"Saved:{name.get()}"), "primary").test_id("btn-save"),
        Text(app, submitted).test_id("lbl-status")
    ], "padding: 20px; gap: 10px; background: var(--bg);")
    app.mount(ui)
    return [name, enabled, submitted]

def test_form_interactions_and_snapshot():
    with App("Form QA", 800, 500, "dark") as app:
        state = mount_form(app)
        d = TestDriver(app)

        # 1. Verify zero layout clipping
        d.render().assert_no_clipping()

        # 2. Type Unicode codepoints ('!', code 33) and press Enter
        d.type_codes("inp-name", [33]).press_enter()
        d.assert_text("lbl-status", "Aarav!")

        # 3. Exercise native clipboard actions on the Input node
        inp = d.find("inp-name")
        inp.select_all().copy().clear_text()
        assert_eq(inp.get_text(), "")
        inp.paste()
        d.assert_text("inp-name", "Aarav!")

        # 4. Toggle boolean control & assert numeric value (1 -> 0)
        d.assert_value("tog-active", 1)
        d.click("tog-active")
        d.assert_value("tog-active", 0)

        # 5. Click Save button & inspect decoded semantic tree
        d.click("btn-save")
        d.assert_text("lbl-status", "Saved:Aarav!")
        tree = d.dump_tree()
        assert_true(tree is not none)

        # 6. Capture deterministic visual regression PNG in CI
        d.screenshot("zig-out/form_qa.png")

suite = TestSuite("Form Headless QA")
suite.test("Interactions, clipboard, layout bounds & PNG capture", test_form_interactions_and_snapshot)
suite.finish()
```

### Verifying Zero Leaks Across `PageRouter` Navigation

```kirana
d.render()
base_nodes = app.live_node_count()

d.click("nav-charts")
d.render().assert_no_clipping()
d.click("nav-inputs")
d.render().assert_no_clipping()
d.click("nav-dashboard")
d.render()

# Native Zig node count returns to baseline because PageRouter recycles unmounted subtrees
assert_true(app.live_node_count() <= base_nodes + 6)
```

### Running Built-In Test Suites

```powershell
# 1. Native Zig engine unit tests (layout, CSS, fonts, SVG, PNG, inspector — 0 leaks)
zig build test --summary all

# 2. KiranaLang KiranaUI test suites
$env:KIRANA_LIB_DIRS = "$PWD\lib;$PWD\examples\studio_app"
kirana test tests/reactive_test.krn
kirana test tests/lifecycle_test.krn
kirana test tests/controls_test.krn
kirana test tests/charts_test.krn
kirana test tests/media_test.krn
kirana test tests/gallery_headless_test.krn
```

---

## Global Error Boundaries (`app.on_error()`)

Unhandled exceptions inside button clicks, keyboard shortcuts, `on_tick` animations, or reactive `Effect`s should never silently freeze or crash a desktop application. Register a global error boundary with **`app.on_error(handler)`**:

```kirana
app.on_error(handler)   # handler(err_txt: str) -> any
```

`app.on_error()` wires your handler simultaneously into:
1. **`app.registry`** — every FFI UI callback (`on_click`, `on_change`, `on_submit`, `on_hover`, `on_context_menu`, `on_global_key`).
2. **`app.reactive`** — every reactive `Effect` and `Computed` execution inside `ReactiveRoot`.
3. **`app.run()` event loop** — both callback dispatch batches and every registered `on_tick()` hook.

### Production Error Boundary Pattern (Toast + Diagnostic Log)

```kirana
from kiranaui import App
from kiranaui.components import Column, Button, Toast, Alert, Show

with App("Resilient Studio", 960, 640, "dark") as app:
    last_error = app.signal("")

    def handle_runtime_error(err_txt: str):
        print(f"[ERROR BOUNDARY] {err_txt}")
        last_error.set(f"Recovered from error: {err_txt}")

    app.on_error(handle_runtime_error)

    def risky_operation():
        raise "Remote sync endpoint unreachable"

    ui = Column(app, [
        Show(app, lambda: last_error.get() != "", lambda: Alert(app, "Action Failed", last_error.get(), "danger")),
        Button(app, "Trigger Recoverable Error", risky_operation, "danger"),
        Toast(app, last_error, "danger", "err-toast")
    ], "padding: 24px; gap: 14px; background: var(--bg);")

    app.mount(ui)
    app.run()
```

---

## Graceful Shutdown & Unsaved-Changes Guards (`on_close_request()` & `force_close()`)

Desktop editors and studio tools must guard against accidental data loss when a user clicks the window close button (`X`), presses `Alt+F4`, or selects **File -> Exit**.

Register an interceptor with **`app.on_close_request(handler)`**:
- Intercepts **both** OS close signals (`WM_CLOSE` / window caption close) and programmatic `app.close_window()` calls.
- When the window is safe to close (or after the user confirms), call **`app.force_close()`** to bypass the interceptor and exit cleanly.

```kirana
from kiranaui import App
from kiranaui.components import Column, WindowHeader, TextArea, ConfirmDialog, Button, Row

with App("Document Editor", 960, 640, "dark") as app:
    doc_text = app.signal("Draft release notes...")
    saved_text = app.signal("Draft release notes...")
    has_unsaved = app.computed(lambda: doc_text.get() != saved_text.get())
    confirm_exit = app.signal(false)

    def on_window_close():
        if has_unsaved.get():
            confirm_exit.set(true)
        else:
            app.force_close()

    # Guards both OS Alt+F4 / X button AND WindowHeader close button!
    app.on_close_request(on_window_close)

    exit_modal = ConfirmDialog(
        app,
        confirm_exit,
        "Unsaved Changes",
        "You have unsaved edits. Discard changes and exit?",
        lambda: app.force_close(),
        "Discard & Exit",
        "Keep Editing",
        true,
        false
    )

    ui = Column(app, [
        WindowHeader(app, "Document Editor"),
        Column(app, [
            TextArea(app, doc_text, "Write here...", "flex: 1;"),
            Row(app, [
                Button(app, "Save", lambda: saved_text.set(doc_text.get()), "primary", "", "check"),
                Button(app, "Exit", lambda: app.close_window(), "outline")
            ], "gap: 10px;")
        ], "flex: 1; padding: 18px; gap: 12px;"),
        exit_modal
    ], "width: 100%; height: 100%; background: var(--bg);")

    app.mount(ui)
    app.run()
```

---

## Next Steps

- **[Use Cases & Advantages](use-cases-and-advantages.md)** — Compare KiranaUI against Electron, Tauri, Qt, and Flutter Desktop across RAM, binary size, idle CPU, and polyglot C-ABI reuse.
- **[Getting Started & Architecture](getting-started-and-architecture.md)** — Compile your verified app into a standalone native binary with `kirana build`.
