# Tutorial 2: Build an Interactive Dashboard

Build a multi-page native analytics dashboard with a persistent reactive store, frameless window chrome, live Dark/Light/Emerald theme toggling, KPI cards, and interactive charts.

In this tutorial you will assemble the core architecture behind KiranaUI Studio (`examples/studio_app/`): a lightweight `Store` holding persistent Signals (~1 KB) paired with a lazy `PageRouter` that keeps native memory flat across screens.

![KiranaUI Studio Analytics Dashboard — Dark Theme](assets/ui_dashboard_dark.jpg)

## Step 1: Create a Persistent Reactive Store

Separate domain state from UI widgets so switching pages via `PageRouter` can destroy and recycle native nodes without losing user edits or filter state.

Create `store.krn`:

```kirana
# kirana: language=en
class DashboardStore:
    def __init__(app):
        self.app = app
        self.route = app.signal("overview")
        self.theme = app.signal("dark")
        self.zoom_pct = app.signal(100)
        self.months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun"]
        self.throughput = app.signal([28, 45, 39, 68, 82, 96])
        self.cpu_load = app.signal(72)
        self.accent = app.signal("#6366f1")

        self.page_title = app.computed(lambda: self.resolve_title())

    def resolve_title() -> str:
        r = self.route.get()
        if r == "telemetry":
            return "Telemetry & Distribution"
        if r == "appearance":
            return "Theme & CSS Variables"
        return "Analytics Overview"

    def boost_metrics():
        self.app.batch(lambda: (
            self.throughput.set([38, 62, 71, 89, 104, 126]),
            self.cpu_load.set(88)
        ))

    def reset_metrics():
        self.app.batch(lambda: (
            self.throughput.set([28, 45, 39, 68, 82, 96]),
            self.cpu_load.set(72)
        ))

    def step_zoom(delta: int):
        nz = self.zoom_pct.get() + delta
        if nz < 75:
            nz = 75
        if nz > 200:
            nz = 200
        self.zoom_pct.set(nz)
        self.app.set_ui_scale(nz)
```

Using `app.batch(...)` inside `boost_metrics()` ensures both signal mutations flush dependent chart redraws in one pass instead of twice.

## Step 2: Build the Dashboard Pages

Each page is a plain function that receives `(app, st)` and returns a `Column` or `Element`. Only the active page is mounted at any moment.

Create `pages.krn`:

```kirana
# kirana: language=en
from kiranaui.components import (
    Column, Row, Grid, Card, Heading, Text, Button, Badge,
    KpiCard, LineChart, BarChart, DonutChart, GaugeChart, DataTable, ColorPicker
)

def build_overview_page(app, st):
    kpis = Grid(app, 3, [
        KpiCard(app, "Active Desktops", "24.8k", "+18.4%", "success", "layers", [14, 19, 26, 33, 44], "#10b981"),
        KpiCard(app, "Frame Render", "1.3 ms", "-42%", "info", "zap", [42, 35, 29, 18, 13], "#38bdf8"),
        KpiCard(app, "Idle CPU", "0.0%", "INFINITE wait", "accent", "sliders", [12, 8, 5, 2, 1], "#6366f1")
    ], "gap: 12px;")

    actions = Row(app, [
        Heading(app, "Throughput & Runtime Benchmarks", 16, "flex: 1;"),
        Button(app, "Simulate Spike", lambda: st.boost_metrics(), "primary", "", "zap").test_id("btn-boost"),
        Button(app, "Reset", lambda: st.reset_metrics(), "outline").test_id("btn-reset")
    ], "gap: 8px;")

    charts = Grid(app, 2, [
        LineChart(app, "Monthly Throughput", st.months, st.throughput, "#6366f1", true, 220),
        BarChart(app, "Runtime Score", ["VM", "AOT", "WASM", "Native"], [54, 98, 76, 91], "#10b981", 220)
    ], "gap: 12px;")

    services = [
        ["kiranaui-core", "Zig 0.17", "1.3 ms", "Healthy"],
        ["font-shaper", "OpenType", "0.2 ms", "Healthy"],
        ["test-driver", "Headless CI", "4.1 ms", "Passing"]
    ]

    return Column(app, [
        kpis,
        actions,
        charts,
        DataTable(app, ["Module", "Target", "Latency", "Status"], services, true)
    ], "gap: 14px; width: 100%;")

def build_telemetry_page(app, st):
    return Grid(app, 2, [
        DonutChart(
            app,
            "Memory Footprint (~11 MB)",
            [("Surface", 44, "#6366f1"), ("Fonts", 16, "#10b981"), ("State", 40, "#38bdf8")],
            "11 MB",
            185
        ),
        GaugeChart(app, "Engine Headroom", st.cpu_load, 100, "CPU Load", 185)
    ], "gap: 14px; width: 100%;")

def build_appearance_page(app, st):
    return Column(app, [
        Card(app, [
            Heading(app, "Live CSS Variable Overrides", 16),
            Text(app, "Pick any accent hex color to override --accent across the live window.", "color: var(--text-muted);"),
            ColorPicker(app, st.accent, "Brand Accent", lambda hex_c: app.set_var("--accent", hex_c))
        ])
    ], "gap: 14px; width: 100%;")
```

