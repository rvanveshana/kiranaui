# Data Tables, Charts, Media, and Virtualization Reference

Complete API reference for `Table`, `DataTable`, `VirtualGrid`, all 9 interactive vector charts, `Sparkline`, `KpiCard`, `chart_draw*` builders, `Image`, `VideoPlayer`, `ImageViewport`, and `SyncViewportGroup`.

## Tables (`kiranaui.feedback`, `kiranaui.table`)

### `Table` (`kiranaui.feedback`)

```kirana
Table(app, headers, rows, css: str = "")
```

Static striped CSS Grid table (`grid-template-columns: {headers.length()}`) with `text-overflow: ellipsis;` on every cell.

### `DataTable(Element)` (`kiranaui.table`)

```kirana
DataTable(app, headers, rows_src, searchable: bool = true, css: str = "")
```

| Parameter / Attribute | Description |
| :--- | :--- |
| `headers` | List of column header strings (`test_id="datatable-col-{i}"` for click-to-sort). |
| `rows_src` | Static 2D row list or reactive `Signal`/`Computed` yielding rows. |
| `searchable` | When `true`, renders live full-row substring search input (`test_id="datatable-search"`) and matched count badge (`test_id="datatable-count"`). |
| `query`, `sort_col`, `sort_asc` | Reactive signals driving filtering and ascending/descending case-insensitive sort. |
| `filtered_rows` | `Computed` list derived by `compute_rows()` and auto-disposed on unmount. |

## Virtualization (`kiranaui.virtual_grid`)

### `VirtualGrid(Element)`

Mounts only `O(visible)` rows plus `overscan` using dynamic top and bottom spacers, destroying off-screen row subtrees immediately on scroll.

```kirana
VirtualGrid(
    app,
    total_sig,
    columns: int,
    row_height: int,
    viewport_height: int,
    gap: int,
    render_item_fn,
    overscan: int = 1,
    on_visible_range = none
)
```

| Parameter / Method | Description |
| :--- | :--- |
| `total_sig` | Reactive `Signal`/`Computed` yielding total item count. |
| `columns` | Columns per row (defaults to `4` if `<= 0`). |
| `row_height` | Fixed row height in logical pixels (defaults to `180` if `<= 20`). |
| `viewport_height` | Visible scroll viewport height in pixels (defaults to `600` if `<= 100`). |
| `gap` | Pixel gap between grid columns and rows. |
| `render_item_fn` | Callback `(index: int) -> Node \| Element`. |
| `overscan` | Extra rows mounted above and below viewport (default `1`). |
| `on_visible_range` | Optional callback `(first_index: int, last_index: int)` invoked after window sync. |
| `set_columns(cols: int) -> self` | Updates column count (clamped `>= 1`) and redraws visible rows. |
| `scroll_to_index(index: int) -> self` | Jumps vertical scroll offset to align `index`'s row at the top. |
| `refresh() -> self` | Invalidates cached range key and forces visible rows to rebuild. |

## Core Charts & KPIs (`kiranaui.charts`)

| Widget | Constructor Signature | Interactive State & `test_id`s |
| :--- | :--- | :--- |
| `LineChart` | `LineChart(app, title, labels_src, values_src, color="#6366f1", filled=true, height=220, css="", on_select=none)` | `filled_sig`, `hover_idx`, `selected_idx`, `zoomed`; `test_id`s: `line-chart-readout`, `line-chart-mode`, `line-chart-zoom`, `line-chart-canvas`. `on_select(idx, label, value)`. |
| `BarChart` | `BarChart(app, title, labels_src, values_src, color="#10b981", height=220, css="", on_select=none)` | `hover_idx`, `selected_idx`; `test_id`s: `bar-chart-readout`, `bar-chart-canvas`. `on_select(idx, label, value)`. |
| `DonutChart` | `DonutChart(app, title, slices_src, center_label="", size=190, css="")` | `active_idx`; legend rows have `test_id="donut-legend-{i}"`. `slices_src`: `[[label, value, hex], ...]`. |
| `Sparkline` | `Sparkline(app, values_src, color="#6366f1", height=44, css="")` | Compact shaded trend line; requires at least 2 points. |
| `KpiCard` | `KpiCard(app, title, value_src, delta_text, tone, icon_name, spark_values, color="#6366f1")` | Combines heading, icon, value, semantic `Badge`, and 40px `Sparkline`. |

## Extended Charts (`kiranaui.charts_advanced`)

