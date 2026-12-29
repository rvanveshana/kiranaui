# Components, Chrome, Styling & Media Reference

All components are re-exported from `kiranaui.components` and automatically adapt to CSS theme variables (`--bg`, `--surface`, `--surface-2`, `--surface-hover`, `--border`, `--text`, `--text-muted`, `--accent`, `--success`, `--warning`, `--danger`, `--info`).

## 1. Cross-OS Frameless Chrome & Menus

- **`WindowHeader(app, title, left_children, center_children, right_children, height=42, show_controls=true)`**
  - Enables frameless window mode with native drag regions, double-click maximize/restore, Aero Snap, 8-way resize, and SVG Minimize / Maximize / Close buttons.
- **`MenuBar(app, menus)`**
  - Horizontal top menu bar designed to mount inside `WindowHeader`, with dropdown panels (`menubar.overlay_host()`), icons, shortcut labels (`Ctrl+S`), and dividers (`{"sep": true}`).
- **`ContextMenu(app, items, test_id="context-menu")`**
  - Floating right-click menu overlay (`open_at(x, y)`) triggered via `node.on_context_menu(lambda ev, nid: ctx.open_at(app.pointer_x(), app.pointer_y()))`.
- **`IconButton(app, icon_name, on_click, size=34, icon_size=16, tone="ghost")`**
- **`Tooltip(app, child, tip_text)`**

## 2. Layout Primitives (`kiranaui.layout`)

- `Column(app, children, css)` — Vertical Flexbox container
- `Row(app, children, css)` — Horizontal Flexbox container (`align-items: center`)
- `Grid(app, cols, children, css)` — Equal-column CSS Grid
- `Card(app, children, css)` — Elevated surface panel with border & radius
- `ScrollView(app, children, css)` — Wheel-scrollable container with auto-sized native scrollbar
- `Sidebar(app, children, width=220, css)` — Vertical navigation rail
- `Divider(app, css)` & `Spacer(app, size)`

## 3. Inputs & Pickers (`kiranaui.inputs`, `kiranaui.color_picker`)

- **`Button(app, label, on_click, variant="primary", css="", icon="")`** — Variants: `primary`, `secondary`, `success`, `danger`, `outline`, `ghost`; optional vector SVG icon.
- **`Input(app, value_sig, placeholder="", on_submit=none, password=false, css="")`** — Proportional caret, arrow/Home/End/Delete navigation, Unicode input, and `Ctrl+C`/`V`/`X` clipboard.
- **`TextArea(app, value_sig, placeholder="", css="")`** — Multi-line top-aligned word-wrapped editor.
- **`NumberInput(app, value_sig, min_val=0, max_val=100, step=1)`**
- **`Select(app, options, value_sig, css="")`** — Custom dropdown picker.
- **`Checkbox(app, checked_sig, label="")`** & **`Toggle(app, checked_sig, label="")`**
- **`RadioGroup(app, options, active_sig, direction="column")`**
- **`Slider(app, value_sig, min_val=0, max_val=100)`** — Mouse drag + Left/Right keyboard arrows.
- **`ColorPicker(app, color_sig, title="Color Picker", on_change=none)`** — Live swatch preview, RGB channel sliders, Hex sync, and 12 curated presets.

## 4. Data, Feedback & Overlays (`kiranaui.feedback`, `kiranaui.table`)

- **`DataTable(app, headers, rows_src, searchable=true)`** — Live search filtering, clickable column sorting (asc/desc), row hover highlight, and reactive row count badge.
- **`Table(app, headers, rows)`** — Lightweight static data table.
- **`Accordion(app, title, body_children, initially_open=false)`**
- **`Tabs(app, items, active_sig)`** & **`NavItem(app, key, label, icon_name, active_sig, test_id="")`**
- **`Heading(app, content, size=22)`**, **`Text(app, content)`**, **`Badge(app, content, tone="accent")`**, **`Progress(app, value_src, max_val=100)`**, **`Alert(app, title, message, tone="info")`**
- **`Modal(app, open_sig, title, body_children, footer_children)`** & **`Toast(app, message_sig, tone="success")`**

## 5. Native Images & Modular VideoPlayer (`kiranaui.media`)

- **`Image(app, path="", css=...)`**: Decodes PNG, JPEG, BMP, and GIF via `stb_image` with aspect-ratio preservation and SDF rounded-corner clipping. Supports runtime raw RGBA frame updates via `img.upload_frame(buf, w, h)`.
- **`VideoPlayer(app, title, duration_sec=120, height=230, frame_provider=none)`**: Zero-copy RGBA frame surface (`NODE_VIDEO`) with Play/Pause, Seek slider, `MM:SS` readout, Mute/Volume slider, and playback speed selector (`1.0x`/`1.5x`/`2.0x`/`0.5x`). Plug in FFmpeg, Media Foundation, GStreamer, or camera streams via `frame_provider(sec)` or `player.push_frame(buf, w, h)`.

## 6. Themes, Custom Fonts & Vector SVG Icons

```kirana
# Built-in theme presets: "dark", "light", "emerald"
app.set_theme("emerald")

# Live CSS variable overrides
app.customize_theme({"--accent": "#06b6d4", "--accent-hover": "#0891b2"})

# Load custom TrueType/OpenType fonts + Unicode fallback chains
app.load_font("Inter", "assets/Inter-Regular.ttf", false)
app.load_font("Inter", "assets/Inter-Bold.ttf", true)
app.set_default_font("Inter")
app.add_fallback_font("Noto Sans")

# Built-in Lucide-style SVG icons OR any raw <svg> markup
Icon(app, "bar_chart", 18, "var(--accent)")
app.svg("<svg viewBox='0 0 24 24'><circle cx='12' cy='12' r='9' stroke='currentColor' fill='none'/></svg>", "width: 24px; height: 24px;")
```
