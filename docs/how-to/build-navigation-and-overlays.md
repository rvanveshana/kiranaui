# How to Build Navigation, Menus, and Overlays

Organize multi-screen apps with `TabBar`, `Tabs`, lazy `PageRouter`, `Breadcrumb`, cascading `MenuBar`, `ContextMenu`, `ModalDialog`, `ConfirmDialog`, `ProgressDialog`, `Toast`, `Tooltip`, and `CommandPalette`.

KiranaUI renders floating overlays in a dedicated z-index sorted second pass (`src/graphics/renderer.zig`), ensuring dropdowns, context menus, modals, tooltips, and toasts always paint and hit-test above the main workspace.

## Build Multi-Page Navigation with `TabBar`, `Breadcrumb`, and `PageRouter`

![KiranaUI 4 TabBar Variants, Breadcrumb & Zero-Bloat Lazy PageRouter](assets/ui_tabs_router.jpg)

`TabBar` supports four variants (`"pill"`, `"underline"`, `"boxed"`, `"vertical"`), optional icons, count badges, and closable tab buttons. `PageRouter` mounts only the active route and destroys previous route trees immediately on switch so live node counts remain flat.

```kirana
from kiranaui.components import Column, Row, TabBar, Breadcrumb, PageRouter, Text

route = app.signal("overview")
tabs_data = [
    {"key": "overview", "label": "Overview", "icon": "home"},
    {"key": "builds", "label": "Builds", "icon": "zap", "badge": "4"},
    {"key": "settings", "label": "Settings", "icon": "settings"}
]

tab_bar = TabBar(app, tabs_data, route, "underline", false)
crumbs = Breadcrumb(app, [("overview", "Workspace"), ("builds", "Pipelines"), ("current", "Active")], lambda k: route.set(k))

router = PageRouter(app, route, [
    ("overview", lambda: Text(app, "Overview screen — lazily mounted.")),
    ("builds", lambda: Text(app, "Builds screen — previous page destroyed.")),
    ("settings", lambda: Text(app, "Settings screen — call router.reload() to remount."))
], "flex: 1; padding: 16px;")
```

Use compact `Tabs` (`kiranaui.feedback`) when you only need a lightweight segmented bar of `(key, label)` pairs (such as a theme toggle in a `WindowHeader`).

## Add a Cascading `MenuBar` and Right-Click `ContextMenu`

`MenuBar` renders top-level dropdowns (`z-index: 140..145`) and nested `"submenu"` flyouts (`z-index: 152`). **Always mount `menubar.overlay_host()` as a top-level sibling in your root `Column`** so open menus render above workspace panes and close when clicking outside.

```kirana
from kiranaui.components import WindowHeader, MenuBar, ContextMenu, Column

menubar = MenuBar(app, [
    {"label": "File", "items": [
        {"label": "Open Folder...", "icon": "folder", "shortcut": "Ctrl+O", "on_click": lambda: print(app.pick_folder())},
        {"label": "Export", "icon": "download", "test_id": "menu-export-sub", "submenu": [
            {"label": "Export PNG", "on_click": lambda: app.save_png("frame.png")},
            {"label": "Export JSON", "on_click": lambda: print(app.dump_tree_json())}
        ]},
        {"sep": true},
        {"label": "Exit", "shortcut": "Alt+F4", "on_click": lambda: app.close_window()}
    ]},
    {"label": "View", "items": [
        {"label": "Reset Zoom", "shortcut": "Ctrl+0", "on_click": lambda: app.set_ui_scale(100)}
    ]}
])

ctx = ContextMenu(app, [
    {"label": "Reload Active View", "icon": "refresh", "shortcut": "F5", "on_click": lambda: router.reload()},
    {"sep": true},
    {"label": "Switch to Light Theme", "icon": "sun", "on_click": lambda: app.set_theme("light")}
], "workspace-ctx")

workspace.on_context_menu(lambda ev, nid: ctx.open_at(app.pointer_x(), app.pointer_y()))

header = WindowHeader(app, "", [menubar], none, none, 44, true)
root = Column(app, [header, workspace, menubar.overlay_host(), ctx], "width: 100%; height: 100%; background: var(--bg);")
```

## Use Production Modals: `ModalDialog`, `ConfirmDialog`, and `ProgressDialog`

![KiranaUI Modal Dialog on Sorted Z-Index Layer](assets/ui_modal_dialog.jpg)

KiranaUI provides three production dialog helpers in `kiranaui.dialogs` (re-exported in `kiranaui.components`), all mounted at `z-index: 950` with click isolation on the dialog card:

```kirana
from kiranaui.components import ModalDialog, ConfirmDialog, ProgressDialog, Button, Text

show_prefs = app.signal(false)
show_delete = app.signal(false)
show_export = app.signal(false)
export_status = app.signal("Encoding assets...")
export_pct = app.signal(35)
toast_msg = app.signal("")

# 1. General-purpose modal (backdrop-dismissible, custom width)
prefs_dlg = ModalDialog(
    app, show_prefs, "Preferences",
    [Text(app, "Changes apply immediately across the workspace.", "color: var(--text-muted);")],
    [Button(app, "Close", lambda: show_prefs.set(false), "primary")],
    true, true, 460, "prefs-modal"
)

# 2. Destructive confirmation dialog (non-backdrop-dismissible)
delete_dlg = ConfirmDialog(
    app, show_delete, "Delete Snapshot?",
    "This removes local snapshot data permanently.",
    lambda: toast_msg.set("Snapshot deleted."),
    "Delete", "Cancel", true, false
)

# 3. Blocking progress dialog (non-dismissible, animated Spinner pauses when hidden)
export_dlg = ProgressDialog(
    app, show_export, "Exporting Native Bundle",
    export_status, export_pct, true,
    lambda: (show_export.set(false), toast_msg.set("Export cancelled."))
)
```

> **Spinner idle CPU guarantee:** `ProgressDialog` passes `open_sig` into `Spinner`, pausing frame updates when closed. When a `Spinner` is unmounted, `on_unmount()` calls `app.off_tick()` so the app returns to 0.0% idle CPU.

## Show Toasts, Tooltips, Accordions, and `CommandPalette`

![KiranaUI DataTable, Accordions, Badges, Alerts & Feedback Controls](assets/ui_data_overlays.jpg)

- **`Toast(app, message_sig, tone="success", test_id="toast")`**: Renders at `z-index: 120` in the bottom-right corner whenever `str(message_sig.get()) != ""` and hides when cleared to `""`.
- **`Tooltip(app, child, tip_text)`**: Wraps any `Node` or `Element` with a floating hover bubble (`z-index: 150`) that hides on click.
- **`CommandPalette(app, open_sig, commands, on_semantic_search)`**: Pairs with `ShortcutManager(app)` for a `Ctrl+K` keyboard launcher:

```kirana
from kiranaui.studio_widgets import ShortcutManager, CommandPalette
from kiranaui.components import Show, Column, Toast, Tooltip, IconButton

palette_open = app.signal(false)
keys = ShortcutManager(app)
keys.bind("ctrl+k", lambda: palette_open.set(not palette_open.get()))
keys.bind("esc", lambda: palette_open.set(false))

palette = CommandPalette(app, palette_open, [
    {"label": "Open Preferences", "shortcut": "Ctrl+,", "action": lambda: show_prefs.set(true)},
    {"label": "Switch to Studio Theme", "shortcut": "T", "action": lambda: app.set_theme("studio")}
], lambda q: toast_msg.set(f"Searched: {q}"))

palette_overlay = Show(
    app,
    palette_open,
    lambda: Column(app, [palette], "position: absolute; top: 68px; left: 260px; width: 520px; z-index: 900;")
)

refresh_btn = Tooltip(app, IconButton(app, "refresh", lambda: router.reload(), 34, 16, "secondary"), "Reload active view")
toast = Toast(app, toast_msg, "success", "app-toast")
```

## Guard Against Accidental Window Close

Combine `ConfirmDialog` with `app.on_close_request()` and `app.force_close()` to prompt users when unsaved edits exist:

```kirana
has_unsaved = app.signal(true)
confirm_exit = app.signal(false)

app.on_close_request(lambda: confirm_exit.set(true) if has_unsaved.get() else app.force_close())

exit_dlg = ConfirmDialog(
    app, confirm_exit, "Unsaved Changes",
    "Discard unsaved edits and exit?",
    lambda: app.force_close(),
    "Discard & Exit", "Stay", true, false
)
```

## Z-Index Layering Order

The renderer paints up to 32 active `z-index > 0` overlay roots sorted ascending by `z-index`:

| Component | Default `z-index` |
| :--- | :---: |
| `Modal` (`kiranaui.feedback`) | `100` |
| `Toast` | `120` |
| `MenuBar` overlay & main dropdown | `140` / `145` |
| `Tooltip` | `150` |
| `MenuBar` cascading submenu | `152` |
| `ContextMenu` backdrop / card | `160` / `165` |
| `CommandPalette` (recommended host) | `900` |
| `ModalDialog` / `ConfirmDialog` / `ProgressDialog` | `950` |

## Related Documentation

- Full API reference for navigation and chrome widgets: [Core and Layout Reference](../reference/widgets-core-and-layout.md).
- Headless testing of modals, tabs, and `PageRouter` node recycling: [Test UI Headlessly](test-ui-headlessly.md).
