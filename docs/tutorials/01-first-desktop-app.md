# Tutorial 1: Build Your First Desktop App

> **Brand new to desktop UI frameworks?** Start with [Tutorial 0: Start From Zero](00-start-from-zero.md) for a visual introduction to UI trees, Flexbox, Grid, Signals, and Events before scaffolding a multi-file project.

Scaffold a native KiranaUI desktop project with the CLI, wire up a reactive counter and settings form with Signals, and run it natively or headlessly.

![Reactive Counter and Settings Preview](../assets/ui_beginner_counter.png)

By the end of this walkthrough you will have a runnable desktop application with reactive state, live input controls, and a headless verification pass — with zero WebView, browser bundle, or external widget runtime.

## Prerequisites

- **KiranaLang CLI (`kirana`)** on your `PATH`.
- **KiranaUI native shared library** built from source (`zig build -Doptimize=ReleaseSafe`) or discoverable via `KIRANAUI_LIB` / `kirana.ffi.open("kiranaui")`.

Verify your environment from the KiranaUI repository root:

```powershell
zig build -Doptimize=ReleaseSafe
kirana test
```

Expected output ends with all test suites passing and zero leaks:

```text
All 8 test suites passed.
```

## Step 1: Scaffold the Project

KiranaUI ships a pure-Kirana project scaffolder in `cli/main.krn`. Generate a Tier 2 modular desktop project called `pulse_notes`:

```powershell
kirana run cli/main.krn -- new pulse_notes --template app --dir ./sandbox
```

Expected output:

```text
Created KiranaUI project (app): ./sandbox/pulse_notes
```

Inspect the generated directory tree:

```text
pulse_notes/
├── kirana.json
├── .gitignore
├── assets/
├── docs/
├── tests/
└── src/
    ├── main.krn
    ├── config/
    │   └── settings.krn
    ├── models/
    ├── services/
    ├── stores/
    │   └── app_store.krn
    ├── components/
    └── views/
        ├── shell.krn
        └── home_view.krn
```

> **Minimal single-file option:** Pass `--template minimal` if you want a single `main.krn` and `kirana.json` without subdirectories.

## Step 2: Build a Reactive Counter & Settings Form

Replace `src/views/home_view.krn` (or save as a standalone `main.krn`) with a working counter and preferences form that binds `Signal` and `Computed` values directly to native KiranaUI widgets:

