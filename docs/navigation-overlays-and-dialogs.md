# Navigation, Overlays & Dialogs

Enterprise desktop apps demand crisp multi-page routing, desktop-native cascading menus, right-click context actions, modal workflows, keyboard launchers, and global shortcuts — all without ballooning memory as screens grow. KiranaUI implements every navigation and overlay primitive natively in **KiranaLang** on a deterministic sorted `z-index` compositor layer.

---

## Tabs, Breadcrumbs & Zero-Bloat `PageRouter`

![KiranaUI 4 TabBar Variants, Breadcrumb & Zero-Bloat Lazy PageRouter](assets/ui_tabs_router.jpg)

### `Tabs` (Compact Segmented Bar)

Lightweight segmented tab bar from `kiranaui.feedback` (re-exported in `kiranaui.components`) ideal for compact toolbars (e.g., Dark / Light / Emerald theme switches):

```kirana
Tabs(app, items, active_sig, css: str = "")
```

- `items`: List of `[key, label]` tuples/lists, e.g., `[("dark", "Dark"), ("light", "Light"), ("emerald", "Emerald")]`.
- `active_sig`: Reactive `Signal` holding the active tab key.

### `TabBar` (4 Variants with Icons, Badges & Closable Tabs)

Rich `Element`-based tab bar (`kiranaui.navigation`) supporting `"pill"`, `"underline"`, `"boxed"`, and `"vertical"` styles:

```kirana
TabBar(app, items, active_sig, variant: str = "pill", closable: bool = false, on_close = none, css: str = "")
```

| Prop | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `items` | `list[dict]` | *(required)* | Each dict accepts `"key"`, `"label"`, optional `"icon"`, and optional `"badge"`. |
| `active_sig` | `Signal` | *(required)* | Reactive `Signal` storing the active tab key. |
| `variant` | `str` | `"pill"` | `"pill"`, `"underline"`, `"boxed"`, or `"vertical"`. |
| `closable` | `bool` | `false` | Renders a close (`x`) button (`test_id="tab-close-{key}"`) on each tab when `on_close` is set. |
| `on_close` | `(key: str) -> any` | `none` | Callback invoked when a user clicks a tab's close icon. |
| `css` | `str` | `""` | Extra inline CSS merged onto the bar container. |

Each tab button automatically receives `test_id="tab-{variant}-{key}"` for headless QA.

```kirana
from kiranaui.components import TabBar

tab = app.signal("overview")

bar = TabBar(app, [
    {"key": "overview", "label": "Overview", "icon": "home"},
    {"key": "activity", "label": "Activity", "icon": "zap", "badge": "12"},
    {"key": "settings", "label": "Settings", "icon": "settings"}
], tab, "underline", true, lambda k: print("Closed tab:", k))
```

### `PageRouter` (Lazy Mounting & Constant Memory)

Traditional UI toolkits often keep every hidden screen mounted in memory. As an enterprise app grows to 20–100 screens, node trees and layout costs balloon.

`PageRouter` (`kiranaui.navigation`) mounts **only the single active route**:
1. When `route_sig` changes, the previously mounted page is torn down via `root.clear()` and `.destroy()`.
2. Every child `Element`'s `unmount_lifecycle()` runs, disposing all tracked `Effect`s and removing all FFI callback IDs from `CallbackRegistry`.
3. Native Zig node slots are recycled into `free_ids` so `app.live_node_count()` stays flat across infinite route transitions.
4. Only the newly active route's builder function runs, preserving user state in your lightweight `Store` signals (~1 KB).

```kirana
PageRouter(app, route_sig, routes, css: str = "flex: 1;")
```

| Prop / Method | Signature | Description |
| :--- | :--- | :--- |
| `route_sig` | `Signal` | Reactive route key signal (e.g., `"dashboard"`, `"settings"`). |
| `routes` | `list[[key, builder_fn]]` | Ordered list of `[route_key, lambda: build_page(app, st)]` entries. |
| `css` | `str` | Extra CSS merged onto the flex-column host (`default: "flex: 1;"`). |
| `reload()` | `router.reload()` | Forces the active route to unmount and remount fresh from its builder. |

