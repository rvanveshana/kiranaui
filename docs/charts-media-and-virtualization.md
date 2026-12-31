# Charts, Media & Virtualization

KiranaUI ships **9 interactive Plotly-style vector charts**, KPI & sparkline widgets, native image/video playback, a **60fps zoom/pan `ImageViewport` with synchronized cameras**, an RGB/Luma **`HistogramView`**, and a **`VirtualGrid`** capable of scrolling 10,000+ media items smoothly at constant memory — all written directly for **KiranaLang** with zero browser canvas or external charting bundles.

---

## Interactive Vector Charts Gallery (All 9 Chart Types)

![KiranaUI Interactive Charts Gallery — Line, Bar, HorizontalBar, StackedBar, Scatter, Gauge, Heatmap, Donut & Pie Charts](assets/ui_charts_gallery.jpg)

Every chart inherits from `Element`, renders crisp anti-aliased vector primitives on `NODE_CANVAS`, supports **reactive `Signal` / `Computed` data sources**, and provides live pointer hover crosshairs, floating dark tooltips, or legend inspection.

Import from **`kiranaui.charts`**, **`kiranaui.charts_advanced`**, or the unified facade **`kiranaui.components`**.

---

### 1. `LineChart` (Line & Area Mode + Interactive Zoom)

Interactive line/area chart with a built-in **Area/Line toggle** (`line-chart-mode`), **Zoom/Reset** half-window toggle (`line-chart-zoom`), live readout badge (`line-chart-readout`), hover crosshairs, and click selection.

```kirana
LineChart(
    app,
    title: str,
    labels_src,          # list[str] | Signal | Computed
    values_src,          # list[int|float] | Signal | Computed
    color: str = "#6366f1",
    filled: bool = true,
    height: int = 220,
    css: str = "",
    on_select = none     # (index: int, label: str, value) -> any
)
```

### 2. `BarChart`

Vertical bar chart with hover tooltips, click highlight, and readout badge (`bar-chart-readout`):

```kirana
BarChart(
    app,
    title: str,
    labels_src,          # list[str] | Signal | Computed
    values_src,          # list[int|float] | Signal | Computed
    color: str = "#10b981",
    height: int = 220,
    css: str = "",
    on_select = none     # (index: int, label: str, value) -> any
)
```

### 3. `HorizontalBarChart`

Ranked horizontal category bar chart with row hover readouts:

```kirana
HorizontalBarChart(
    app,
    title: str,
    labels_src,          # list[str] | Signal | Computed
    values_src,          # list[int|float] | Signal | Computed
    color: str = "#38bdf8",
    height: int = 210,
    css: str = ""
)
```

### 4. `StackedBarChart`

Multi-series stacked vertical bar chart with color-coded header legend and column hover inspection:

```kirana
StackedBarChart(
    app,
    title: str,
    labels_src,          # list[str] | Signal | Computed
    series_src,          # list[{"name": str, "color": str, "values": list[num]}] | Signal
    height: int = 215,
    css: str = ""
)
```

### 5. `DonutChart` & 6. `PieChart`

Interactive ring (`DonutChart`) and solid pie (`PieChart`) charts with clickable/hoverable side legend rows (`donut-legend-{i}`) and slice expansion:

```kirana
DonutChart(app, title: str, slices_src, center_label: str = "", size: int = 190, css: str = "")
PieChart(app, title: str, slices_src, size: int = 175, css: str = "")
```

**Exact `slices_src` Data Format:** List (or reactive `Signal`) of 3-element tuples/lists: `[label: str, value: int|float, hex_color: str]`, e.g. `[("Win", 48, "#6366f1"), ("Linux", 28, "#10b981")]`.

### 7. `ScatterChart` (Scatter & Bubble Plots)

2D scatter/bubble plot with Euclidean nearest-point crosshair hover inspection:

```kirana
ScatterChart(app, title: str, points_src, color: str = "#f43f5e", height: int = 215, css: str = "")
```

**Exact `points_src` Data Format:** List (or reactive `Signal`) of `[x, y]` or `[x, y, radius, hex_color, label]` entries.

### 8. `GaugeChart`