| Widget | Constructor Signature | Data Format & Notes |
| :--- | :--- | :--- |
| `HorizontalBarChart` | `HorizontalBarChart(app, title, labels_src, values_src, color="#38bdf8", height=210, css="")` | Ranked horizontal bars (`test_id="hbar-chart-canvas"`). |
| `StackedBarChart` | `StackedBarChart(app, title, labels_src, series_src, height=215, css="")` | `series_src`: list of `{"name": str, "color": hex, "values": list[num]}`. |
| `ScatterChart` | `ScatterChart(app, title, points_src, color="#f43f5e", height=215, css="")` | `points_src`: `[x, y]` or `[x, y, radius, hex, label]` (`test_id="scatter-chart-canvas"`). |
| `GaugeChart` | `GaugeChart(app, title, value_src, max_val=100, subtitle="System Load", size=180, css="")` | 240-degree arc (`<65%` `#10b981`, `<85%` `#f59e0b`, `>=85%` `#ef4444`). |
| `HeatmapChart` | `HeatmapChart(app, title, row_labels, col_labels, matrix_src, height=210, css="")` | `matrix_src`: 2D numeric matrix `[row][col]` with 4-tier color ramp. |
| `PieChart` | `PieChart(app, title, slices_src, size=175, css="")` | Solid pie chart with hoverable side legend (`slices_src`: `[[label, value, hex], ...]`). |

## Low-Level Canvas Command Builders (`chart_draw`, `chart_draw_extra`)

Pure functions returning semicolon-delimited normalized `(0..1000)` command strings for `NODE_CANVAS`:
- `kiranaui.chart_draw`: `max_num(vals) -> float`, `build_line_cmds(labels, values, color, filled, hover_idx, selected_idx) -> str`, `build_bar_cmds(labels, values, color, hover_idx, selected_idx) -> str`, `build_donut_cmds(slices, center_text, active_idx) -> str`, `build_spark_cmds(values, color) -> str`.
- `kiranaui.chart_draw_extra`: `build_hbar_cmds(labels, values, color, active) -> str`, `build_stacked_bar_cmds(labels, series_list, active) -> str`, `build_scatter_cmds(points, color, active) -> str`, `build_gauge_cmds(val, max_v, label) -> str`, `build_heatmap_cmds(row_labels, col_labels, matrix, active_r, active_c) -> str`, `build_pie_cmds(slices, active_idx) -> str`.

## Media & Studio Viewports (`kiranaui.media`, `kiranaui.viewport`)

### `Image(Element)` (`kiranaui.media`)

```kirana
Image(app, path: str = "", css: str = "width: 100%; height: 200px; border-radius: 10px;")
```

- `load_file(path: str) -> bool`: Decodes PNG/JPEG/BMP/GIF via `stb_image`.
- `upload_frame(rgba_buf, width: int, height: int) -> bool`: Uploads packed `width * height * 4` RGBA8 bytes.

### `VideoPlayer(Element)` and `generate_demo_video_frame` (`kiranaui.media`)

```kirana
VideoPlayer(app, title: str = "Media Stream", duration_sec: int = 120, height: int = 230, frame_provider = none, css: str = "")
generate_demo_video_frame(frame_idx: int, w: int = 160, h: int = 90)
```

- Signals: `playing`, `position`, `volume`, `muted`, `speed_idx` (`"1.0x"`, `"1.5x"`, `"2.0x"`, `"0.5x"`).
- Methods: `render_current_frame()`, `toggle_play()`, `step_frame()` (+5s wrapping past `duration`), `cycle_speed()`, `push_frame(rgba_buf, width, height) -> bool`.
- `frame_provider(pos_sec)` returns `[rgba_buf, width, height]` or `none`.
- `test_id`s: `video-screen`, `video-play-btn`, `video-time-lbl`, `video-speed-btn`.

### `SyncViewportGroup` & `ImageViewport(Element)` (`kiranaui.viewport`)

```kirana
SyncViewportGroup(app)
ImageViewport(app, width: int = 640, height: int = 420, sync_group = none, title: str = "")
```

- **`SyncViewportGroup` signals:** `zoom` (`100`), `pan_x` (`0`), `pan_y` (`0`), `split_on` (`false`), `split_pct` (`50`).
- **`SyncViewportGroup` methods:** `zoom_in()` (+25%, clamped `100..600`), `zoom_out()` (-25%, resets pan at `<= 100%`), `reset_view()`, `focus_point(nx_pct, ny_pct, zoom_pct=200)` (clamped `25..400`), `toggle_split()`, `set_split(pct)` (clamped `5..95`).
- **`ImageViewport` methods:** `set_title(txt) -> self`, `load_file(path) -> bool`, `upload_rgba(w, h, rgba_buf) -> bool`, `set_faces(face_list: list) -> self` (each dict: `{"x", "y", "w", "h", "sharp", "eyes_open"}`), `on_native_transform()`, `on_overlay_click()`, `render_hud()`.
