# Widget Showcase & Props Reference

Every widget in **KiranaUI** is rendered natively in **KiranaLang** through the pure-Zig Flexbox/Grid/SDF compositor — with smooth hover/active/focus transitions, automatic native OS cursors (`.hand`, `.ibeam`, `.size_we`), reactive `Signal` binding, and zero WebView overhead.

All widgets listed below can be imported individually from their modules (`kiranaui.inputs`, `kiranaui.feedback`, `kiranaui.menus`, `kiranaui.color_picker`, `kiranaui.dialogs`, `kiranaui.table`) or together from the single convenience facade **`kiranaui.components`**.

---

## Studio Dashboard Showcase (Dark & Light Themes)

![KiranaUI Studio Analytics Dashboard — Dark Theme](assets/ui_dashboard_dark.jpg)

![KiranaUI Studio Analytics Dashboard — Light Theme](assets/ui_dashboard_light.jpg)

---

## Form Controls & Text Editing Showcase

![KiranaUI Inputs, Multi-Line Text Selection, Buttons, Toggles & Sliders](assets/ui_inputs_controls.jpg)

### `Button`

Themed action button supporting reactive labels, 6 visual variants, hover/active states, and optional leading SVG icons.

```kirana
Button(app, label, on_click = none, variant: str = "primary", css: str = "", icon: str = "")
```

| Prop | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `label` | `str` / `Signal` / `Computed` / `fn` | *(required)* | Button text (updates reactively when a signal/getter is passed). |
| `on_click` | `() -> any` / `none` | `none` | Zero-argument click handler. |
| `variant` | `str` | `"primary"` | `"primary"`, `"secondary"`, `"success"`, `"danger"`, `"outline"`, or `"ghost"`. |
| `css` | `str` | `""` | Extra inline CSS overrides. |
| `icon` | `str` | `""` | Optional built-in icon name (or raw `<svg>`) placed before the label. |

### `IconButton`

Square icon-only button inheriting from `Element`.

```kirana
IconButton(app, icon_name: str, on_click = none, size: int = 34, icon_size: int = 16, tone: str = "ghost", css: str = "")
```

| Prop | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `icon_name` | `str` | *(required)* | Built-in SVG icon name or raw `<svg>` XML. |
| `on_click` | `() -> any` / `none` | `none` | Zero-argument click callback. |
| `size` | `int` | `34` | Outer square button dimension in pixels. |
| `icon_size` | `int` | `16` | Inner SVG icon size in pixels. |
| `tone` | `str` | `"ghost"` | `"ghost"`, `"secondary"`, or `"primary"`. |
| `css` | `str` | `""` | Extra inline CSS merged onto the button box. |

---

### `Input` & `TextArea` (Text Selection & Clipboard)

Both `Input` (single-line) and `TextArea` (multi-line with `white-space: normal;`) provide full native desktop text editing out of the box:
- UTF-8 codepoint-safe caret movement, hit-testing, backspace, delete, and paste (safe for Kannada, Indic scripts, and emoji surrogate pairs)
- Mouse-drag text selection & `Shift + Left/Right/Home/End` keyboard selection
- Crisp 1.5px proportional caret and selection highlight
- Native clipboard shortcuts (`Ctrl+A`, `Ctrl+C`, `Ctrl+X`, `Ctrl+V`)
- Programmatic node actions for right-click context menus: `.cut()`, `.copy()`, `.paste()`, `.select_all()`, `.clear_text()`

```kirana
Input(app, value_sig, placeholder: str = "", on_submit = none, password: bool = false, css: str = "")
TextArea(app, value_sig, placeholder: str = "", css: str = "")
```

| Widget | Prop | Type | Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `Input` | `value_sig` | `Signal` | *(required)* | Two-way reactive string signal. |
| `Input` | `placeholder` | `str` | `""` | Hint text rendered when empty. |
| `Input` | `on_submit` | `(text: str) -> any` | `none` | Callback invoked when the user presses Enter. |
| `Input` | `password` | `bool` | `false` | Masks typed characters when `true`. |
| `Input` | `css` | `str` | `""` | Extra inline CSS overrides (default `height: 38px;`). |
| `TextArea` | `value_sig` | `Signal` | *(required)* | Two-way reactive multi-line string signal. |
| `TextArea` | `placeholder` | `str` | `""` | Hint text rendered when empty. |
| `TextArea` | `css` | `str` | `""` | Extra inline CSS overrides (default `height: 92px;`). |

