# Layout, CSS & Theming

KiranaUI ships a built-in, pure-Zig **CSS parser and Flexbox/Grid layout engine** (`src/core/css_parser.zig` & `src/core/layout.zig`). You style native desktop interfaces using the exact CSS vocabulary you already know — `flex-direction`, `grid-template-columns`, `gap`, `padding`, `border-radius`, `box-shadow`, `linear-gradient(...)`, `var(--token)` custom properties, and `:hover` / `:active` / `:focus` pseudo-styles — compiled directly to native vector drawing with **zero browser engine**.

---

## Layout Primitives (`kiranaui.layout` / `kiranaui.components`)

| Component | Constructor Signature | Default CSS Applied |
| :--- | :--- | :--- |
| `Column` | `Column(app, children=none, css="")` | `display: flex; flex-direction: column;` |
| `Row` | `Row(app, children=none, css="")` | `display: flex; flex-direction: row; align-items: center;` |
| `Grid` | `Grid(app, cols: int, children=none, css="")` | `display: grid; grid-template-columns: {cols};` |
| `Card` | `Card(app, children=none, css="")` | Flex column, `gap: 12px; padding: 18px; background: var(--surface); border: 1px solid var(--border); border-radius: 12px;` |
| `ScrollView` | `ScrollView(app, children=none, css="")` | Flex column (`NODE_SCROLL`), `gap: 10px; overflow: scroll;` with mouse wheel & draggable thumb |
| `Sidebar` | `Sidebar(app, children=none, width=220, css="")` | Flex column, `gap: 6px; width: {width}px; padding: 16px 12px; background: var(--surface); border-right: 1px solid var(--border);` |
| `Divider` | `Divider(app, css="")` | `height: 1px; background: var(--border);` |
| `Spacer` | `Spacer(app, size=12)` | Empty box with `width: {size}px; height: {size}px;` |

Layout helpers `merge_css(base, extra)` and `append_children(node, children)` are also exported from `kiranaui.layout` for authoring custom containers.

### Responsive Workspace Layout Example

```kirana
from kiranaui.components import Column, Row, Grid, Card, ScrollView, Sidebar, Divider, Spacer, Heading, Text

workspace = Row(app, [
    Sidebar(app, [
        Heading(app, "Navigation", 13, "color: var(--text-muted);"),
        Divider(app, "margin: 6px 0px;"),
        Text(app, "Overview"),
        Text(app, "Analytics")
    ], 220),
    ScrollView(app, [
        Heading(app, "Dashboard", 22),
        Grid(app, 3, [
            Card(app, [Heading(app, "Revenue", 15), Text(app, "$84,200")]),
            Card(app, [Heading(app, "Latency", 15), Text(app, "1.3 ms")]),
            Card(app, [Heading(app, "Uptime", 15), Text(app, "99.98%")])
        ], "gap: 12px;"),
        Spacer(app, 16),
        Card(app, [
            Heading(app, "Details", 16),
            Text(app, "Scrolls smoothly with wheel or draggable scrollbar.", "color: var(--text-muted); white-space: normal;")
        ])
    ], "flex: 1; padding: 20px;")
], "flex: 1; align-items: stretch; background: var(--bg);")
```

---

## Complete Supported CSS Properties Reference

Every declaration below is parsed natively by `src/core/css_parser.zig`. Pixel lengths accept either `12px` or unitless `12`.

### Display, Positioning & Layering

| Property | Accepted Values | Notes |
| :--- | :--- | :--- |
| `display` | `flex`, `grid`, `block`, `none` | `display: none` removes the node from layout and painting. |
| `position` | `relative`, `absolute`, `fixed` | `absolute` / `fixed` position relative to the window/parent overlay layer. |
| `top`, `right`, `bottom`, `left` | `<px>` | Offsets for `position: absolute` overlays, modals, menus, and toasts. |
| `z-index` | `<int>` | Controls paint & hit-test stacking order (e.g., `100` for modals, `120` for toasts, `950` for `ModalDialog`). |
| `overflow`, `overflow-y` | `visible`, `hidden`, `scroll`, `auto` | Enables clipping or native scrolling on container/scroll nodes. |

### Flexbox & CSS Grid

