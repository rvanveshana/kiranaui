# Interactive Charts & Dashboards (9 Chart Types + KPIs)

KiranaUI ships a **Plotly/ECharts-style native vector charting library** (`kiranaui.charts`, `kiranaui.charts_advanced`, `kiranaui.chart_draw`, `kiranaui.chart_draw_extra`) powered by a pure-Zig anti-aliased `NODE_CANVAS` engine (`src/graphics/canvas.zig`). Zero WebView, zero JavaScript bundle, and razor-sharp rendering at any HiDPI scale.

## All 9 Interactive Chart Components + KPI Cards

| Component | Best For | Interactive Capabilities |
|---|---|---|
| **`LineChart` / `AreaChart`** | Time series, telemetry, trends | Continuous hover crosshair, floating dark tooltip with delta (`+14`), `Area`/`Line` toggle, `Zoom`/`Reset` slice, click selection |
| **`BarChart`** | Categorical comparisons | Hover bar highlight + crisp cap + dimmed siblings, floating tooltip, click selection |
| **`HorizontalBarChart`** | Ranked leaderboards & benchmarks | Row hover highlight + dynamic header readout pill + inline value labels |
| **`StackedBarChart`** | Multi-series composition over time | Column hover highlight + multi-series breakdown readout + color legend |
| **`ScatterChart`** | Correlation & bubble distributions | Nearest-bubble snap crosshair, outer halo highlight, floating coordinate + label tooltip |
| **`GaugeChart`** | Health, utilization, SLA meters | Dynamic threshold coloring (Emerald -> Amber -> Red), smooth reactive needle & arc |
| **`HeatmapChart`** | Activity matrices & schedules | 2D grid cell hover highlight + live `Row Col: Value` header readout badge |
| **`PieChart`** | Full-circle share breakdowns | Polar SDF anti-aliased wedges + hoverable legend expanding the active slice |
| **`DonutChart`** | Ring share breakdowns with center KPI | Polar SDF anti-aliased ring + hoverable legend updating center percentage & label |
| **`Sparkline` & `KpiCard`** | Executive dashboard summary tiles | Vector icon, bold KPI metric, trend badge, and gradient-filled mini sparkline |

## Usage Examples

```kirana
from kiranaui.components import (
    LineChart, BarChart, HorizontalBarChart, StackedBarChart,
    ScatterChart, GaugeChart, HeatmapChart, PieChart, DonutChart, KpiCard
)

# Reactive Line / Area Chart with modebar & tooltips
LineChart(app, "Monthly Throughput", months, series_sig, "#6366f1", true, 215)

# Stacked Multi-Series Bar Chart
StackedBarChart(app, "Quarterly Revenue Mix", ["Q1", "Q2", "Q3", "Q4"], [
    {"name": "Desktop", "color": "#6366f1", "values": [30, 42, 55, 68]},
    {"name": "Cloud", "color": "#10b981", "values": [20, 28, 34, 46]}
], 210)

# Interactive Scatter / Bubble Chart: [x, y, radius, color, label]
ScatterChart(app, "Latency vs Throughput", [
    [12, 84, 7, "#6366f1", "Core-A"],
    [24, 92, 9, "#10b981", "AOT-Fast"]
], "#f43f5e", 210)

# Reactive Gauge & 2D Heatmap
GaugeChart(app, "Engine Health", load_sig, 100, "CPU Headroom", 175)
HeatmapChart(app, "Weekly Activity", ["Mon", "Tue"], ["09h", "12h", "15h"], [[20, 60, 90], [40, 85, 50]], 210)
```

## Low-Level `NODE_CANVAS` Vector Commands

Drive `app.canvas(...)` directly with semicolon-delimited normalized (`0..1000`) commands via `canvas_node.svg(cmd_string)`:

| Command | Syntax | Description |
|---|---|---|
| `line` | `line x1 y1 x2 y2 thickness #color [opacity]` | Anti-aliased line segment |
| `rect` | `rect x y w h radius #color [opacity]` | SDF rounded rectangle |
| `circle` | `circle cx cy r #fill [stroke_w #stroke_col]` | Anti-aliased circle / ring |
| `area` | `area x1 y1 x2 y2 base_y #color [opacity]` | Vertical gradient-fade trapezoid under curve |
| `arc` | `arc cx cy r_out r_in start_deg end_deg #color` | Anti-aliased polar pie/donut wedge |
| `text` | `text x y font_size #color l\|c\|r label...` | Crisp Noto Sans text inside canvas |