```kirana
# kirana: language=en
from kirana.sys import argv
from kiranaui import App
from kiranaui.components import (
    Column, Row, Card, Heading, Text, Badge, Button,
    Input, Toggle, Slider, Divider
)

def build_app_ui(app):
    # Fine-grained reactive state
    clicks = app.signal(0)
    user_name = app.signal("Aarav Rao")
    dark_mode = app.signal(true)
    refresh_hz = app.signal(60)

    # Derived values recompute automatically when inputs change
    greeting = app.computed(lambda: f"Hello, {user_name.get()} — {clicks.get()} clicks")
    mode_label = app.computed(lambda: "Dark" if dark_mode.get() else "Light")

    # Apply theme whenever dark_mode flips
    app.effect(lambda: app.set_theme("dark" if dark_mode.get() else "light"))

    counter_card = Card(app, [
        Row(app, [
            Heading(app, "Reactive Counter", 18, "flex: 1;"),
            Badge(app, lambda: f"v{app.version()}", "info")
        ], "gap: 10px;"),
        Text(app, greeting, "font-size: 15px; color: var(--text-muted);").test_id("greeting-text"),
        Row(app, [
            Button(app, "Increment", lambda: clicks.update(lambda n: n + 1), "primary", "", "plus").test_id("btn-inc"),
            Button(app, "Decrement", lambda: clicks.update(lambda n: n - 1), "secondary", "", "minus").test_id("btn-dec"),
            Button(app, "Reset", lambda: clicks.set(0), "outline").test_id("btn-reset")
        ], "gap: 10px;")
    ], "width: 520px; padding: 20px;")

    settings_card = Card(app, [
        Row(app, [
            Heading(app, "Workspace Preferences", 18, "flex: 1;"),
            Badge(app, mode_label, "accent")
        ], "gap: 10px;"),
        Text(app, "Display Name", "font-size: 13px; color: var(--text-muted);"),
        Input(app, user_name, "Enter your name...").test_id("inp-name"),
        Toggle(app, dark_mode, "Enable Dark Theme").test_id("tog-theme"),
        Divider(app, "margin: 4px 0px;"),
        Row(app, [
            Text(app, lambda: f"Target Frame Rate: {refresh_hz.get()} Hz", "flex: 1; font-size: 13px;"),
            Badge(app, lambda: "Hi-FPS" if refresh_hz.get() >= 90 else "Standard", "success")
        ], "gap: 8px;"),
        Slider(app, refresh_hz, 30, 144, "width: 100%;").test_id("sld-hz")
    ], "width: 520px; padding: 20px;")

    return Column(app, [
        counter_card,
        settings_card
    ], "width: 100%; height: 100%; justify-content: center; align-items: center; gap: 16px; background: var(--bg);")

def main():
    headless = false
    for arg in argv():
        if arg == "--headless":
            headless = true

    with App("Pulse Notes", 760, 560, "dark") as app:
        app.mount(build_app_ui(app))
        if headless:
            from kiranaui.testing import TestDriver
            d = TestDriver(app)
            d.render().assert_no_clipping()
            d.click("btn-inc").click("btn-inc")
            d.assert_text("greeting-text", "Hello, Aarav Rao — 2 clicks")
            print("Headless smoke check passed:", d.get_text("greeting-text"))
        else:
            app.run()

main()
```

### What Happens Under the Hood

1. **`with App(...) as app:`** opens the native KiranaUI shared library automatically via `open_kiranaui_library()` (no DLL path argument needed), initializes an isolated `ReactiveRoot`, applies the `"dark"` theme variables, and guarantees cleanup via `app.destroy()` on exit.
2. **Two-way controls (`Input`, `Toggle`, `Slider`)** subscribe an internal `Effect` to keep the native node synced with the signal and wire `on_change` back to `signal.set(...)`. Each control attaches `node.on_dispose(...)` so effects clean up automatically when unmounted.
3. **Zero idle CPU:** When you stop clicking or typing, `app.run()` enters an `INFINITE` OS event wait and wakes immediately on the next mouse or keyboard event.

## Step 3: Run Interactively and Headlessly

Run the interactive desktop window:

```powershell
kirana run sandbox/pulse_notes/src/main.krn
```

Click **Increment**, edit the **Display Name** field (with full mouse drag selection and `Ctrl+A`/`C`/`X`/`V` clipboard support), drag the slider, and flip the **Enable Dark Theme** toggle. Every themed surface updates immediately without rebuilding the node tree.

Now verify the exact same app headlessly without opening a window:

```powershell
kirana run sandbox/pulse_notes/src/main.krn -- --headless
```

Expected output:

```text
Headless smoke check passed: Hello, Aarav Rao — 2 clicks
```

## Step 4: Compile a Standalone Native Executable

Compile your app into a native executable beside `kiranaui.dll` (or `libkiranaui.so` / `libkiranaui.dylib`):

```powershell
kirana build sandbox/pulse_notes/src/main.krn -o zig-out/bin/pulse_notes.exe
.\zig-out\bin\pulse_notes.exe
```

## Next Steps

- Continue to [Tutorial 2: Build an Interactive Multi-Tab Dashboard](02-interactive-dashboard.md) to add `WindowHeader`, `Sidebar`, lazy `PageRouter`, charts, and live theme switching.
- Learn more about Signals, `batch()`, and `Element` lifecycles in [Manage Reactive State](../how-to/manage-reactive-state.md).
- Explore all scaffolding templates and schematic generators in [Scaffold and Ship Native Binaries](../how-to/scaffold-and-ship-binaries.md).
