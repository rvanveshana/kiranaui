# CSS Styling, Theming & Reactive Architecture

KiranaUI lets you style native desktop interfaces using familiar **CSS syntax and CSS variables** directly in **KiranaLang** — with zero browser runtime overhead.

```mermaid
flowchart LR
    Sig["Reactive Signal(val)"] --> Comp["KiranaUI Component Tree"]
    CSS["CSS Inline / Theme Vars"] --> Layout["Flexbox & Grid Engine"]
    Comp --> Layout
    Layout --> Paint["Vector SDF + OpenType Text Renderer"]
    Paint --> OS["Cross-OS Window / Headless PNG TestDriver"]
```

## Fine-Grained Reactivity (SolidJS / Angular Signals Model)

Unlike Virtual DOM diffing frameworks, KiranaUI updates **only the exact native node property** that depends on a changed signal:

```kirana
from kiranaui import App
from kiranaui.components import Column, Heading, Button

with App("Counter", 480, 300, "dark") as app:
    count = app.signal(0)
    doubled = app.computed(lambda: count.get() * 2)

    app.mount(Column(app, [
        Heading(app, lambda: "Count: " + str(count.get()) + " (x2 = " + str(doubled.get()) + ")", 20),
        Button(app, "Increment", lambda: count.set(count.get() + 1), "primary")
    ], "padding: 24px; gap: 14px; background: var(--bg);"))
    app.run()
```

## CSS Variables & Custom Themes

Switch built-in themes (`dark`, `light`, `emerald`) at runtime or supply custom design tokens:

```kirana
app.set_theme("light")
```

| CSS Token | Dark Default | Light Default | Usage |
| :--- | :---: | :---: | :--- |
| `--bg` | `#0b0e14` | `#f8fafc` | Main window canvas background |
| `--surface` | `#121722` | `#ffffff` | Cards, panels, sidebar, header |
| `--surface2` | `#1a2233` | `#f1f5f9` | Inputs, hover surfaces, secondary chips |
| `--border` | `#263043` | `#cbd5e1` | Hairline 1px borders and dividers |
| `--text` | `#e6edf3` | `#0f172a` | Primary readable text |
| `--text-muted` | `#8b949e` | `#475569` | Secondary labels and hints |
| `--accent` | `#6366f1` | `#4f46e5` | Primary actions, active tabs, focus rings |

## Global Error Boundaries & Safe Close Hooks

Desktop apps should never crash silently. Attach global handlers directly on `App`:

```kirana
app.on_error(lambda err: toast_msg.set("Error: " + str(err)))
app.on_close_request(lambda: confirm_close_open.set(true))
```

## Headless Automated UI Testing (`TestDriver`)

Test real layouts, clicks, keyboard input, viewport clipping, and capture PNG regressions in CI with zero display server required:

```kirana
from kiranaui import App
from kiranaui.testing import TestDriver

with App("Test", 800, 500, "dark") as app:
    mount_my_app(app)
    drv = TestDriver(app).render()
    drv.click("save-btn")
    drv.assert_text("status-label", "Saved!")
    drv.assert_no_clipping()
    drv.screenshot("test_output.png")
```
