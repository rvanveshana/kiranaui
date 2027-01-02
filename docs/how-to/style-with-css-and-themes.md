# How to Style with CSS, Themes, and Multilingual Fonts

Use KiranaUI's native Flexbox/Grid CSS engine, pseudo-state overrides, CSS custom properties, built-in themes, and OpenType Indic/Kannada font fallback chains.

KiranaUI parses inline CSS declarations natively in `src/core/css_parser.zig` with parenthesis-aware tokenization for `var(--token, fallback)`, `rgba(...)`, `linear-gradient(...)`, and `repeat(N, 1fr)`. There is no CSS stylesheet bundler or browser engine involved.

## Compose Responsive Layouts with Flexbox and CSS Grid

Pair `Row`, `Column`, `Grid`, `Card`, `Sidebar`, and `ScrollView` with standard CSS sizing (`flex: 1`, percentages, `min-width`, `gap`, `padding`):

```kirana
from kiranaui.components import Row, Column, Grid, Card, Sidebar, ScrollView, Divider, Spacer, Heading, Text

layout = Row(app, [
    Sidebar(app, [
        Heading(app, "Workspace", 13, "color: var(--text-muted);"),
        Divider(app, "margin: 6px 0px;"),
        Text(app, "Overview"),
        Text(app, "Settings")
    ], 220),
    ScrollView(app, [
        Grid(app, 3, [
            Card(app, [Heading(app, "Latency", 15), Text(app, "1.3 ms")]),
            Card(app, [Heading(app, "Memory", 15), Text(app, "14 MB")]),
            Card(app, [Heading(app, "Idle CPU", 15), Text(app, "0.0%")])
        ], "gap: 12px;"),
        Spacer(app, 14),
        Card(app, [
            Heading(app, "Linear Gradient Banner", 16, "color: #ffffff;"),
            Text(app, "Parenthesis-aware parser supports rgba() inside gradients.", "color: rgba(255, 255, 255, 0.85); white-space: normal;")
        ], "background: linear-gradient(#4f46e5, #0ea5e9); border: 0px solid transparent; box-shadow: 0px 10px 28px rgba(0, 0, 0, 0.35);")
    ], "flex: 1; padding: 20px;")
], "flex: 1; align-items: stretch; background: var(--bg);")
```

### Key Layout Edge Cases

- **Always set `align-items: stretch;` on full-height split `Row`s:** `Row()` defaults to `align-items: center;`. When placing a `Sidebar` beside a `ScrollView`, pass `"flex: 1; align-items: stretch;"` so both panes fill the window height.
- **Enable text wrapping explicitly:** Text nodes default to `white-space: nowrap;`. Add `white-space: normal;` for multi-line descriptions, or `text-overflow: ellipsis;` for single-line truncation inside tables and cards.
- **Use `repeat(N, 1fr)` or integer column counts:** `grid-template-columns: 3;`, `grid-template-columns: repeat(3, 1fr);`, and `grid-template-columns: 1fr 1fr 1fr;` all resolve to 3 equal-width grid columns.

## Add Native Hover, Active, and Focus Styles

KiranaUI automatically provides subtle **default hover and press (`:active`) feedback** for every `app.button(...)` and clickable node (`on_click(...)`) when no custom `hover_style()` or `active_style()` is set — brightening the surface and accenting the border on hover, and dimming slightly on pointer press. Hover and press states also **bubble from child `<svg>` icons and `<text>` labels** up to the parent button, so clicking or hovering an icon inside a button triggers the parent's `on_hover` tooltip and visual press state automatically.

To override those defaults on any `Node` or `Element`, attach custom pseudo-state styles directly. The renderer evaluates them natively during hit-testing and painting without round-tripping to KiranaLang callbacks:

```kirana
tile = app.box("padding: 14px; background: var(--surface); border: 1px solid var(--border); border-radius: 10px;")
tile.hover_style("background: var(--surface-hover); border: 1px solid var(--accent);")
tile.active_style("opacity: 0.85;")

search = app.input("height: 38px; padding: 8px 12px; background: var(--input-bg); border: 1px solid var(--border); border-radius: 8px;")
search.focus_style("border: 1px solid var(--accent);")
```

## Switch Themes and Override CSS Variables at Runtime

KiranaUI ships four built-in themes in `kiranaui.theme`: `"dark"` (default), `"light"`, `"studio"`, and `"emerald"`. Calling `app.set_theme(mode)` writes all 19 semantic tokens via `app.set_var(...)` and marks the tree dirty so every node referencing `var(--...)` repaints immediately.

```kirana
theme = app.signal("studio")
app.effect(lambda: app.set_theme(theme.get()))

# Override individual brand tokens without replacing the rest of the theme
app.customize_theme({
    "--accent": "#f97316",
    "--accent-hover": "#fb923c",
    "--accent-active": "#ea580c",
    "--brand-banner": "#1e1b4b"
})

# Supply a fallback value when referencing custom variables
banner = app.box("background: var(--brand-banner, #131a2a); padding: 14px; border-radius: 10px;")
```

## Configure HiDPI Scaling and Live User Zoom

KiranaUI calculates `effective_scale = clamp(dpi_scale * ui_scale, 0.5, 4.0)` using Per-Monitor DPI Awareness v2 on Windows. Layout runs in logical CSS pixels while SDF borders, SVGs, charts, and glyphs rasterize at physical resolution.

Adjust user zoom live without restarting:

```kirana
def zoom_by(app, delta: int):
    next_pct = app.get_ui_scale() + delta
    if next_pct >= 50 and next_pct <= 300:
        app.set_ui_scale(next_pct)
```

## Load Custom Fonts and Indic / Kannada OpenType Fallbacks

Noto Sans Regular and Bold are embedded in the binary so Latin text works out of the box. For brand fonts, monospace code blocks, or Indic/RTL scripts (Kannada, Devanagari, Tamil, Telugu, Malayalam, Bengali, Arabic, Hebrew, Thai), load `.ttf`/`.otf` faces and append them to the fallback chain:

```kirana
app.load_font("Inter", "assets/fonts/Inter-Regular.ttf", false)
app.load_font("Inter", "assets/fonts/Inter-Bold.ttf", true)
app.set_default_font("Inter")

# Complex scripts in U+0590..U+1FFF and ZWJ/ZWNJ automatically route through
# Win32 Uniscribe OpenType shaping on Windows (and UTF-8 fallback elsewhere)
app.load_font("NotoKannada", "assets/fonts/NotoSansKannada-Regular.ttf", false)
app.load_font("NotoKannada", "assets/fonts/NotoSansKannada-Bold.ttf", true)
app.add_fallback_font("NotoKannada")

app.load_font("JetBrainsMono", "assets/fonts/JetBrainsMono-Regular.ttf", false)

# Mix Kannada and Latin on the same line, or target a specific family via CSS:
Heading(app, "ಕಿರಣUI — Native Kannada OpenType Shaping", 20)
Text(app, "kirana build src/main.krn -o dist/app.exe", "font-family: JetBrainsMono; font-size: 13px; color: var(--accent);")
```

> **Windows Unicode paths:** Font loading (`load_font`), image decoding (`load_image`), and PNG export (`save_png`) convert UTF-8 paths to UTF-16 (`_wfopen`) on Windows, so assets inside non-ASCII directories load cleanly.

## Related Documentation

- Full list of every supported CSS property and theme token: [CSS Properties and CLI Reference](../reference/css-properties-and-cli.md).
- How the compositor renders SDF boxes, shadows, and shaped glyphs: [Architecture and Rendering Pipeline](../topics/architecture-and-rendering.md).
