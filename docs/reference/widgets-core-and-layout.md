# Core, Layout, Navigation, and Feedback Reference

Complete API reference for `App`, `Node`, `Element`, `OverlayElement`, `ReactiveRoot`, `Show`, `For`, layout containers, navigation, overlays, dialogs, chrome, icons, and `TestDriver`.

All high-level widgets listed here can be imported from their dedicated module or from the unified convenience barrel **`kiranaui.components`**.

## `App` and Constants (`kiranaui`, `kiranaui.app_nodes`, `kiranaui.loader`)

### Constructor

```kirana
App(title_or_lib: str, a2 = none, a3 = none, a4 = none, a5 = none)
```

Standard form: `App(title: str, width: int = 960, height: int = 640, theme: str = "dark", lib_path: str = "")`.
Legacy form (auto-detected when `title_or_lib` ends with or contains `.dll`/`.so`/`.dylib`): `App(lib_path, title, width, height, theme)`. Supports `with App(...) as app:` for deterministic `destroy()`.

### Constants Exported by `kiranaui`

- **Node kinds:** `NODE_BOX=0`, `NODE_TEXT=1`, `NODE_BUTTON=2`, `NODE_INPUT=3`, `NODE_CHECKBOX=4`, `NODE_SLIDER=5`, `NODE_PROGRESS=6`, `NODE_SCROLL=7`, `NODE_TOGGLE=8`, `NODE_TEXTAREA=9`, `NODE_RADIO=10`, `NODE_SVG=11`, `NODE_CANVAS=12`, `NODE_IMAGE=13`, `NODE_VIDEO=14`
- **Event kinds:** `EVENT_CLICK=1`, `EVENT_HOVER=2`, `EVENT_CHANGE=3`, `EVENT_SUBMIT=4`, `EVENT_FOCUS=5`, `EVENT_BLUR=6`, `EVENT_CONTEXT_MENU=8`
- **Pointer actions:** `POINTER_MOVE=0`, `POINTER_DOWN=1`, `POINTER_UP=2`
- **Special keys:** `KEY_LEFT=1`, `KEY_RIGHT=2`, `KEY_HOME=3`, `KEY_END=4`, `KEY_DELETE=5`, `KEY_TAB=6`, `KEY_ENTER=7`, `KEY_ESCAPE=8`, `KEY_BACKSPACE=9`

### `App` Methods

| Group | Method Signature | Description |
| :--- | :--- | :--- |
| **Lifecycle & Loop** | `mount(root_node) -> App` | Mounts a root `Node` or `Element` (calls `mount_lifecycle()` for `Element`). |
| | `run()` | Opens the native window and runs the event loop until closed. |
| | `destroy()` | Disposes reactive root, destroys native handle, releases trampoline, closes FFI lib. |
| | `wakeup() -> App` | Wakes the event loop from `INFINITE` idle wait. |
| | `on_tick(handler) -> App` / `off_tick(handler) -> App` | Registers or removes per-loop tick hooks; updates idle wait (`33 ms` vs `-1`). |
| | `on_error(handler) -> App` | Global error boundary for callbacks, reactive effects, and tick hooks. |
| | `on_close_request(handler) -> App` | Intercepts OS and programmatic close requests. |
| **Window & Chrome** | `version() -> str` | Returns native engine version string from `kui_version`. |
| | `set_title(title: str) -> App` | Updates OS window title. |
| | `set_icon(path: str) -> bool` | Loads window/taskbar icon from an image file path. |
| | `set_frameless(enabled: bool = true) -> App` | Toggles frameless window chrome mode. |
| | `minimize() -> App` / `toggle_maximize() -> App` | Minimizes or toggles maximized state. |
| | `is_maximized() -> bool` | Returns `true` if window is maximized. |
| | `close_window() -> App` / `force_close() -> App` | Requests close (honoring `on_close_request`) or closes immediately. |
| | `set_ui_scale(percent: int) -> App` / `get_ui_scale() -> int` | Sets or queries global UI DPI zoom percentage. |
| | `pick_file(title="Select File") -> str` / `pick_folder(title="Select Folder") -> str` | Opens native OS file/folder dialog; returns `""` on cancel. |
| **Themes & Fonts** | `set_var(name: str, value: str) -> App` | Sets a single CSS custom property. |
| | `set_theme(mode: str) -> App` | Applies `"dark"`, `"light"`, `"studio"`, or `"emerald"` preset. |
| | `customize_theme(overrides: dict) -> App` | Applies dictionary of CSS variable overrides. |
| | `load_font(name: str, path: str, bold: bool = false) -> bool` | Loads a `.ttf`/`.otf` regular or bold font face. |
| | `set_default_font(name: str) -> bool` | Sets primary text font family. |
| | `add_fallback_font(name: str) -> bool` | Appends a fallback font family (e.g., Kannada/Indic scripts). |
| **Reactivity & DI** | `signal(initial) -> Signal` / `computed(fn) -> Computed` / `effect(fn) -> Effect` | Creates reactive primitives owned by `app.reactive`. |
| | `batch(fn)` | Batches multiple signal mutations into one flush. |
| | `provide(key: str, value)` / `inject(key: str, default_val=none)` | Stores or retrieves DI context values. |
| **Node Factories (`AppBase`)** | `box(css="")`, `text(content, css="")`, `button(label, css="")`, `input(css="")`, `checkbox(label="", css="")`, `slider(min_val=0, max_val=100, css="")`, `progress(max_val=100, css="")`, `scroll(css="")`, `toggle(label="", css="")`, `textarea(css="")`, `radio(label="", css="")`, `svg(xml, css="")`, `canvas(css="")`, `image(css="")`, `video(css="")` | Creates retained native `Node` instances of the corresponding `NODE_*` kind. |
| **Rendering & QA (`AppBase`)** | `layout() -> App`, `render_rgba() -> bytes`, `save_png(path: str) -> bool` | Runs layout, renders offscreen RGBA8 buffer, or writes PNG. |
| | `dump_tree_json() -> str`, `find_by_test_id(tid: str) -> Node \| none`, `live_node_count() -> int` | Semantic scene inspection and leak counters. |
| | `pointer_x() -> int`, `pointer_y() -> int` | Latest logical pointer coordinates. |
| | `on_global_key(handler) -> App`, `key_modifiers() -> int`, `stop_propagation() -> App` | Window-wide key listener, active modifier bitmask (`MOD_*`), and click bubble stopper. |
| | `dispatch_pointer(x, y, action) -> int`, `dispatch_wheel(x, y, delta) -> App`, `dispatch_key(codepoint) -> App`, `dispatch_special_key(key_code) -> App`, `click_node(node) -> App`, `press_enter() -> App` | Synthetic input dispatch for headless testing. |