## Step 3: Wire Frameless Chrome, Theme Toggling, and `PageRouter`

Create `main.krn` combining `WindowHeader`, `Tabs` (for live `"dark"`, `"light"`, `"emerald"` switching), `Sidebar` + `NavItem`, and `PageRouter`:

```kirana
# kirana: language=en
from kiranaui import App
from kiranaui.components import (
    Column, Row, Sidebar, ScrollView, WindowHeader,
    Heading, Text, Icon, Button, Tabs, NavItem, PageRouter
)
from store import DashboardStore
from pages import build_overview_page, build_telemetry_page, build_appearance_page

def main():
    with App("Kirana Analytics", 1140, 760, "dark") as app:
        st = app.provide("dash", DashboardStore(app))

        # Re-apply built-in palette whenever st.theme changes
        app.effect(lambda: app.set_theme(st.theme.get()))

        brand = Row(app, [
            Icon(app, "zap", 16, "var(--accent)"),
            Heading(app, "Kirana Analytics", 13)
        ], "gap: 8px;")

        zoom_ctrl = Row(app, [
            Button(app, "-", lambda: st.step_zoom(-15), "ghost", "padding: 3px 8px; font-size: 12px;"),
            Text(app, lambda: f"{st.zoom_pct.get()}%", "font-size: 12px; color: var(--text-muted);"),
            Button(app, "+", lambda: st.step_zoom(15), "ghost", "padding: 3px 8px; font-size: 12px;")
        ], "gap: 2px;")

        theme_tabs = Tabs(
            app,
            [("dark", "Dark"), ("light", "Light"), ("emerald", "Emerald")],
            st.theme,
            "padding: 2px;"
        )

        header = WindowHeader(
            app,
            "",
            [brand],
            [Text(app, st.page_title, "font-size: 12px; color: var(--text-muted);")],
            [zoom_ctrl, theme_tabs],
            44,
            true
        )

        sidebar = Sidebar(app, [
            NavItem(app, "overview", "Overview", "bar_chart", st.route, "nav-overview"),
            NavItem(app, "telemetry", "Telemetry", "zap", st.route, "nav-telemetry"),
            NavItem(app, "appearance", "Appearance", "palette", st.route, "nav-appearance")
        ], 210)

        router = PageRouter(app, st.route, [
            ("overview", lambda: build_overview_page(app, st)),
            ("telemetry", lambda: build_telemetry_page(app, st)),
            ("appearance", lambda: build_appearance_page(app, st))
        ], "width: 100%;")

        body = Row(app, [
            sidebar,
            ScrollView(app, [router], "flex: 1; padding: 18px 22px;")
        ], "flex: 1; align-items: stretch;")

        app.mount(Column(app, [header, body], "width: 100%; height: 100%; background: var(--bg);"))
        app.run()

main()
```

Run the dashboard:

```powershell
kirana run main.krn
```

Switch the top-right **Dark / Light / Emerald** segmented control to see CSS custom properties (`--bg`, `--surface`, `--text`, `--accent`, `--border`) update instantaneously across every panel, table, and card:

![KiranaUI Studio Analytics Dashboard — Light Theme](assets/ui_dashboard_light.jpg)

## Why `PageRouter` Keeps Memory Flat

When you switch from **Overview** to **Telemetry**:
1. `PageRouter.sync_route()` destroys the previous page's root node, running `unmount_lifecycle()` on every child `Element` (`LineChart`, `BarChart`, `DataTable`, `KpiCard`).
2. Every tracked reactive `Effect` is disposed and every FFI callback ID is removed from `CallbackRegistry`.
3. Native Zig node IDs return to the allocator free list so `app.live_node_count()` stays bounded regardless of how many pages you visit.

## Next Steps

- Continue to [Tutorial 3: Media Studio & 10,000-Item VirtualGrid](03-media-and-virtual-grid.md) to handle high-FPS media galleries and synchronized zoom/pan viewports.
- Dive into all 9 chart types in [Render Charts and Custom Canvas Graphics](../how-to/render-charts-and-canvas.md).
- Customize theme tokens and load Indic/OpenType fonts in [Style with CSS and Themes](../how-to/style-with-css-and-themes.md).