```kirana
from kiranaui.components import Sidebar, NavItem, Row, ScrollView, PageRouter

route = app.signal("overview")

sidebar = Sidebar(app, [
    NavItem(app, "overview", "Overview", "home", route, "nav-overview"),
    NavItem(app, "metrics", "Metrics", "bar_chart", route, "nav-metrics"),
    NavItem(app, "settings", "Settings", "settings", route, "nav-settings")
], 220)

router = PageRouter(app, route, [
    ("overview", lambda: build_overview_page(app)),
    ("metrics", lambda: build_metrics_page(app)),
    ("settings", lambda: build_settings_page(app))
], "width: 100%;")

shell = Row(app, [sidebar, ScrollView(app, [router], "flex: 1; padding: 20px;")], "flex: 1; align-items: stretch;")
```

### `Breadcrumb`

Hierarchical trail with clickable ancestor segments separated by right chevrons:

```kirana
Breadcrumb(app, items, on_navigate = none, css: str = "")
```

```kirana
from kiranaui.components import Breadcrumb

crumb = Breadcrumb(
    app,
    [("home", "Studio"), ("projects", "Projects"), ("current", "KiranaUI")],
    lambda key: route.set(key)
)
```

---

## Desktop Menus: `MenuBar` & `ContextMenu`

### `MenuBar` (With Cascading Submenus)

`MenuBar` (`kiranaui.menus`) renders a horizontal desktop menu bar with top-level triggers (`test_id="menubar-{label.lower()}"`), keyboard shortcut hints, separators, and multi-level cascading `"submenu"` flyouts.

```kirana
MenuBar(app, menus)
```

**Important:** Always mount `menubar.overlay_host()` in your root container so dropdowns and cascading submenus render above workspace content (`z-index: 140..152`) and dismiss when clicking outside.

#### Menu Item Schema

| Key | Type | Required | Description |
| :--- | :--- | :---: | :--- |
| `label` | `str` | Yes (unless `sep`) | Visible item text. |
| `icon` | `str` | No | Built-in SVG icon name. |
| `shortcut` | `str` | No | Right-aligned shortcut hint text (e.g., `"Ctrl+S"`). |
| `on_click` | `() -> any` | No | Zero-argument action invoked on click (closes the menu automatically). |
| `submenu` | `list[dict]` | No | Nested list of menu item dicts rendered in a cascading flyout panel on hover/click. |
| `test_id` | `str` | No | Custom `test_id` for automated `TestDriver` clicks. |
| `sep` | `bool` | No | Set `{"sep": true}` to render a horizontal `Divider`. |

```kirana
from kiranaui.components import MenuBar, WindowHeader, Column

menubar = MenuBar(app, [
    {"label": "File", "items": [
        {"label": "Open Folder...", "icon": "folder", "shortcut": "Ctrl+O", "on_click": lambda: print(app.pick_folder())},
        {"label": "Export", "icon": "download", "test_id": "menu-export-sub", "submenu": [
            {"label": "Export PNG", "on_click": lambda: app.save_png("export.png")},
            {"label": "Export Report", "on_click": lambda: print("Exporting...")}
        ]},
        {"sep": true},
        {"label": "Exit", "shortcut": "Alt+F4", "on_click": lambda: app.close_window()}
    ]},
    {"label": "View", "items": [
        {"label": "Zoom In", "shortcut": "Ctrl++", "on_click": lambda: app.set_ui_scale(app.get_ui_scale() + 15)},
        {"label": "Reset Zoom", "shortcut": "Ctrl+0", "on_click": lambda: app.set_ui_scale(100)}
    ]}
])

header = WindowHeader(app, "", [menubar], none, none, 44, true)
root = Column(app, [header, workspace, menubar.overlay_host()], "background: var(--bg);")
```

### `ContextMenu` (Right-Click Popup Overlay)

`ContextMenu` (`kiranaui.menus`) renders a floating menu positioned dynamically at `(x, y)` (usually `(app.pointer_x(), app.pointer_y())`) and dismisses on backdrop click or item selection.