### Loader Utilities (`kiranaui.loader`)

- `open_kiranaui_library(explicit_path: str = "") -> int`: Opens the native library via `explicit_path` -> `KIRANAUI_LIB` -> `kirana.ffi.open("kiranaui")`; raises `str` on failure.

## `Node` (`kiranaui.node`)

Fluent wrapper around a native Zig node ID with deterministic cleanup (`release_handles()`).

| Category | Methods |
| :--- | :--- |
| **Content & Media** | `text(value: str)`, `get_text() -> str`, `placeholder(value: str)`, `svg(xml: str)`, `load_image(path: str) -> bool`, `upload_frame(rgba_buf, width: int, height: int) -> bool`, `set_media_transform(zoom_pct: int, pan_x: int = 0, pan_y: int = 0)`, `get_media_zoom() -> int`, `get_media_pan_x() -> int`, `get_media_pan_y() -> int` |
| **Styling & State** | `style(css: str)`, `hover_style(css: str)`, `active_style(css: str)`, `focus_style(css: str)`, `set_value(val: int)`, `get_value() -> int`, `set_range(min_val: int, max_val: int)`, `flags(disabled: bool = false, password: bool = false)`, `test_id(tid: str)`, `drag_region(enabled: bool = true)` |
| **Tree & Lifecycle** | `add(child)`, `remove(child)`, `clear()`, `clear_destroy()`, `destroy()`, `on_dispose(fn)`, `release_handles()` |
| **Events** | `on_click(handler)`, `on_hover(handler)`, `on_change(handler)`, `on_submit(handler)`, `on_focus(handler)`, `on_blur(handler)`, `on_context_menu(handler)` — callbacks receive `(ev_kind, node_id)` |
| **Text Actions** | `cut()`, `copy()`, `paste()`, `select_all()`, `clear_text()` |
| **Layout & Scroll** | `x() -> int`, `y() -> int`, `w() -> int`, `h() -> int`, `set_scroll(y: int)`, `get_scroll() -> int` |

## `Element` and `OverlayElement` (`kiranaui.element`)

- **`Element(app, root_node)`**: Base OOP widget class.
  - Lifecycle hooks: `on_init()`, `on_mount()`, `on_update()`, `on_unmount()`, `mount_lifecycle()`, `unmount_lifecycle()`, `dispose()`.
  - Reactive & tree: `node() -> Node`, `track_effect(fn) -> Effect`, `add(child) -> self`.
  - Delegated wrappers: `style(css)`, `hover_style(css)`, `active_style(css)`, `focus_style(css)`, `test_id(tid)`, `drag_region(enabled=true)`, `on_click(handler)`, `on_hover(handler)`, `on_context_menu(handler)`.
