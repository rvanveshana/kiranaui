# Inputs, ColorPicker, and Studio Widgets Reference

Complete reference for all form controls (`kiranaui.inputs`), `ColorPicker` (`kiranaui.color_picker`), and keyboard/studio tools (`kiranaui.studio_widgets`).

Every input control binds bi-directionally to a KiranaUI `Signal` and attaches `on_dispose(...)` cleanup hooks so unmounting leaves zero dangling effects.

## Form Controls (`kiranaui.inputs`, re-exported in `kiranaui.components`)

### `Button`

```kirana
Button(app, label, on_click = none, variant: str = "primary", css: str = "", icon: str = "")
```

| Parameter | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `app` | `App` | *(required)* | Active application instance. |
| `label` | `str` / `Signal` / `Computed` / `fn` | *(required)* | Static or reactive button label. |
| `on_click` | `() -> any` / `none` | `none` | Zero-argument click callback. |
| `variant` | `str` | `"primary"` | `"primary"`, `"success"`, `"danger"`, `"outline"`, `"ghost"`, or secondary fallback (`"secondary"`). |
| `css` | `str` | `""` | Extra inline CSS merged onto the button node. |
| `icon` | `str` | `""` | Optional built-in icon name (or raw `<svg>`) rendered before the label; switches root container from `NODE_BUTTON` to flex `NODE_BOX`. |

### `Input`

```kirana
Input(app, value_sig, placeholder: str = "", on_submit = none, password: bool = false, css: str = "")
```

| Parameter | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `value_sig` | `Signal` | *(required)* | Two-way string signal synchronized with native text edits. |
| `placeholder` | `str` | `""` | Placeholder displayed when empty. |
| `on_submit` | `(text: str) -> any` / `none` | `none` | Invoked with current text when Enter is pressed. |
| `password` | `bool` | `false` | Masks characters via `n.flags(false, true)` when `true`. |
| `css` | `str` | `""` | Merged over default `height: 38px; padding: 8px 12px; ...`. |

Supports UTF-8 codepoint-safe editing, mouse-drag and `Shift+Arrows` selection, clipboard shortcuts (`Ctrl+A`/`C`/`X`/`V`), and `Node` methods `.cut()`, `.copy()`, `.paste()`, `.select_all()`, `.clear_text()`, `.flags(disabled, password)`.

### `TextArea`

```kirana
TextArea(app, value_sig, placeholder: str = "", css: str = "")
```

Multi-line reactive text editor (`height: 92px; white-space: normal;`) supporting the same UTF-8 editing, selection, and clipboard actions as `Input`.

### `NumberInput`

```kirana
NumberInput(app, value_sig, min_val: int = 0, max_val: int = 100, step: int = 1, css: str = "")
```

Renders a `Row` containing a `-` button, reactive center readout, and `+` button. Clicks increment/decrement `int(value_sig.get())` by `step`, clamped inclusively to `[min_val, max_val]`.

### `Checkbox` and `Toggle`

```kirana
Checkbox(app, checked_sig, label: str = "", css: str = "")
Toggle(app, checked_sig, label: str = "", css: str = "")
```

Two-way boolean controls binding `checked_sig` (`true`/`false`) to native integer node values (`1`/`0`).

### `RadioGroup`

```kirana
RadioGroup(app, options, active_sig, direction: str = "column", css: str = "")
```

| Parameter | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `options` | `list[[key, label]]` | *(required)* | List of option key/label pairs. |
| `active_sig` | `Signal` | *(required)* | Signal storing the active option `key`. |
| `direction` | `str` | `"column"` | `"column"` (gap `8px`) or `"row"` (gap `16px`). |
| `css` | `str` | `""` | Extra inline CSS merged onto the outer `Column`/`Row`. |

### `Slider`

```kirana
Slider(app, value_sig, min_val: int = 0, max_val: int = 100, css: str = "")
```

Two-way integer range slider (`height: 26px;`). Sets native bounds via `set_range(min_val, max_val)` and syncs `value_sig` on drag.

### `Select`

```kirana
Select(app, options, value_sig, css: str = "")
```

Collapsible dropdown selector for `options` (`list[[key, label]]`) bound to `value_sig`. Clicking the trigger toggles an inline option menu; clicking an option updates `value_sig` and closes the dropdown.