Radial 240-degree gauge with dynamic threshold coloring (Emerald -> Amber -> Red):

```kirana
GaugeChart(app, title: str, value_src, max_val: int = 100, subtitle: str = "System Load", size: int = 180, css: str = "")
```

### 9. `HeatmapChart`

2D matrix heatmap with intensity-scaled tiles and live `"row col: value"` hover badge:

```kirana
HeatmapChart(app, title: str, row_labels, col_labels, matrix_src, height: int = 210, css: str = "")
```

**Exact `matrix_src` Data Format:** 2D list of numeric values `[row][col]` (or reactive `Signal`) matching `row_labels.length()` x `col_labels.length()`.

### Companion Dashboard Primitives: `Sparkline` & `KpiCard`

```kirana
Sparkline(app, values_src, color: str = "#6366f1", height: int = 44, css: str = "")
KpiCard(app, title: str, value_src, delta_text: str, tone: str, icon_name: str, spark_values, color: str = "#6366f1")
```

### Complete Runnable Multi-Chart Dashboard Example

```kirana
from kiranaui.components import (
    Column, Grid, KpiCard, LineChart, BarChart, HorizontalBarChart,
    StackedBarChart, DonutChart, PieChart, ScatterChart, GaugeChart, HeatmapChart
)

months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun"]
throughput = app.signal([28, 45, 39, 68, 82, 96])
cpu_load = app.signal(72)

kpis = Grid(app, 3, [
    KpiCard(app, "Active Apps", "24.8k", "+18.4%", "success", "layers", [14, 19, 26, 33, 44], "#10b981"),
    KpiCard(app, "Frame Render", "1.3 ms", "-42%", "info", "zap", [42, 35, 29, 18, 13], "#38bdf8"),
    KpiCard(app, "Idle CPU", "0.0%", "Zero Wake", "accent", "sliders", [12, 8, 5, 2, 1], "#6366f1")
], "gap: 12px;")

line = LineChart(app, "Throughput (FPS)", months, throughput, "#6366f1", true, 215, "", lambda i, l, v: print(l, v))
bar = BarChart(app, "Benchmark Score", ["VM", "AOT", "WASM", "Native"], [54, 98, 76, 91], "#10b981", 215)
hbar = HorizontalBarChart(app, "Speed Index", ["Kirana AOT", "Go", "Node.js", "Python"], [98, 86, 62, 18], "#38bdf8", 210)

stacked = StackedBarChart(app, "Quarterly Mix", ["Q1", "Q2", "Q3", "Q4"], [
    {"name": "Desktop", "color": "#6366f1", "values": [30, 42, 55, 68]},
    {"name": "Cloud", "color": "#10b981", "values": [20, 28, 34, 46]}
], 210)

scatter = ScatterChart(app, "Latency vs Throughput", [
    [12, 84, 7, "#6366f1", "Core-A"],
    [24, 92, 9, "#10b981", "AOT-Fast"],
    [52, 48, 7, "#f59e0b", "VM-Dev"]
], "#f43f5e", 210)

heatmap = HeatmapChart(app, "Weekly Activity",
    ["Mon", "Tue", "Wed"],
    ["09h", "12h", "15h", "18h"],
    [[18, 45, 72, 60], [30, 82, 95, 78], [22, 68, 88, 91]], 210)

donut = DonutChart(app, "Memory (~11 MB)", [("Surface", 44, "#6366f1"), ("Fonts", 16, "#10b981"), ("State", 40, "#38bdf8")], "11 MB", 175)
gauge = GaugeChart(app, "Engine Headroom", cpu_load, 100, "CPU Headroom", 160)
pie = PieChart(app, "OS Share", [("Win", 48, "#6366f1"), ("Linux", 28, "#10b981"), ("macOS", 24, "#38bdf8")], 130)
```

---

## Native Media: `Image` & `VideoPlayer` (`kiranaui.media`)

### `Image`

Decodes PNG, JPEG, BMP, and GIF images natively via embedded `stb_image` (with full UTF-8 / Kannada path support via `_wfopen` on Windows), or renders raw RGBA8 byte buffers directly from memory (e.g., cameras, AI pipelines, photo decoders). Destroyed image nodes immediately free their `media_rgba` backing memory:

```kirana
Image(app, path: str = "", css: str = "width: 100%; height: 200px; border-radius: 10px;")
```

| Method | Signature | Description |
| :--- | :--- | :--- |
| `load_file` | `img.load_file(path: str) -> bool` | Decodes an image file from disk onto the texture. |
| `upload_frame` | `img.upload_frame(rgba_buf, width: int, height: int) -> bool` | Uploads a packed `width * height * 4` RGBA8 byte buffer directly. |

### `VideoPlayer`

Modular video transport card with Play/Pause (`video-play-btn`), live timestamp (`video-time-lbl`), seek bar, mute/volume controls, playback speed cycling (`1.0x`, `1.5x`, `2.0x`, `0.5x`), and custom RGBA frame streaming:

```kirana
VideoPlayer(
    app,
    title: str = "Media Stream",
    duration_sec: int = 120,
    height: int = 230,
    frame_provider = none,   # (pos_sec: int) -> [rgba_buf, width, height] | none
    css: str = ""
)
```

| Method / Signal | Description |
| :--- | :--- |
| `playing`, `position`, `volume`, `muted`, `speed_idx` | Reactive signals driving transport state. |
| `toggle_play()` / `step_frame()` / `cycle_speed()` | Programmatic playback controls. |
| `push_frame(rgba_buf, width: int, height: int) -> bool` | Streams an external decoded RGBA8 frame directly onto the video surface. |

```kirana
from kiranaui.components import Image, VideoPlayer

preview = Image(app, "assets/sample.jpg", "width: 100%; height: 240px; border-radius: 10px;")

# Connect any external decoder (FFmpeg, libvpx, procedural generator) via frame_provider or push_frame()
player = VideoPlayer(app, "4K Preview Stream", 180, 230)
```

---

## Studio Inspection: `ImageViewport`, `SyncViewportGroup` & `HistogramView`

Built for photo culling, color grading, medical imaging, and CAD tools, **`kiranaui.viewport`** provides native 60fps zoom/pan image surfaces with synchronized multi-pane cameras and AI quality overlays.

### `SyncViewportGroup`

Shares reactive zoom (`25..600%`), pan (`pan_x`, `pan_y`), and before/after split-curtain state across one or more `ImageViewport` instances:

```kirana
SyncViewportGroup(app)
```

| Method / Signal | Signature | Description |
| :--- | :--- | :--- |
| `zoom`, `pan_x`, `pan_y` | `Signal` | Shared camera transform state synchronized bi-directionally with native mouse wheel/drag gestures. |
| `split_on`, `split_pct` | `Signal` | Controls before/after comparison curtain visibility and divider percentage (`5..95`). |
| `zoom_in()` / `zoom_out()` | `-> self` | Steps zoom by +/-25% (resets pan automatically at `<= 100%`). |
| `reset_view()` | `-> self` | Resets zoom to `100%` and pan to `(0, 0)`. |
| `focus_point(nx_pct, ny_pct, zoom_pct=200)` | `-> self` | Centers camera on normalized coordinates `(0..100, 0..100)` at target zoom. |
| `toggle_split()` / `set_split(pct)` | `-> self` | Toggles or repositions the split comparison curtain. |

### `ImageViewport`

```kirana
ImageViewport(app, width: int = 640, height: int = 420, sync_group = none, title: str = "")
```

| Method | Signature | Description |
| :--- | :--- | :--- |
| `load_file` | `vp.load_file(path: str) -> bool` | Loads a raster image file into the native zoom/pan surface. |
| `upload_rgba` | `vp.upload_rgba(w: int, h: int, rgba_buf) -> bool` | Uploads a raw RGBA8 buffer into the viewport. |
| `set_title` | `vp.set_title(txt: str) -> self` | Updates the viewport HUD title. |
| `set_faces` | `vp.set_faces(face_list: list) -> self` | Renders AI face/focus quality bands (`{"x", "y", "w", "h", "sharp", "eyes_open"}`). |