- **`OverlayElement(app, root_node, open_sig = none, visible_css: str = "")`**: Extends `Element` for reactive show/hide overlays.
  - Methods: `sync_visibility()`, `is_open() -> bool`, `show() -> self`, `hide() -> self`, `toggle_open() -> self`.

## Reactivity & Control Flow (`kiranaui.reactive`, `kiranaui.control_flow`)

- **`create_root() -> ReactiveRoot`**, **`read_reactive(val)`**
- **`ReactiveRoot`**: `signal(initial)`, `computed(fn)`, `effect(fn)`, `batch(fn)`, `untrack(fn)`, `on_cleanup(fn)`, `provide(key, value)`, `inject(key, default_val=none)`, `set_error_handler(handler)`, `report_error(err_txt)`, `current_observer()`, `push_observer(obs)`, `pop_observer()`, `alloc_id()`, `schedule(eff)`, `remove_effect(eff_id)`, `dispose()`.
- **`Signal`**: `get()`, `peek()`, `set(next_val)`, `set_silent(next_val)`, `update(updater)`, `subscribe(eff)`, `unsubscribe(eff_id)`.
- **`Effect`**: `is_disposed() -> bool`, `add_source(src)`, `add_cleanup(cb)`, `execute()`, `dispose()`.
- **`Computed`**: `get()`, `peek()`, `recompute()`, `dispose()`.
- **`Show(app, when_fn, render_fn, fallback_fn = none, css: str = "") -> Node`**: Reactive conditional branch with automatic subtree destruction.
- **`For(app, each_fn, render_fn, css: str = "") -> Node`**: Reactive list renderer calling `render_fn(item, idx)` with automatic subtree destruction.

## Layout Containers (`kiranaui.layout`)

| Component / Helper | Signature | Default CSS / Behavior |
| :--- | :--- | :--- |
| `Column` | `Column(app, children=none, css="")` | `display: flex; flex-direction: column;` |
| `Row` | `Row(app, children=none, css="")` | `display: flex; flex-direction: row; align-items: center;` |
| `Grid` | `Grid(app, cols: int, children=none, css="")` | `display: grid; grid-template-columns: {cols};` |
| `Card` | `Card(app, children=none, css="")` | Flex column, `gap: 12px; padding: 18px; background: var(--surface); border: 1px solid var(--border); border-radius: 12px;` |
| `ScrollView` | `ScrollView(app, children=none, css="")` | `NODE_SCROLL` with `display: flex; flex-direction: column; gap: 10px; overflow: scroll;` |
| `Sidebar` | `Sidebar(app, children=none, width=220, css="")` | Fixed-width vertical surface rail with `border-right: 1px solid var(--border);` |
| `Divider` | `Divider(app, css="")` | `height: 1px; background: var(--border);` |
| `Spacer` | `Spacer(app, size=12)` | Empty `width: {size}px; height: {size}px;` box |
| `merge_css` | `merge_css(base: str, extra: str) -> str` | Joins non-empty CSS strings with a space |
| `append_children` | `append_children(node, children)` | Appends all non-`none` items in `children` to `node` |

## Typography, Icons, and Feedback (`kiranaui.feedback`, `kiranaui.icons`)

| Component | Signature | Notes |
| :--- | :--- | :--- |
| `Text` | `Text(app, content, css="")` | Static or reactive text (`font-size: 14px; color: var(--text);`). |
| `Heading` | `Heading(app, content, size=22, css="")` | Bold static or reactive heading. |
| `Icon` | `Icon(app, name_or_svg, size=18, color="", css="")` | Built-in Lucide-style SVG icon or raw `<svg>` XML (`currentColor`). |
| `get_icon` | `get_icon(name: str) -> str` | Resolves 45+ built-in icon names to SVG markup; returns unrecognized input unchanged. |
| `Badge` | `Badge(app, content, tone="accent", css="")` | Pill badge (`"accent"`, `"success"`, `"danger"`, `"warning"`, `"info"`, `"muted"`). |
| `Progress` | `Progress(app, value_src, max_val=100, css="")` | Static or reactive progress bar. |
| `Alert` | `Alert(app, title, message, tone="info", css="")` | Semantic banner (`"info"`, `"success"`, `"warning"`, `"danger"`). |
| `Accordion` | `Accordion(app, title, body_children, initially_open=false, css="")` | Collapsible section with chevron indicator. |
| `Tabs` | `Tabs(app, items, active_sig, css="")` | Segmented bar for `[key, label]` items. |
| `NavItem` | `NavItem(app, key, label, icon_name, active_sig, test_id="")` | Clickable sidebar nav row with active accent highlight. |
| `Modal` | `Modal(app, open_sig, title, body_children, footer_children=none, test_id="modal")` | Lightweight overlay (`z-index: 100`, close button `"{test_id}-close"`). |
| `Toast` | `Toast(app, message_sig, tone="success", test_id="toast")` | Bottom-right notification (`z-index: 120`, tones `"success"`, `"danger"`, `"accent"`). |