| Property | Accepted Values | Notes |
| :--- | :--- | :--- |
| `flex-direction` | `row`, `column` | Main layout axis for flex containers. |
| `flex-wrap` | `nowrap`, `wrap` | Wraps children onto multiple rows when exceeding available width. |
| `justify-content` | `start`, `center`, `end` / `flex-end`, `space-between`, `space-around` | Main-axis distribution. |
| `align-items` | `start`, `center`, `end` / `flex-end`, `stretch` | Cross-axis alignment for children. |
| `align-self` | `auto`, `start` / `flex-start`, `center`, `end` / `flex-end`, `stretch` | Per-child cross-axis override. |
| `flex`, `flex-grow` | `<float>` | Flex growth factor (e.g., `flex: 1;` fills remaining space). |
| `flex-shrink` | `<float>` | Flex shrink factor. |
| `grid-template-columns`, `grid-columns` | `<int>` (e.g. `3`) or column tokens (e.g. `1fr 1fr 1fr`) | Equal-width CSS Grid column layout. |
| `gap` | `<px>` | Spacing between flex or grid items. |

### Sizing & Box Model

| Property | Accepted Values | Notes |
| :--- | :--- | :--- |
| `width`, `height` | `<px>` or `<percent>%` | Supports both fixed pixels (`220px`) and parent-relative percentages (`100%`). |
| `min-width`, `min-height` | `<px>` | Minimum layout bounds. |
| `max-width`, `max-height` | `<px>` | Maximum layout bounds. |
| `padding` | `1`, `2`, or `4` `<px>` values | Shorthand (`12px`, `8px 16px`, `4px 8px 4px 12px`), plus `padding-top`/`right`/`bottom`/`left`. |
| `margin` | `1`, `2`, or `4` `<px>` values | Shorthand plus `margin-top`/`right`/`bottom`/`left`. |

### Backgrounds, Borders, Shadows & Opacity

| Property | Accepted Values | Notes |
| :--- | :--- | :--- |
| `background`, `background-color` | `#rgb`, `#rrggbb`, `rgba(...)`, `transparent`, `var(--token)`, `linear-gradient(c1, c2)` | Supports two-stop linear gradients and CSS variables. |
| `color` | Any CSS color or `var(--token)` | Text foreground color and SVG `currentColor` inheritance. |
| `accent-color` | Any CSS color or `var(--token)` | Accent tint for native controls (sliders, checkboxes, toggles). |
| `placeholder-color` | Any CSS color or `var(--token)` | Placeholder text color on `Input` and `TextArea`. |
| `border` | `<width>px solid <color>` | Shorthand supporting `var(--border)`. Also `border-bottom` and `border-right`. |
| `border-width`, `border-color` | `<px>` / color | Individual border width and color properties. |
| `border-radius` | `<px>` | Anti-aliased SDF rounded corners (`99px` for pills). |
| `box-shadow` | `<offset-x> <offset-y> <blur> <color>` | Soft elevated drop shadows (e.g. `0px 16px 40px rgba(0, 0, 0, 0.55)`). |
| `opacity` | `0.0` .. `1.0` | Clamped element opacity. |

### Typography

| Property | Accepted Values | Notes |
| :--- | :--- | :--- |
| `font-size` | `8px` .. `96px` | Clamped to `[8, 96]` logical pixels, scaled cleanly on HiDPI displays. |
| `font-weight` | `normal`, `bold`, or numeric (`>= 600` selects bold face) | Selects regular vs. bold font face. |
| `font-family` | Font name registered via `app.load_font()` | Selects a specific custom loaded font family for that node. |
| `text-align` | `left`, `center`, `right` | Horizontal text alignment. |
| `white-space` | `nowrap`, `normal` / `wrap` | Use `white-space: normal;` for multi-line wrapped paragraphs and `TextArea`. |
| `text-overflow` | `clip`, `ellipsis` | Adds `...` truncation for overflowing single-line labels and table cells. |

---

## Interactive Pseudo-Styles (`:hover`, `:active`, `:focus`)

Both `Node` and `Element` expose chainable state-override methods evaluated natively in the renderer with zero KiranaLang callback overhead:

```kirana
card = app.box("padding: 14px; background: var(--surface); border: 1px solid var(--border); border-radius: 10px;")
card.hover_style("background: var(--surface-hover); border: 1px solid var(--accent);")
card.active_style("opacity: 0.85;")

field = app.input("height: 38px; padding: 8px 12px; background: var(--input-bg); border: 1px solid var(--border); border-radius: 8px;")
field.focus_style("border: 1px solid var(--accent);")
```

| Method | Trigger State |
| :--- | :--- |
| `.style(css)` | Base default style. |
| `.hover_style(css)` | Merged on top of base style while the mouse cursor hovers over the node. |
| `.active_style(css)` | Merged while the primary mouse button is pressed on the node. |
| `.focus_style(css)` | Merged while the node holds keyboard focus (e.g., `Input`, `TextArea`). |

---

## CSS Custom Properties & Built-In Themes

KiranaUI resolves `var(--name)` and `var(--name, fallback)` dynamically at paint time. Switching themes updates every styled node instantly without rebuilding the UI tree.

### Four Built-In Theme Presets (`kiranaui.theme`)

Switch presets at startup (`App("Title", 1140, 760, "studio")`) or live at runtime via `app.set_theme(mode)`:

| CSS Variable | `"dark"` (Default) | `"light"` | `"studio"` | `"emerald"` |
| :--- | :---: | :---: | :---: | :---: |
| `--bg` | `#0b0f19` | `#f8fafc` | `#0c0d10` | `#071310` |
| `--surface` | `#131a2a` | `#ffffff` | `#14161b` | `#0d1f1a` |
| `--surface-2` | `#1c2538` | `#f1f5f9` | `#1c1f26` | `#132c25` |
| `--surface-hover` | `#243049` | `#e2e8f0` | `#252933` | `#1b3d34` |
| `--border` | `#26324a` | `#cbd5e1` | `#262a34` | `#1f473c` |
| `--text` | `#f1f5f9` | `#0f172a` | `#eef1f6` | `#ecfdf5` |
| `--text-muted` | `#94a3b8` | `#64748b` | `#8b92a1` | `#6ee7b7` |
| `--accent` | `#6366f1` | `#4f46e5` | `#14b8a6` | `#10b981` |
| `--accent-hover` | `#818cf8` | `#6366f1` | `#2dd4bf` | `#34d399` |
| `--accent-active` | `#4f46e5` | `#4338ca` | `#0d9488` | `#059669` |
| `--success` / `--success-soft` | `#10b981` / `#064e3b` | `#059669` / `#d1fae5` | `#14b8a6` / `#0b2c2a` | `#22c55e` / `#064e3b` |
| `--danger` / `--danger-soft` | `#ef4444` / `#450a0a` | `#dc2626` / `#fee2e2` | `#f43f5e` / `#3a101b` | `#f43f5e` / `#4c0519` |
| `--warning` / `--warning-soft` | `#f59e0b` / `#451a03` | `#d97706` / `#fef3c7` | `#f59e0b` / `#382508` | `#f59e0b` / `#451a03` |
| `--info` / `--info-soft` | `#38bdf8` / `#082f49` | `#0284c7` / `#e0f2fe` | `#8b5cf6` / `#24163e` | `#06b6d4` / `#083344` |
| `--input-bg` | `#0f1523` | `#ffffff` | `#101217` | `#091915` |

### Custom Brand Palettes with `customize_theme()` & `set_var()`

Override individual CSS tokens on top of any preset using `app.customize_theme(overrides)` or `app.set_var(name, value)`:

```kirana
# Start from "dark" and apply custom brand overrides
app.set_theme("dark")
app.customize_theme({
    "--accent": "#f97316",
    "--accent-hover": "#fb923c",
    "--accent-active": "#ea580c",
    "--brand-banner": "#1e1b4b"
})

# Bind a live theme switcher signal
theme_sig = app.signal("dark")
app.effect(lambda: app.set_theme(theme_sig.get()))

# Use custom tokens with fallback values in CSS
hero = app.box("background: var(--brand-banner, #131a2a); padding: 16px; border-radius: 10px;")
```

---

## Custom Fonts & Indic / Kannada OpenType Text Shaping