```kirana
from kiranaui.components import Column, Row, Input, TextArea, Button, ContextMenu

name = app.signal("Aarav Rao")
secret = app.signal("kirana-2026")
notes = app.signal("Drag with mouse or Shift+Arrows, then right-click for Cut/Copy/Paste.")
active_field = [none]

text_menu = ContextMenu(app, [
    {"label": "Cut", "shortcut": "Ctrl+X", "on_click": lambda: active_field[0].cut()},
    {"label": "Copy", "shortcut": "Ctrl+C", "on_click": lambda: active_field[0].copy()},
    {"label": "Paste", "shortcut": "Ctrl+V", "on_click": lambda: active_field[0].paste()},
    {"sep": true},
    {"label": "Select All", "shortcut": "Ctrl+A", "on_click": lambda: active_field[0].select_all()},
    {"label": "Clear", "on_click": lambda: active_field[0].clear_text()}
])

name_in = Input(app, name, "Full name...", lambda txt: print("Submitted:", txt))
name_in.on_context_menu(lambda ev, nid: (active_field.__setitem__(0, name_in), text_menu.open_at(app.pointer_x(), app.pointer_y())))

pass_in = Input(app, secret, "API secret...", none, true)
bio_area = TextArea(app, notes, "Write bio...", "height: 110px;")
bio_area.on_context_menu(lambda ev, nid: (active_field.__setitem__(0, bio_area), text_menu.open_at(app.pointer_x(), app.pointer_y())))
```

---

### `NumberInput`, `Checkbox`, `Toggle`, `RadioGroup`, `Slider`, and `Select`

```kirana
NumberInput(app, value_sig, min_val: int = 0, max_val: int = 100, step: int = 1, css: str = "")
Checkbox(app, checked_sig, label: str = "", css: str = "")
Toggle(app, checked_sig, label: str = "", css: str = "")
RadioGroup(app, options, active_sig, direction: str = "column", css: str = "")
Slider(app, value_sig, min_val: int = 0, max_val: int = 100, css: str = "")
Select(app, options, value_sig, css: str = "")
```

| Widget | Key Props & Defaults | Notes |
| :--- | :--- | :--- |
| `NumberInput` | `value_sig`, `min_val=0`, `max_val=100`, `step=1`, `css=""` | Clamped `-` / value / `+` numeric stepper row. |
| `Checkbox` | `checked_sig`, `label=""`, `css=""` | Two-way reactive boolean checkbox. |
| `Toggle` | `checked_sig`, `label=""`, `css=""` | Two-way reactive animated toggle switch. |
| `RadioGroup` | `options` (`[[key, label], ...]`), `active_sig`, `direction="column"`, `css=""` | Set `direction="row"` for horizontal layout. |
| `Slider` | `value_sig`, `min_val=0`, `max_val=100`, `css=""` | Two-way horizontal drag slider (auto `.size_we` cursor). |
| `Select` | `options` (`[[key, label], ...]`), `value_sig`, `css=""` | Collapsible dropdown selector showing the matching label. |

```kirana
from kiranaui.components import Column, Row, NumberInput, Checkbox, Toggle, RadioGroup, Slider, Select, Text

team_size = app.signal(6)
telemetry = app.signal(true)
auto_save = app.signal(true)
target = app.signal("desktop")
quality = app.signal(88)
role = app.signal("architect")

controls = Column(app, [
    Row(app, [Text(app, "Team Size:", "width: 110px;"), NumberInput(app, team_size, 1, 50, 1)], "gap: 10px;"),
    Checkbox(app, telemetry, "Send anonymous crash telemetry"),
    Toggle(app, auto_save, "Enable automatic workspace save"),
    RadioGroup(app, [("desktop", "Desktop Native"), ("wasm", "WebAssembly"), ("cli", "Headless CLI")], target, "row"),
    Row(app, [
        Text(app, lambda: f"Export Quality: {quality.get()}%", "width: 150px;"),
        Slider(app, quality, 50, 100, "flex: 1;")
    ], "gap: 10px;"),
    Select(app, [("architect", "Principal Architect"), ("engineer", "Systems Engineer"), ("designer", "Product Designer")], role, "width: 260px;")
], "gap: 12px;")
```

---

## Color Picker & Studio Media Showcase

![KiranaUI Color Picker, SVG Icons & Media Controls](assets/ui_media_color.jpg)

### `ColorPicker`

Interactive RGB + Hex color selector inheriting from `Element` (`kiranaui.color_picker`). Features a live preview swatch, synchronized Red/Green/Blue sliders, editable `#rrggbb` hex input (`test_id="color-picker-hex"`), and 12 curated one-click preset swatches. Also exports `rgb_to_hex(r, g, b)` and `hex_to_rgb(h)` helpers.

```kirana
ColorPicker(app, color_sig, title: str = "Color Picker", on_change = none, css: str = "")
```

| Prop | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `color_sig` | `Signal` | *(required)* | Reactive `#rrggbb` hex string signal. |
| `title` | `str` | `"Color Picker"` | Card header title. |
| `on_change` | `(hex_col: str) -> any` / `none` | `none` | Optional callback fired whenever the selected hex color updates. |
| `css` | `str` | `""` | Extra inline CSS merged onto the outer `Card`. |

```kirana
from kiranaui.components import ColorPicker

accent = app.signal("#6366f1")
picker = ColorPicker(
    app,
    accent,
    "Theme Accent Color",
    lambda hex_col: app.set_var("--accent", hex_col)
)
```

---

## Data Tables, Feedback & Overlays Showcase

![KiranaUI DataTable, Accordions, Badges, Alerts & Feedback Controls](assets/ui_data_overlays.jpg)

