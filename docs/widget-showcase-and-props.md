# KiranaUI Widget Showcase & Props Reference

**KiranaUI** renders every widget natively in **KiranaLang** using Flexbox/Grid layout, crisp vector SDF primitives, embedded Noto Sans + Indic/Kannada OpenType text shaping, and CSS-like styling — with **zero WebView, zero Electron, and 0% idle CPU**.

---

## 1. Analytics Dashboard & Studio Shell (Dark & Light Themes)

![KiranaUI Studio Analytics Dashboard — Dark Theme](assets/ui_dashboard_dark.jpg)

![KiranaUI Studio Analytics Dashboard — Light Theme](assets/ui_dashboard_light.jpg)

### Shell & Layout Components

| Component | Constructor Signature | Key Props & Behavior |
| :--- | :--- | :--- |
| `WindowHeader` | `WindowHeader(app, title, left, center, right, height=44, frameless=true)` | Cross-OS frameless titlebar with native drag, minimize, maximize, and close controls |
| `Sidebar` | `Sidebar(app, items, width=220, style="")` | Vertical navigation rail with active route highlight |
| `NavItem` | `NavItem(app, route_id, label, icon, active_signal, test_id="")` | Reactive sidebar button bound to a route `Signal` |
| `Column` / `Row` | `Column(app, children, style="")` / `Row(app, children, style="")` | Flexbox vertical/horizontal containers supporting `gap`, `padding`, `justify-content`, `align-items` |
| `ScrollView` | `ScrollView(app, children, style="")` | Wheel + draggable thumb vertical scrolling viewport |
| `Card` | `Card(app, children, style="")` | Elevated themed container with rounded border & CSS variables |

```kirana
from kiranaui import App
from kiranaui.components import WindowHeader, Sidebar, NavItem, Column, Row, Card, Heading, Text

with App("My Studio", 1080, 700, "dark") as app:
    route = app.signal("dashboard")
    hdr = WindowHeader(app, "My Studio", [], [], [], 44, true)
    nav = Sidebar(app, [
        NavItem(app, "dashboard", "Dashboard", "bar_chart", route),
        NavItem(app, "settings", "Settings", "sliders", route)
    ], 220)
    body = Card(app, [
        Heading(app, "Welcome to KiranaUI", 22),
        Text(app, lambda: "Active route: " + route.get(), "color: var(--text-muted);")
    ], "flex: 1; padding: 20px;")
    app.mount(Column(app, [hdr, Row(app, [nav, body], "flex: 1;")], "background: var(--bg);"))
    app.run()
```

---

## 2. Buttons, Inputs, TextArea, Selects, Checkboxes, Switches & Sliders

![KiranaUI Inputs, Multi-Line Text Selection, Buttons, Switches & Sliders](assets/ui_inputs_controls.jpg)

### Form & Control Props Reference

| Component | Signature | Key Props & Features |
| :--- | :--- | :--- |
| `Button` | `Button(app, label, on_click, variant="primary", style="", icon="")` | Variants: `primary`, `secondary`, `success`, `danger`, `outline`, `ghost`; optional SVG icon |
| `TextInput` | `TextInput(app, placeholder, value_sig, masked=false, style="")` | Single-line input with mouse drag selection, `Shift+Arrows`, `Ctrl+A/C/X/V`, password masking |
| `TextArea` | `TextArea(app, placeholder, value_sig, style="")` | Multi-line editor with clipboard shortcuts and right-click context menu support |
| `Select` | `Select(app, options, selected_sig, style="")` | Dropdown selector accepting `[(value, label), ...]` |
| `Checkbox` | `Checkbox(app, label, checked_sig, style="")` | Reactive boolean checkbox with hover & focus states |
| `Switch` | `Switch(app, label, checked_sig, style="")` | Modern animated toggle switch bound to a boolean `Signal` |
| `Slider` | `Slider(app, min_v, max_v, value_sig, style="")` | Horizontal drag slider with live reactive numeric binding |
| `Spinner` | `Spinner(app, size=24, style="")` | Smooth vector-drawn loading spinner |

