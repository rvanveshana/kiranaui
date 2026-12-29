# Interactive Charts & Dashboards

KiranaUI ships a **Plotly/ECharts-style native vector charting library** (`kiranaui.charts` + `kiranaui.chart_draw`) powered by a pure-Zig anti-aliased `NODE_CANVAS` engine (`src/graphics/canvas.zig`). No WebView, no JavaScript bundle, and crisp rendering at any HiDPI scale.

## Interactive Features

### 1. `LineChart` / `AreaChart`
```kirana
series = app.signal([24, 42, 38, 65, 79, 92])
months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun"]

chart = LineChart(app, "Monthly Throughput", months, series, "#6366f1", true, 220, "",
    lambda idx, label, val: print(f"Selected {label}: {val}"))
```
- **Continuous Hover Crosshair**: Moving the mouse across the canvas snaps vertical & horizontal crosshairs to the nearest data point.
- **Floating Dark Tooltip**: Displays the point label, exact value, and delta vs. previous point (`Value: 79 (+14)`), auto-flipping left/right so it never overflows chart bounds.
- **Modebar Controls**: Built-in `Area`/`Line` fill toggle, `Zoom`/`Reset` window slice toggle, and live readout pill.
- **Reactive Updates**: Calling `series.set([...])` triggers an immediate `< 1 ms` vector redraw.

### 2. `BarChart`
```kirana
BarChart(app, "Engine Benchmarks", ["VM", "AOT", "WASM", "UI"], [48, 96, 74, 88], "#10b981", 220)
```
- Hovering any bar highlights it with a crisp white top cap while subtly dimming sibling bars, shows a floating tooltip (`Score: 96`), and updates the header readout badge.
- Clicking a bar locks selection and invokes `on_select(idx, label, value)`.

### 3. `DonutChart`
```kirana
DonutChart(app, "Memory Breakdown", [
    ("UI Surface", 42, "#6366f1"),
    ("Fonts & SVG", 18, "#10b981"),
    ("App State", 25, "#38bdf8"),
    ("Reserve", 15, "#f59e0b")
], "11 MB", 185)
```
- Uses per-pixel polar SDF anti-aliasing (`Surface.drawArcWedge`).
- Hovering or clicking any legend row expands that wedge outward and updates the centered KPI readout dynamically (`42% / UI Surface`).

### 4. `Sparkline` & `KpiCard`
```kirana
KpiCard(app, "Active Users", "24.8k", "+18.4%", "success", "user", [14, 19, 17, 26, 33, 44], "#10b981")
```
- Combines title, vector icon, bold KPI metric, trend badge, and gradient-filled mini sparkline in a reusable dashboard card.

## Low-Level `NODE_CANVAS` Vector Commands

Advanced users can drive `app.canvas(...)` directly with semicolon-delimited normalized (`0..1000`) commands via `canvas_node.svg(cmd_string)`:

| Command | Syntax | Description |
|---|---|---|
| `line` | `line x1 y1 x2 y2 thickness #color [opacity]` | Anti-aliased line segment |
| `rect` | `rect x y w h radius #color [opacity]` | SDF rounded rectangle |
| `circle` | `circle cx cy r #fill [stroke_w #stroke_col]` | Anti-aliased circle / ring |
| `area` | `area x1 y1 x2 y2 base_y #color [opacity]` | Vertical gradient-fade trapezoid under curve |
| `arc` | `arc cx cy r_out r_in start_deg end_deg #color` | Anti-aliased polar pie/donut wedge |
| `text` | `text x y font_size #color l\|c\|r label...` | Crisp Noto Sans text inside canvas |