```kirana
ContextMenu(app, items, test_id: str = "context-menu")
```

| Method | Signature | Description |
| :--- | :--- | :--- |
| `open_at` | `ctx.open_at(x: int, y: int) -> self` | Positions the popup card at `(x, y)` pixels and shows it. |
| `show` / `hide` | `ctx.show()` / `ctx.hide()` | Shows or hides the overlay. |
| `is_open` | `ctx.is_open() -> bool` | Returns whether the menu is currently visible. |

```kirana
from kiranaui.components import ContextMenu

ctx = ContextMenu(app, [
    {"label": "Refresh View", "icon": "refresh", "shortcut": "F5", "on_click": lambda: router.reload()},
    {"sep": true},
    {"label": "Switch to Light Theme", "icon": "sun", "on_click": lambda: app.set_theme("light")}
], "workspace-ctx")

workspace.on_context_menu(lambda ev, nid: ctx.open_at(app.pointer_x(), app.pointer_y()))
# Mount `ctx` as a top-level sibling in your root Column!
```

---

## Production Modals, Dialogs & Toast Notifications

![KiranaUI Modal Dialog on Sorted Z-Index Layer](assets/ui_modal_dialog.jpg)

KiranaUI provides production dialog suites in **`kiranaui.dialogs`** (re-exported in `kiranaui.components`): `ModalDialog`, `ConfirmDialog`, and `ProgressDialog` (alongside the lightweight `Modal` and `Toast` in `kiranaui.feedback`).

### `ModalDialog`

Full-featured modal dialog (`z-index: 950`) with click isolation on the dialog card (clicks inside the card are absorbed cleanly while direct clicks on the dimmed backdrop dismiss in a single click), configurable `close_on_backdrop`, and `dismissible` guards:

```kirana
ModalDialog(
    app,
    open_sig,
    title: str,
    body_children,
    footer_children = none,
    close_on_backdrop: bool = true,
    dismissible: bool = true,
    width: int = 440,
    test_id: str = "modal"
)
```

| Prop | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `open_sig` | `Signal` | *(required)* | Boolean `Signal` controlling visibility. |
| `title` | `str` | *(required)* | Dialog header title. |
| `body_children` | `list` | *(required)* | Child nodes/elements rendered inside the body column. |
| `footer_children` | `list` / `none` | `none` | Right-aligned action buttons placed in the footer row. |
| `close_on_backdrop` | `bool` | `true` | Clicking outside the dialog card closes it (when `dismissible` is also `true`). |
| `dismissible` | `bool` | `true` | Shows header `x` button and permits user dismissal. |
| `width` | `int` | `440` | Modal card width in pixels. |
| `test_id` | `str` | `"modal"` | Test identifier assigned to the backdrop node. |

### `ConfirmDialog`

Two-button confirmation modal (`test_id="confirm-dialog"`) with optional `"danger"` button emphasis:

```kirana
ConfirmDialog(
    app,
    open_sig,
    title: str,
    message: str,
    on_confirm,
    confirm_label: str = "Confirm",
    cancel_label: str = "Cancel",
    danger: bool = false,
    close_on_backdrop: bool = false
)
```

### `ProgressDialog`

Non-dismissible blocking progress dialog (`test_id="progress-dialog"`) pairing an animated SDF `Spinner` (automatically paused when hidden), live reactive status text, percentage readout, progress bar, and optional Cancel button:

```kirana
ProgressDialog(
    app,
    open_sig,
    title: str,
    status_sig,
    pct_sig,
    cancellable: bool = true,
    on_cancel = none
)
```

### `Toast`

Floating bottom-right status notification banner (`z-index: 120`) that automatically appears whenever `str(message_sig.get()) != ""` and hides when cleared to `""`:

```kirana
Toast(app, message_sig, tone: str = "success", test_id: str = "toast")
```

Supported tones: `"success"`, `"danger"`, and `"accent"` (default fallback).

### Complete Dialogs & Toast Example

