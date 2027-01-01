# How to Build Forms and Input Controls

Wire two-way reactive forms using `Input`, `TextArea`, `NumberInput`, `Checkbox`, `Toggle`, `RadioGroup`, `Slider`, `Select`, `ColorPicker`, clipboard context menus, and live validation.

All form widgets live in `kiranaui.inputs` and `kiranaui.color_picker` (and are re-exported from `kiranaui.components`). Every control binds a `Signal` bi-directionally and automatically disposes its internal effect when unmounted.

![KiranaUI Inputs, Multi-Line Text Selection, Buttons, Toggles & Sliders](assets/ui_inputs_controls.jpg)

## Combine All Standard Form Controls

```kirana
from kiranaui.components import (
    Column, Row, Card, Heading, Text, Button, Badge,
    Input, TextArea, NumberInput, Checkbox, Toggle,
    RadioGroup, Slider, Select, ColorPicker
)

def build_profile_form(app):
    full_name = app.signal("Aarav Rao")
    api_token = app.signal("krn_live_2026")
    notes = app.signal("Multi-line editor with UTF-8 selection and clipboard shortcuts.")
    team_size = app.signal(6)
    accept_terms = app.signal(true)
    auto_save = app.signal(true)
    target = app.signal("desktop")
    quality = app.signal(88)
    role = app.signal("architect")
    accent = app.signal("#6366f1")

    return Card(app, [
        Heading(app, "Project Configuration", 18),
        Input(app, full_name, "Full name...", lambda txt: print("Submitted:", txt)).test_id("inp-name"),
        Input(app, api_token, "API secret...", none, true).test_id("inp-secret"),
        TextArea(app, notes, "Project notes...", "height: 100px;").test_id("txt-notes"),
        Row(app, [
            Text(app, "Team Size:", "width: 110px;"),
            NumberInput(app, team_size, 1, 50, 1)
        ], "gap: 10px;"),
        Checkbox(app, accept_terms, "Send anonymous crash diagnostics"),
        Toggle(app, auto_save, "Enable automatic workspace save"),
        RadioGroup(app, [
            ("desktop", "Desktop Native"),
            ("wasm", "WebAssembly"),
            ("cli", "Headless CLI")
        ], target, "row"),
        Row(app, [
            Text(app, lambda: f"Export Quality: {quality.get()}%", "width: 155px;"),
            Slider(app, quality, 50, 100, "flex: 1;")
        ], "gap: 10px;"),
        Select(app, [
            ("architect", "Principal Architect"),
            ("engineer", "Systems Engineer"),
            ("designer", "Product Designer")
        ], role, "width: 260px;"),
        ColorPicker(app, accent, "Workspace Accent", lambda hex_c: app.set_var("--accent", hex_c))
    ], "gap: 12px; width: 560px;")
```

## Implement Derived Form Validation and Submission

Derive validation errors with `app.computed(...)` so error messages and submission readiness update on every keystroke without imperative DOM queries:

```kirana
from kiranaui.components import Column, Row, Input, Button, Text, Alert, Show

email = app.signal("")
password = app.signal("")
submitted_msg = app.signal("")

email_err = app.computed(lambda: "" if email.get().find("@") >= 1 else "Enter a valid email address.")
pass_err = app.computed(lambda: "" if password.get().length() >= 8 else "Password must be at least 8 characters.")
can_submit = app.computed(lambda: email_err.get() == "" and pass_err.get() == "")

def submit_form():
    if not can_submit.get():
        submitted_msg.set("Fix validation errors before submitting.")
        return
    submitted_msg.set(f"Account verified for {email.get()}")

form = Column(app, [
    Input(app, email, "you@company.com").test_id("inp-email"),
    Show(app, lambda: email_err.get() != "", lambda: Text(app, email_err, "font-size: 12px; color: var(--danger);")),
    Input(app, password, "Minimum 8 characters...", lambda _: submit_form(), true).test_id("inp-pass"),
    Show(app, lambda: pass_err.get() != "", lambda: Text(app, pass_err, "font-size: 12px; color: var(--danger);")),
    Row(app, [
        Button(app, "Create Account", submit_form, "primary", "", "check").test_id("btn-submit")
    ], "gap: 8px;"),
    Show(app, lambda: submitted_msg.get() != "", lambda: Alert(app, "Form Status", submitted_msg.get(), "info"))
], "gap: 10px; width: 420px;")
```

> **Disabling native inputs:** Call `.flags(disabled=true, password=false)` on any `Input` or `TextArea` `Node` to disable user editing while keeping its current text visible.

## Wire Right-Click Cut / Copy / Paste Context Menus

Both `Input` and `TextArea` support native keyboard shortcuts (`Ctrl+A`, `Ctrl+C`, `Ctrl+X`, `Ctrl+V`), mouse-drag selection, `Shift+Arrows`, and UTF-8 codepoint-safe editing (safe for Kannada/Indic scripts and emoji). To also provide a desktop right-click menu, track the active field and call the built-in `Node` text actions (`.cut()`, `.copy()`, `.paste()`, `.select_all()`, `.clear_text()`):

```kirana
from kiranaui.components import Input, TextArea, ContextMenu

active_field = [none]

def run_text_cmd(cmd: str):
    node = active_field[0]
    if node is none:
        return
    if cmd == "cut":
        node.cut()
    elif cmd == "copy":
        node.copy()
    elif cmd == "paste":
        node.paste()
    elif cmd == "select_all":
        node.select_all()
    elif cmd == "clear":
        node.clear_text()

text_menu = ContextMenu(app, [
    {"label": "Cut", "shortcut": "Ctrl+X", "on_click": lambda: run_text_cmd("cut")},
    {"label": "Copy", "shortcut": "Ctrl+C", "on_click": lambda: run_text_cmd("copy")},
    {"label": "Paste", "shortcut": "Ctrl+V", "on_click": lambda: run_text_cmd("paste")},
    {"sep": true},
    {"label": "Select All", "shortcut": "Ctrl+A", "on_click": lambda: run_text_cmd("select_all")},
    {"label": "Clear", "on_click": lambda: run_text_cmd("clear")}
], "text-ctx")

def attach_text_menu(field_node):
    field_node.on_context_menu(lambda ev, nid: (
        active_field.__setitem__(0, field_node),
        text_menu.open_at(app.pointer_x(), app.pointer_y())
    ))
    return field_node

name_in = attach_text_menu(Input(app, full_name, "Full name..."))
notes_in = attach_text_menu(TextArea(app, notes, "Notes..."))
# Mount `text_menu` as a top-level child of your root Column.
```

## Pick Native OS Files and Folders

For path fields inside settings forms, pair an `Input` with `app.pick_file()` or `app.pick_folder()`:

```kirana
export_dir = app.signal("")

def browse_folder():
    chosen = app.pick_folder("Choose Export Directory")
    if chosen != "":
        export_dir.set(chosen)

Row(app, [
    Input(app, export_dir, "Select output folder...", none, false, "flex: 1;"),
    Button(app, "Browse", browse_folder, "secondary", "", "folder")
], "gap: 8px;")
```

## Related Documentation

- Complete prop tables for all form and studio controls: [Inputs and Studio Widgets Reference](../reference/widgets-inputs-and-studio.md).
- Headless typing (`type_codes`), clipboard, and submit testing: [Test UI Headlessly](test-ui-headlessly.md).