## Navigation, Chrome, Menus, and Dialogs (`navigation`, `chrome`, `menus`, `dialogs`)

| Class / Function | Signature | Key Methods & Notes |
| :--- | :--- | :--- |
| `TabBar` | `TabBar(app, items, active_sig, variant="pill", closable=false, on_close=none, css="")` | Variants: `"pill"`, `"underline"`, `"boxed"`, `"vertical"`. `items` dicts: `key`, `label`, optional `icon`, `badge`. `test_id="tab-{variant}-{key}"`. |
| `PageRouter` | `PageRouter(app, route_sig, routes, css="flex: 1;")` | Lazy router (`routes = [(key, builder_fn), ...]`). Methods: `reload()`, `sync_route()`. |
| `Breadcrumb` | `Breadcrumb(app, items, on_navigate=none, css="")` | Clickable ancestor trail (`items = [(key, label), ...]`). |
| `WindowControls` | `WindowControls(app)` | Minimize (`win-btn-min`), maximize (`win-btn-max`), close (`win-btn-close`) buttons. |
| `WindowHeader` | `WindowHeader(app, title="", left_children=none, center_children=none, right_children=none, height=42, show_controls=true)` | Auto-enables frameless mode with draggable titlebar slots. |
| `IconButton` | `IconButton(app, icon_name, on_click=none, size=34, icon_size=16, tone="ghost", css="")` | Square button (`"ghost"`, `"secondary"`, `"primary"`). |
| `Tooltip` | `Tooltip(app, child, tip_text)` | Floating hover bubble (`z-index: 150`); hides on click. |
| `MenuBar` | `MenuBar(app, menus)` | Cascading menus (`menus = [{"label", "items": [...]}]`). Call `overlay_host()` and mount in root; also `close_all()`. |
| `ContextMenu` | `ContextMenu(app, items, test_id="context-menu")` | Right-click popup (`z-index: 160/165`). Methods: `open_at(x, y)`, `show()`, `hide()`, `is_open()`. |
| `Spinner` | `Spinner(app, size=24, color="#14b8a6", active_sig=none)` | 8-dot SDF orbital canvas; `on_unmount()` detaches tick hook. |
| `ModalDialog` | `ModalDialog(app, open_sig, title, body_children, footer_children=none, close_on_backdrop=true, dismissible=true, width=440, test_id="modal")` | Production modal (`z-index: 950`) with click isolation. |
| `ConfirmDialog` | `ConfirmDialog(app, open_sig, title, message, on_confirm, confirm_label="Confirm", cancel_label="Cancel", danger=false, close_on_backdrop=false)` | Two-button confirmation modal (`test_id="confirm-dialog"`). |
| `ProgressDialog` | `ProgressDialog(app, open_sig, title, status_sig, pct_sig, cancellable=true, on_cancel=none)` | Non-dismissible blocking modal (`test_id="progress-dialog"`) with `Spinner` + progress bar. |

## `TestDriver` (`kiranaui.testing`)

| Method | Signature | Description |
| :--- | :--- | :--- |
| `render` | `render() -> TestDriver` | Runs layout and renders offscreen RGBA framebuffer. |
| `find` | `find(tid: str) -> Node` | Runs layout and finds node by `test_id` (raises if missing). |
| `click` | `click(tid: str) -> TestDriver` | Clicks center of `tid`, drains callbacks, and re-layouts. |
| `type_codes` | `type_codes(tid: str, codes) -> TestDriver` | Focuses `tid` and dispatches Unicode codepoints. |
| `press_enter` | `press_enter() -> TestDriver` | Dispatches `KEY_ENTER` and re-layouts. |
| `get_text` / `get_value` | `get_text(tid) -> str` / `get_value(tid) -> int` | Reads text or integer control value of `tid`. |
| `assert_text` / `assert_value` | `assert_text(tid, expected)` / `assert_value(tid, expected)` | Asserts equality or raises error. |
| `assert_no_clipping` | `assert_no_clipping() -> TestDriver` | Raises if any visible node has `"clipped_viewport":true`. |
| `dump_tree` / `dump_tree_raw` | `dump_tree() -> dict` / `dump_tree_raw() -> str` | Returns decoded or raw JSON scene tree snapshot. |
| `screenshot` | `screenshot(path: str) -> TestDriver` | Saves offscreen framebuffer to PNG (raises on failure). |
