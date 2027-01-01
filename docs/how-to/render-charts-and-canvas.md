# How to Render Vector Charts and Custom Canvas Graphics

Use all 9 interactive vector chart widgets with reactive signals, configure legends and click callbacks, and draw custom resolution-independent graphics on `NODE_CANVAS`.

Every KiranaUI chart inherits from `Element` and emits normalized `(0..1000)` vector draw commands interpreted natively by `src/graphics/canvas.zig` at physical HiDPI resolution.

![KiranaUI Interactive Charts Gallery — Line, Bar, HorizontalBar, StackedBar, Scatter, Gauge, Heatmap, Donut & Pie Charts](assets/ui_charts_gallery.jpg)

## Choose the Right Chart and Data Schema

Import all 9 charts plus `Sparkline` and `KpiCard` from `kiranaui.components` (or directly from `kiranaui.charts` and `kiranaui.charts_advanced`). Every chart accepts static lists or reactive `Signal` / `Computed` data sources.

| Chart | Data Shape | Built-In Interactivity |
| :--- | :--- | :--- |
| `LineChart` | `labels: list[str]`, `values: list[num]` | Hover crosshair + tooltip, Area/Line toggle, Zoom/Reset half-window, `on_select(i, label, val)` |
| `BarChart` | `labels: list[str]`, `values: list[num]` | Hover tooltip + highlight, `on_select(i, label, val)` |
| `HorizontalBarChart` | `labels: list[str]`, `values: list[num]` | Row hover highlight + header badge |
| `StackedBarChart` | `labels: list[str]`, `series: list[{"name", "color", "values"}]` | Color-coded header legend + column hover totals |
| `DonutChart` | `slices: list[[label, value, hex]]` | Clickable/hoverable side legend + slice pop-out + center readout |
| `PieChart` | `slices: list[[label, value, hex]]` | Hoverable side legend + slice pop-out |
| `ScatterChart` | `points: list[[x, y]]` or `[[x, y, radius, hex, label]]` | Nearest-point Euclidean crosshair + tooltip |
| `GaugeChart` | `value: int`, `max_val: int` | Threshold arc coloring (`<65%` emerald, `<85%` amber, `>=85%` red) |
| `HeatmapChart` | `row_labels`, `col_labels`, `matrix: list[list[num]]` | Intensity-scaled tiles + live `"row col: value"` hover readout |

## Wire Reactive Multi-Chart Layouts

Because charts track signals inside `self.track_effect(...)`, mutating a signal redraws only the affected canvas:

```kirana
from kiranaui.components import (
    Grid, LineChart, BarChart, HorizontalBarChart, StackedBarChart,
    DonutChart, PieChart, ScatterChart, GaugeChart, HeatmapChart,
    Sparkline, KpiCard, Button, Row, Column
)

months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun"]
series = app.signal([28, 45, 39, 68, 82, 96])
load = app.signal(72)

def randomize_peak():
    app.batch(lambda: (
        series.set([35, 58, 64, 88, 99, 124]),
        load.set(89)
    ))

gallery = Column(app, [
    Row(app, [
        Button(app, "Simulate Spike", randomize_peak, "primary", "", "zap"),
        Button(app, "Reset", lambda: app.batch(lambda: (series.set([28, 45, 39, 68, 82, 96]), load.set(72))), "outline")
    ], "gap: 8px;"),
    Grid(app, 2, [
        LineChart(app, "Throughput (FPS)", months, series, "#6366f1", true, 215, "", lambda i, l, v: print(l, v)),
        BarChart(app, "Build Score", ["VM", "AOT", "WASM", "Native"], [54, 98, 76, 91], "#10b981", 215)
    ], "gap: 12px;"),
    Grid(app, 2, [
        HorizontalBarChart(app, "Speed Index", ["Kirana AOT", "Go", "Node.js", "Python"], [98, 86, 62, 18], "#38bdf8", 205),
        StackedBarChart(app, "Quarterly Mix", ["Q1", "Q2", "Q3", "Q4"], [
            {"name": "Desktop", "color": "#6366f1", "values": [30, 42, 55, 68]},
            {"name": "Cloud", "color": "#10b981", "values": [20, 28, 34, 46]}
        ], 205)
    ], "gap: 12px;"),
    Grid(app, 2, [
        ScatterChart(app, "Latency vs Throughput", [
            [12, 84, 7, "#6366f1", "Core-A"],
            [24, 92, 9, "#10b981", "AOT-Fast"],
            [52, 48, 7, "#f59e0b", "VM-Dev"]
        ], "#f43f5e", 205),
        HeatmapChart(
            app, "Weekly Activity",
            ["Mon", "Tue", "Wed"],
            ["09h", "12h", "15h", "18h"],
            [[18, 45, 72, 60], [30, 82, 95, 78], [22, 68, 88, 91]],
            205
        )
    ], "gap: 12px;"),
    Grid(app, 3, [
        DonutChart(app, "Memory (~11 MB)", [("Surface", 44, "#6366f1"), ("Fonts", 16, "#10b981"), ("State", 40, "#38bdf8")], "11 MB", 165),
        GaugeChart(app, "CPU Headroom", load, 100, "Load", 165),
        PieChart(app, "OS Share", [("Win", 48, "#6366f1"), ("Linux", 28, "#10b981"), ("macOS", 24, "#38bdf8")], 150)
    ], "gap: 12px;")
], "gap: 12px;")
```

