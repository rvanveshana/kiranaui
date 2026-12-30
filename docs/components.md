# Components, Chrome, Navigation, Text Editing & Media Reference

All components are re-exported from `kiranaui.components` and adapt automatically to CSS theme variables (`--bg`, `--surface`, `--surface-2`, `--surface-hover`, `--border`, `--text`, `--text-muted`, `--accent`, `--success`, `--warning`, `--danger`, `--info`).

## 1. Cross-OS Frameless Chrome, Cascading Menus & Context Menus

- **`WindowHeader(app, title, left_children, center_children, right_children, height=42, show_controls=true)`**
  - Frameless cross-OS title bar with draggable regions, double-click maximize/restore, Aero Snap, 8-way resize, built-in taskbar/Alt-Tab brand icon (customizable via `app.set_icon("path/to/logo.png")`), and SVG Minimize / Maximize / Close buttons.
- **`MenuBar(app, menus)`**
  - Horizontal menu bar with dropdown panels (`menubar.overlay_host()`), icons, shortcut hints (`Ctrl+S`), dividers (`{"sep": true}`), and **cascading submenus** via `"submenu": [...]`.
- **`ContextMenu(app, items, test_id="context-menu")`**
  - Floating right-click overlay (`open_at(x, y)`) triggered via `node.on_context_menu(...)` — works for both workspace areas and text boxes (`Cut`, `Copy`, `Paste`, `Select All`, `Clear`).
- **`IconButton(app, icon_name, on_click, size=34, icon_size=16, tone="ghost")`** & **`Tooltip(app, child, tip_text)`**

## 2. Navigation, Multi-Variant Tabs & Zero-Bloat Routing (`kiranaui.navigation`)

- **`PageRouter(app, route_sig, routes, css="flex: 1;")`**
  - Lazy single-page router: mounts **only** the active route, destroys & recycles hidden pages' native Zig nodes/effects/callbacks, and preserves state in lightweight `Signals`.
- **`TabBar(app, items, active_sig, variant="pill", closable=false, on_close=none, css="")`**
  - Supports **4 modern styles**: `"pill"`, `"underline"`, `"boxed"` (browser/IDE tabs), and `"vertical"` (settings rail), with optional `"icon"`, `"badge"`, and closable `×` buttons.
- **`Breadcrumb(app, items, on_navigate=none, css="")`**
- **`Tabs(app, items, active_sig)`** & **`NavItem(app, key, label, icon_name, active_sig, test_id="")`**

## 3. Layout Primitives (`kiranaui.layout`)

- `Column`, `Row`, `Grid`, `Card`, `ScrollView`, `Sidebar`, `Divider`, `Spacer`

## 4. Text Editing, Inputs, Sliders & Pickers (`kiranaui.inputs`, `kiranaui.color_picker`)

- **`Input(app, value_sig, placeholder="", on_submit=none, password=false, css="")`**
- **`TextArea(app, value_sig, placeholder="", css="")`**
  - Both single-line `Input` and multi-line `TextArea` support:
    - **Mouse drag selection** and **`Shift+Left` / `Shift+Right` / `Shift+Home` / `Shift+End`** selection with translucent selection highlight rectangles.
    - **Crisp 1.5px proportional caret** and locked `.ibeam` cursor during drag selection.
    - **Selection-aware editing & clipboard**: `Ctrl+A` (Select All), `Ctrl+C` (Copy), `Ctrl+X` (Cut), `Ctrl+V` (Paste), `Backspace`/`Delete`, and typing replacement.
    - **Programmatic & Right-Click Actions**: `node.cut()`, `node.copy()`, `node.paste()`, `node.select_all()`, `node.clear_text()`.
- **`Slider(app, value_sig, min_val=0, max_val=100)`** — Smooth drag with locked `.size_we` horizontal resize cursor + Left/Right keyboard arrows.
- **`Button`**, **`NumberInput`**, **`Select`**, **`Checkbox`**, **`Toggle`**, **`RadioGroup`**, **`ColorPicker`**

## 5. Data, Feedback, Overlays & Media (`kiranaui.feedback`, `kiranaui.table`, `kiranaui.media`)

- **`DataTable(app, headers, rows_src, searchable=true)`** — Live search, clickable column sorting (asc/desc), hover rows, and row count badge.
- **`Accordion`**, **`Heading`**, **`Text`**, **`Badge`**, **`Progress`**, **`Alert`**, **`Modal`**, **`Toast`**, **`Show`**, **`For`**
- **`Image(app, path="", css=...)`** — PNG/JPEG/BMP/GIF via `stb_image` + runtime `upload_frame()`.
- **`VideoPlayer(app, title, duration_sec=120, height=230, frame_provider=none)`** — Zero-copy RGBA frame surface (`NODE_VIDEO`) with Play/Pause, Seek, Mute/Volume, and playback speed controls.