### `Spinner`, `Badge`, `Alert`, `Progress`, `Accordion`, and `Tooltip`

```kirana
Spinner(app, size: int = 24, color: str = "#14b8a6", active_sig = none)
Badge(app, content, tone: str = "accent", css: str = "")
Alert(app, title: str, message: str, tone: str = "info", css: str = "")
Progress(app, value_src, max_val: int = 100, css: str = "")
Accordion(app, title: str, body_children, initially_open: bool = false, css: str = "")
Tooltip(app, child, tip_text: str)
```

| Widget | Key Props & Defaults | Notes |
| :--- | :--- | :--- |
| `Spinner` | `size=24`, `color="#14b8a6"`, `active_sig=none` | Pure SDF 8-dot orbital loader (`kiranaui.dialogs`); pauses when `active_sig` is `false` and automatically calls `app.off_tick()` on unmount so idle CPU returns to 0.0%. |
| `Badge` | `content` (static/reactive), `tone="accent"`, `css=""` | Tones: `"accent"`, `"success"`, `"danger"`, `"warning"`, `"info"`, `"muted"`. |
| `Alert` | `title`, `message`, `tone="info"`, `css=""` | Semantic callout box (`"info"`, `"success"`, `"warning"`, `"danger"`) with icon and wrapped body text. |
| `Progress` | `value_src` (int or reactive), `max_val=100`, `css=""` | Smooth horizontal progress bar. |
| `Accordion` | `title`, `body_children`, `initially_open=false`, `css=""` | Collapsible section with automatic `chevron_right` / `chevron_down` toggle. |
| `Tooltip` | `child` (`Node` or `Element`), `tip_text: str` | Displays a floating dark tooltip bubble on hover and hides on click. |

```kirana
from kiranaui.components import Column, Row, Spinner, Badge, Alert, Progress, Accordion, Tooltip, IconButton, Text

loading = app.signal(true)
pct = app.signal(68)

feedback = Column(app, [
    Row(app, [
        Spinner(app, 24, "#14b8a6", loading),
        Badge(app, "Production", "success"),
        Badge(app, lambda: f"{pct.get()}% Synced", "info"),
        Tooltip(app, IconButton(app, "refresh", lambda: pct.set(100), 34, 16, "secondary"), "Force sync workspace")
    ], "gap: 10px;"),
    Progress(app, pct, 100, "width: 100%;"),
    Alert(app, "Native AOT Engine Ready", "Zero WebView overhead with 0.0% idle CPU.", "success"),
    Accordion(app, "Advanced Build Diagnostics", [
        Text(app, "Renderer: Pure Zig SDF + BGRA8 single-buffer compositor.", "font-size: 13px; color: var(--text-muted);"),
        Text(app, "Font Engine: Embedded Noto Sans + OpenType Indic shaper.", "font-size: 13px; color: var(--text-muted);")
    ], true)
], "gap: 12px;")
```

---

### `Table` & `DataTable`

KiranaUI offers both a lightweight static **`Table`** (`kiranaui.feedback`) and a dashboard-grade sortable, filterable **`DataTable`** (`kiranaui.table`) inheriting from `Element`.

```kirana
Table(app, headers, rows, css: str = "")
DataTable(app, headers, rows_src, searchable: bool = true, css: str = "")
```

| Widget | Prop | Type | Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `Table` | `headers` | `list[str]` | *(required)* | Column header labels (determines grid column count). |
| `Table` | `rows` | `list[list]` | *(required)* | Static 2D row matrix rendered with alternating stripes and ellipsis overflow. |
| `DataTable` | `headers` | `list[str]` | *(required)* | Clickable sortable column headers (`test_id="datatable-col-{i}"`). |
| `DataTable` | `rows_src` | `list` / `Signal` / `Computed` | *(required)* | Static or reactive row data; automatically updates when the source signal changes. |
| `DataTable` | `searchable` | `bool` | `true` | Renders a live full-row substring search input (`datatable-search`) and row count badge (`datatable-count`). |
| `DataTable` | `css` | `str` | `""` | Extra inline CSS merged onto the outer wrapper column. |

```kirana
from kiranaui.components import DataTable

services = app.signal([
    ["kiranaui-core", "Zig 0.17", "1.3 ms", "Healthy"],
    ["kirana-aot", "Native EXE", "0.4 ms", "Healthy"],
    ["font-shaper", "OpenType", "0.2 ms", "Healthy"],
    ["test-driver", "Headless CI", "4.1 ms", "Passing"]
])

table = DataTable(app, ["Module", "Target", "Latency", "Status"], services, true)
```

---

## Next Steps

- **[Navigation, Overlays & Dialogs](navigation-overlays-and-dialogs.md)** — `TabBar`, `PageRouter`, `MenuBar`, `ContextMenu`, `ModalDialog`, `ConfirmDialog`, `ProgressDialog`, `Toast`, `CommandPalette`, and `ShortcutManager`.
- **[Charts, Media & Virtualization](charts-media-and-virtualization.md)** — All 9 interactive vector charts, `Image`, `VideoPlayer`, `ImageViewport`, and `VirtualGrid`.