## Draw Custom Vector Graphics with `app.canvas()`

When you need custom diagrams, waveform meters, or HUD overlays (like `Spinner` or `HistogramView`), create a `NODE_CANVAS` via `app.canvas(css)` and submit semicolon-separated draw commands via `.svg(cmd_string)`. Coordinates are normalized to `0..1000` along the canvas width and height so graphics scale automatically to any container size and DPI.

### Supported Canvas Commands (`src/graphics/canvas.zig`)

| Command | Syntax | Description |
| :--- | :--- | :--- |
| `line` | `line x1 y1 x2 y2 thickness color [opacity]` | Anti-aliased line segment between `(x1, y1)` and `(x2, y2)`. |
| `rect` | `rect x y w h radius color [opacity]` | Rounded rectangle (`w`, `h` in `0..1000`, `radius` in logical px). |
| `circle` | `circle cx cy radius fill_color [stroke_w] [stroke_color]` | Filled circle with optional stroke ring (`radius` in logical px). |
| `area` | `area x1 y1 x2 y2 base_y color [opacity]` | Vertical trapezoid fill down to `base_y` (default opacity `0.28`). |
| `arc` | `arc cx cy outer_r inner_r start_deg end_deg color` | Annular wedge (`outer_r`, `inner_r` scaled by `min(w, h) / 1000`). Set `inner_r = 0` for a solid pie wedge. |
| `text` | `text x y font_px color align label...` | Text label (`font_px` clamped to `9..48`; `align` is `l`, `c`, or `r`). |

### Custom Reactive Meter Example

```kirana
level = app.signal(64)
meter = app.canvas("width: 100%; height: 80px; background: var(--surface-2); border-radius: 8px;")

def draw_meter():
    pct = level.get()
    fill_w = pct * 9
    col = "#10b981" if pct < 70 else ("#f59e0b" if pct < 90 else "#ef4444")
    cmds = [
        "rect 50 340 900 320 8 #1e293b 1.0",
        f"rect 50 340 {fill_w} 320 8 {col} 0.95",
        f"text 500 220 12 #f8fafc c Utilization: {pct}%"
    ]
    meter.svg("; ".join(cmds))

eff = app.effect(draw_meter)
meter.on_dispose(lambda: eff.dispose())
```

## Responsive Sizing and Boundary Behavior

- **Width & height:** Give canvases either explicit pixel heights (`height: 220px; width: 100%;`) or square dimensions (`DonutChart`, `PieChart`, `GaugeChart`) so the `0..1000` coordinate space has non-zero bounds.
- **Empty or short series:** `build_line_cmds` and `build_spark_cmds` return `""` when fewer than 2 points exist; `build_bar_cmds`, `build_hbar_cmds`, `build_stacked_bar_cmds`, `build_scatter_cmds`, and `build_heatmap_cmds` return `""` on empty inputs; `max_num` floors the Y-axis maximum at `1.0` to avoid division by zero.

## Related Documentation

- Full prop and method tables for every chart and command builder: [Data, Charts, and Media Reference](../reference/widgets-data-charts-and-media.md).
- How `NODE_CANVAS` integrates into the two-pass software renderer: [Architecture and Rendering Pipeline](../topics/architecture-and-rendering.md).