## `ColorPicker` & Helpers (`kiranaui.color_picker`)

### Helper Functions

- `rgb_to_hex(r: int, g: int, b: int) -> str`: Clamps `r`, `g`, `b` to `0..255` and returns lowercase `"#rrggbb"`.
- `hex_to_rgb(h: str) -> list[int]`: Parses `"#rrggbb"` or `"rrggbb"` into `[r, g, b]`; returns `[99, 102, 241]` if fewer than 6 hex digits remain.

### `ColorPicker(Element)`

```kirana
ColorPicker(app, color_sig, title: str = "Color Picker", on_change = none, css: str = "")
```

| Parameter / Method | Description |
| :--- | :--- |
| `color_sig` | Reactive `Signal` holding the active `#rrggbb` hex color string. |
| `title` | Card heading (default `"Color Picker"`). |
| `on_change` | Optional callback `(hex_col: str)` called on slider drag or preset swatch click. |
| `css` | Extra inline CSS merged onto the outer `Card`. |
| `r`, `g`, `b` | Internal `0..255` integer channel `Signal`s kept synchronized with `color_sig`. |
| `pick_hex(hex_col: str)` | Sets `r`/`g`/`b`, updates `color_sig`, and invokes `on_change`. |
| Built-in `test_id` | Hex text input carries `test_id="color-picker-hex"`. |
| Preset Swatches | 12 built-in swatches in a 12-column `Grid`. |

## Studio Widgets (`kiranaui.studio_widgets`)

### `ShortcutManager`

Global keyboard dispatcher bound to `app.on_global_key()`.

```kirana
ShortcutManager(app)
```

| Method | Signature | Description |
| :--- | :--- | :--- |
| `bind` | `bind(key_name: str, handler) -> self` | Registers a case-insensitive key name to a zero-argument callback. |
| `handle_key` | `handle_key(code: int)` | Translates native key code to normalized name and executes bound handler. |

**Normalized key names:** `"left"`, `"right"`, `"up"`, `"down"`, `"enter"`, `"esc"`, `"backspace"`, `"delete"`, `"space"`, `"ctrl+a"`, `"ctrl+b"`, `"ctrl+k"`, `"ctrl+y"`, `"ctrl+z"`, `"+"`, `"-"`, `"="`, `"\\"`, `"a"`..`"z"`, `"0"`..`"9"`.

### `IconBtn(Element)`

Icon-first studio toolbar button with reactive active state and shared status-bar tooltip signal.

```kirana
IconBtn(
    app,
    icon_svg: str,
    tooltip: str,
    shortcut: str = "",
    on_click = none,
    active_sig = none,
    tooltip_sig = none,
    size: int = 34
)
```

- Displays `tooltip` (or `"{tooltip} [{shortcut}]"` when `shortcut != ""`) into `tooltip_sig` on hover via `show_tip()`.
- Highlights border (`var(--accent)`) and background (`var(--success-soft)`) whenever `active_sig.get()` is `true`.

### `CommandPalette(Element)`

Filterable `Ctrl+K` command launcher with live substring matching (max 6 visible results) and semantic search submission fallback.

```kirana
CommandPalette(app, open_sig, commands: list, on_semantic_search = none)
```

| Parameter / Method | Description |
| :--- | :--- |
| `open_sig` | Boolean `Signal` closed automatically on Esc, command execution, or search submit. |
| `commands` | List of command dicts: `{"label": str, "shortcut": str, "action": () -> any}`. |
| `on_semantic_search` | Optional callback `(query: str)` called on Enter when the trimmed query is non-empty. |
| `query` | Internal `Signal` holding the search input text. |
| `render_results()` | Clears and destroys old result rows (`clear_destroy()`) and mounts up to 6 matches. |
| `exec_cmd(action)` | Sets `open_sig` to `false` and invokes `action()`. |

### `HistogramView(Element)`

Live 64-bin RGB + luminance vector histogram rendered on `NODE_CANVAS`.

```kirana
HistogramView(app, width: int = 240, height: int = 84)
```

| Method | Signature | Description |
| :--- | :--- | :--- |
| `update_bins` | `update_bins(hist_i32_buf) -> self` | Reads a 1024-entry `i32` buffer (256 bins each for R `0..255`, G `256..511`, B `512..767`, Luma `768..1023`), aggregates into 64 bars, and redraws the canvas. |