```kirana
from kiranaui.components import Column, Row, TextInput, Button, Switch, Slider, Text

name = app.signal("Ravikirana")
notify = app.signal(true)
quality = app.signal(92)

form = Column(app, [
    TextInput(app, "Enter full name...", name),
    Switch(app, "Enable desktop notifications", notify),
    Slider(app, 50, 100, quality),
    Text(app, lambda: "JPEG Export Quality: " + str(quality.get()) + "%"),
    Row(app, [
        Button(app, "Save Profile", lambda: print("Saved", name.get()), "primary", "", "check"),
        Button(app, "Reset", lambda: name.set(""), "outline")
    ], "gap: 10px;")
], "gap: 12px;")
```

---

## 3. Interactive Charts Gallery (9 Chart Types)

![KiranaUI Interactive Charts Gallery — Line, Area, Bar, Grouped Bar, Stacked Bar, Donut, Scatter, Radar & Sparkline](assets/ui_charts_gallery.jpg)

| Chart Widget | Best For | Interactive Capabilities |
| :--- | :--- | :--- |
| `LineChart` / `AreaChart` | Time-series telemetry, FPS, revenue | Live hover crosshair, floating tooltips, Area/Line toggle, interactive zoom |
| `BarChart` / `GroupedBarChart` | Benchmark comparisons, categories | Animated hover highlight, multi-series legends |
| `DonutChart` | Memory & resource breakdown | Interactive slice focus + center summary KPI |
| `Sparkline` | Compact KPI cards | Lightweight vector polyline trend |
| `ScatterChart` / `RadarChart` / `HeatmapChart` | Scientific & ML dashboards | Multi-axis reactive bindings |

```kirana
from kiranaui.charts import LineChart, BarChart, DonutChart

fps_chart = LineChart(app, "Monthly Render Throughput (FPS)", ["Jan", "Feb", "Mar", "Apr"], [
    {"label": "Native AOT", "color": "#14b8a6", "values": [60, 82, 95, 118]}
])
```

---

## 4. Tabs & Zero-Bloat Lazy `PageRouter`

![KiranaUI Tabs & Lazy PageRouter](assets/ui_tabs_router.jpg)

`PageRouter` mounts **only the currently visible route**, automatically disposing hidden widget subtrees while keeping all reactive `Signal` state intact in your store — keeping memory flat (~11–24 MB) even in 50-screen enterprise apps.

```kirana
from kiranaui.components import Tabs, PageRouter

tab = app.signal("overview")
tabs_bar = Tabs(app, [("overview", "Overview"), ("logs", "Logs"), ("metrics", "Metrics")], tab)
router = PageRouter(app, tab, [
    ("overview", lambda: build_overview(app)),
    ("logs", lambda: build_logs(app)),
    ("metrics", lambda: build_metrics(app))
])
```

---

## 5. Data Tables, Menus, Context Menus, Modals & Overlays

![KiranaUI Data Tables, Badges & Overlay Controls](assets/ui_data_overlays.jpg)

![KiranaUI Modal Dialog on Sorted Z-Index Layer](assets/ui_modal_dialog.jpg)

- **`ModalDialog` / `ConfirmDialog` / `ProgressDialog`**: Configurable `close_on_backdrop`, keyboard `Escape`, non-blocking progress updates, and close-confirmation hooks via `app.on_close_request()`.
- **`MenuBar` & `ContextMenu`**: Cascading submenus, keyboard shortcut hints, and workspace/textbox right-click actions.
- **`Toast`**: Non-intrusive timed status banners (`info`, `success`, `warning`, `error`).

---

## 6. Color Picker, Media & High-DPI Studio Viewports

![KiranaUI Color Picker & Studio Media Controls](assets/ui_media_color.jpg)

- **`ImageViewport`**: Zero-copy RGBA display with native 60fps mouse-wheel zoom and click-drag panning.
- **`VirtualGrid`**: Lazy-rendered thumbnail grids capable of scrolling 10,000+ photos at 60fps with minimal RAM.
- **`ColorPicker`**: Interactive HSV wheel/gradient picker bound to reactive hex color signals.