```kirana
from kiranaui.components import ModalDialog, ConfirmDialog, ProgressDialog, Toast, Button, Text, Column

show_edit = app.signal(false)
show_delete = app.signal(false)
show_export = app.signal(false)
export_status = app.signal("Encoding frames...")
export_pct = app.signal(42)
toast_msg = app.signal("")

edit_dlg = ModalDialog(
    app, show_edit, "Workspace Preferences",
    [Text(app, "Configure your native studio settings.", "color: var(--text-muted);")],
    [Button(app, "Done", lambda: show_edit.set(false), "primary")],
    true, true, 460, "prefs-modal"
)

delete_dlg = ConfirmDialog(
    app, show_delete, "Delete Project?",
    "This permanently removes local snapshots. This action cannot be undone.",
    lambda: toast_msg.set("Project deleted."),
    "Delete Forever", "Keep Project", true, false
)

export_dlg = ProgressDialog(
    app, show_export, "Exporting Native Bundle",
    export_status, export_pct, true,
    lambda: (show_export.set(false), toast_msg.set("Export cancelled"))
)

toast = Toast(app, toast_msg, "success", "app-toast")
# Include edit_dlg, delete_dlg, export_dlg, and toast inside your root Column!
```

---

## Keyboard Workflows: `CommandPalette` & `ShortcutManager`

Imported from **`kiranaui.studio_widgets`**, `ShortcutManager` and `CommandPalette` bring VS Code / Linear-style keyboard productivity to any KiranaUI desktop app.

### `ShortcutManager`

Binds normalized, case-insensitive key names to zero-argument handlers via `app.on_global_key()`:

```kirana
ShortcutManager(app)
  .bind(key_name: str, handler) -> self
```

**Supported key names:**
- Navigation & editing: `"left"`, `"right"`, `"up"`, `"down"`, `"enter"`, `"esc"`, `"backspace"`, `"delete"`, `"space"`
- Ctrl combinations (forwarded natively on Windows and headless dispatch): `"ctrl+a"`, `"ctrl+b"`, `"ctrl+k"`, `"ctrl+y"`, `"ctrl+z"`
- Symbols & alphanumerics: `"+"`, `"-"`, `"="`, `"\\"`, `"a"`..`"z"`, `"0"`..`"9"`

### `CommandPalette`

Filterable `Ctrl+K` command launcher supporting substring matching (up to 6 visible command rows) plus an optional `on_semantic_search(query)` callback when pressing Enter:

```kirana
CommandPalette(app, open_sig, commands: list, on_semantic_search = none)
```

Each entry in `commands` is a dictionary: `{"label": str, "shortcut": str, "action": () -> any}`.

```kirana
from kiranaui.studio_widgets import ShortcutManager, CommandPalette
from kiranaui.components import Show, Column

palette_open = app.signal(false)

keys = ShortcutManager(app)
keys.bind("ctrl+k", lambda: palette_open.set(not palette_open.get()))
keys.bind("esc", lambda: palette_open.set(false))
keys.bind("+", lambda: app.set_ui_scale(app.get_ui_scale() + 10))
keys.bind("-", lambda: app.set_ui_scale(app.get_ui_scale() - 10))

palette = CommandPalette(app, palette_open, [
    {"label": "Switch to Studio Theme", "shortcut": "Ctrl+1", "action": lambda: app.set_theme("studio")},
    {"label": "Switch to Light Theme", "shortcut": "Ctrl+2", "action": lambda: app.set_theme("light")},
    {"label": "Reset UI Zoom (100%)", "shortcut": "Ctrl+0", "action": lambda: app.set_ui_scale(100)}
], lambda q: print("Semantic search:", q))

palette_overlay = Show(
    app,
    palette_open,
    lambda: Column(app, [palette], "position: absolute; top: 72px; left: 260px; width: 520px; z-index: 900;")
)
```

---

## Next Steps

- **[Charts, Media & Virtualization](charts-media-and-virtualization.md)** — All 9 interactive vector charts, `Image`, `VideoPlayer`, `ImageViewport`, `HistogramView`, and `VirtualGrid`.
- **[Testing & Error Boundaries](testing-and-error-boundaries.md)** — Test modals, submenus, and `PageRouter` headlessly in CI with `TestDriver`, plus `on_error()` and `on_close_request()`.