KiranaUI embeds **Noto Sans Regular & Bold** directly in the binary so Latin typography works out-of-the-box on any machine with zero font installation. For branded typography and complex Indic / RTL scripts (Kannada, Devanagari, Tamil, Telugu, Malayalam, Bengali, Arabic, Hebrew, Thai), KiranaUI includes a native **OpenType complex script shaper** (`src/graphics/shaper.zig`) that automatically detects complex Unicode ranges (`U+0590..U+1FFF`, `ZWJ`/`ZWNJ`) and shapes ligatures, vowel signs (matras), and conjuncts accurately.

### Font Loading API on `App`

| Method | Signature | Description |
| :--- | :--- | :--- |
| `load_font` | `app.load_font(name: str, path: str, bold: bool = false) -> bool` | Loads a `.ttf` or `.otf` font face under logical family `name`. Pass `bold=true` to register its bold weight. |
| `set_default_font` | `app.set_default_font(name: str) -> bool` | Sets the default primary font family for all text nodes. |
| `add_fallback_font` | `app.add_fallback_font(name: str) -> bool` | Appends a fallback font family to the shaping chain for scripts not covered by the primary font. |

### Loading Custom Brand & Kannada / Indic Fonts

```kirana
from kiranaui import App
from kiranaui.components import Column, Card, Heading, Text

with App("Multilingual KiranaUI", 820, 460, "dark") as app:
    # 1. Load a custom primary UI font (Regular + Bold)
    app.load_font("Inter", "assets/fonts/Inter-Regular.ttf", false)
    app.load_font("Inter", "assets/fonts/Inter-Bold.ttf", true)
    app.set_default_font("Inter")

    # 2. Load Noto Sans Kannada & register it in the OpenType fallback chain
    app.load_font("NotoKannada", "assets/fonts/NotoSansKannada-Regular.ttf", false)
    app.load_font("NotoKannada", "assets/fonts/NotoSansKannada-Bold.ttf", true)
    app.add_fallback_font("NotoKannada")

    # 3. Optional: load a monospace font for code blocks & select via font-family
    app.load_font("JetBrainsMono", "assets/fonts/JetBrainsMono-Regular.ttf", false)

    ui = Column(app, [
        Card(app, [
            Heading(app, "ಕಿರಣUI — Native Kannada OpenType Shaping", 20),
            Text(app, "ಕನ್ನಡ, English, and numbers render seamlessly in the same line!", "font-size: 15px;"),
            Text(app, "kirana build src/main.krn -o dist/app.exe", "font-family: JetBrainsMono; font-size: 13px; color: var(--accent);")
        ])
    ], "padding: 24px; background: var(--bg);")

    app.mount(ui)
    app.run()
```

---

## Built-In SVG Icon Catalog (`kiranaui.icons`)

KiranaUI ships **45+ Lucide-style crisp vector SVG icons** that automatically inherit CSS `color` via `currentColor`. Use them in `Icon(app, name, size, color)`, `Button(..., icon=name)`, `IconButton`, `NavItem`, `TabBar`, and `MenuBar`:

`home`, `sliders`, `layers`, `table`, `bell`, `type`, `check`, `plus`, `minus`, `trash`, `search`, `sun`, `moon`, `chevron_down`, `chevron_right`, `chevron_left`, `info`, `alert`, `x`, `star`, `zap`, `user`, `minimize`, `maximize`, `restore`, `palette`, `bar_chart`, `play`, `pause`, `volume`, `film`, `more`, `settings`, `sort`, `grid`, `columns`/`compare`, `sparkles`/`ai`, `folder`/`folder_open`, `undo`, `redo`, `globe`, `download`, `zoom_in`, `zoom_out`, `split`, `eye`, `image`, `refresh`, `filter`.

You can also pass any raw `<svg viewBox="0 0 24 24">...</svg>` markup string directly wherever an icon name is accepted.

---

## Next Steps

- **[Widget Showcase & Props Reference](widget-showcase-and-props.md)** — Real desktop screenshots, runnable KiranaLang snippets, and complete prop tables for every widget.
- **[Navigation, Overlays & Dialogs](navigation-overlays-and-dialogs.md)** — `TabBar`, `PageRouter`, `MenuBar`, `ContextMenu`, `ModalDialog`, `Toast`, and `CommandPalette`.