```kirana
from kiranaui.viewport import SyncViewportGroup, ImageViewport
from kiranaui.components import Row, Button, Column

# Synchronized side-by-side 2-up comparison (zooming or panning either image moves both at 60fps!)
cam = SyncViewportGroup(app)
left_vp = ImageViewport(app, 520, 420, cam, "Shot A (RAW)")
right_vp = ImageViewport(app, 520, 420, cam, "Shot B (Graded)")

left_vp.load_file("assets/shot_a.jpg")
right_vp.load_file("assets/shot_b.jpg")
left_vp.set_faces([{"x": 42, "y": 20, "w": 18, "h": 24, "sharp": 0.91, "eyes_open": true}])

toolbar = Row(app, [
    Button(app, "Zoom +", lambda: cam.zoom_in(), "secondary"),
    Button(app, "Zoom -", lambda: cam.zoom_out(), "secondary"),
    Button(app, "100%", lambda: cam.reset_view(), "ghost"),
    Button(app, "Split Curtain", lambda: cam.toggle_split(), "primary")
], "gap: 8px;")

compare_view = Column(app, [toolbar, Row(app, [left_vp, right_vp], "flex: 1; gap: 10px;")], "flex: 1; gap: 10px;")
```

### `HistogramView` (`kiranaui.studio_widgets`)

Live 64-bin RGB + luminance vector histogram for exposure and color grading inspection:

```kirana
HistogramView(app, width: int = 240, height: int = 84)
```

Call `hist.update_bins(hist_i32_buf)` with a 1024-entry `i32` native buffer containing 256 bins each for Red (`0..255`), Green (`256..511`), Blue (`512..767`), and Luma (`768..1023`).

---

## `VirtualGrid` (10,000+ Item Virtualization)

Rendering 10,000 thumbnails eagerly would allocate tens of thousands of UI nodes. **`VirtualGrid`** (`kiranaui.virtual_grid`) mounts **only `O(visible)` rows plus overscan** using dynamic top/bottom spacer boxes and recycles off-screen native nodes immediately on scroll — sustaining 60fps with constant RAM even at 100,000+ items.

```kirana
VirtualGrid(
    app,
    total_sig,              # Signal | Computed yielding total item count
    columns: int,           # Columns per row (default 4 if <= 0)
    row_height: int,        # Fixed row height in px (default 180 if <= 20)
    viewport_height: int,   # Visible scroll viewport height in px (default 600 if <= 100)
    gap: int,               # Pixel gap between cells and rows
    render_item_fn,         # (index: int) -> Node | Element
    overscan: int = 1,      # Extra rows mounted above/below viewport
    on_visible_range = none # Optional (first_index: int, last_index: int) -> any
)
```

| Method | Signature | Description |
| :--- | :--- | :--- |
| `set_columns` | `grid.set_columns(cols: int) -> self` | Dynamically changes column count (e.g., thumbnail zoom slider) and re-renders visible rows. |
| `scroll_to_index` | `grid.scroll_to_index(index: int) -> self` | Smoothly jumps the scroll offset so item `index` sits at the top of the viewport. |
| `refresh` | `grid.refresh() -> self` | Invalidates the cached visible range and forces visible cells to rebuild. |

```kirana
from kiranaui.virtual_grid import VirtualGrid
from kiranaui.components import Card, Heading, Text, Badge

total_photos = app.signal(12500)

def render_photo_tile(idx: int):
    return Card(app, [
        Heading(app, f"IMG_{10000 + idx}.CR3", 13),
        Text(app, f"Slot #{idx} — lazily mounted", "font-size: 11px; color: var(--text-muted);"),
        Badge(app, "RAW", "info")
    ], "padding: 10px; gap: 6px; height: 100%;")

grid = VirtualGrid(
    app,
    total_photos,
    5,      # 5 columns
    160,    # 160px row height
    680,    # 680px viewport height
    10,     # 10px gap
    render_photo_tile,
    2,      # 2 overscan rows
    lambda lo, hi: print(f"Visible items: {lo}..{hi}")
)
```

---

## Next Steps

- **[Testing & Error Boundaries](testing-and-error-boundaries.md)** — Write headless CI tests with `TestDriver`, inspect semantic JSON scene dumps, and add production error boundaries and close-confirmation guards.
