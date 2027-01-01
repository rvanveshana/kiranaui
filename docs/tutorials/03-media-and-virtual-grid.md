# Tutorial 3: Media Studio & VirtualGrid

Build a high-FPS desktop media workspace handling 10,000+ items with `VirtualGrid`, synchronized `ImageViewport` zoom/pan inspection, `ColorPicker`, and `CommandPalette`.

Creative and inspection apps (photo cullers, dataset viewers, medical or CAD browsers) quickly exhaust RAM if they mount thousands of cards eagerly. This tutorial combines KiranaUI's virtualized grid (`kiranaui.virtual_grid`), native zoom/pan viewports (`kiranaui.viewport`), and studio keyboard tooling (`kiranaui.studio_widgets`) into one constant-memory workspace.

![KiranaUI Color Picker, SVG Icons & Media Controls](assets/ui_media_color.jpg)

## Step 1: Virtualize 12,000 Items with `VirtualGrid`

`VirtualGrid` mounts only the rows inside `viewport_height` plus `overscan` buffer rows. Top and bottom spacer boxes preserve accurate scrollbar geometry while off-screen row nodes are destroyed immediately on scroll.

```kirana
# kirana: language=en
from kiranaui import App
from kiranaui.virtual_grid import VirtualGrid
from kiranaui.viewport import SyncViewportGroup, ImageViewport
from kiranaui.studio_widgets import ShortcutManager, CommandPalette, IconBtn
from kiranaui.components import (
    Column, Row, Card, Heading, Text, Badge, Button, Slider,
    ColorPicker, Show, WindowHeader
)

def build_media_studio(app):
    total_items = app.signal(12000)
    cols_sig = app.signal(4)
    selected_idx = app.signal(0)
    visible_range = app.signal("0..16")
    palette_open = app.signal(false)
    accent_hex = app.signal("#14b8a6")
    status_tip = app.signal("Hover toolbar icons or press Ctrl+K for commands")

    # Shared camera syncs zoom/pan and split-curtain across viewports
    cam = SyncViewportGroup(app)
    vp_left = ImageViewport(app, 420, 320, cam, "Original")
    vp_right = ImageViewport(app, 420, 320, cam, "Graded")

    # Optional AI face/focus boxes rendered on the viewport overlay strip
    vp_left.set_faces([
        {"x": 38, "y": 22, "w": 22, "h": 28, "sharp": 0.91, "eyes_open": true}
    ])

    def render_tile(idx: int):
        is_sel = selected_idx.get() == idx
        border_col = "var(--accent)" if is_sel else "var(--border)"
        tile = Card(app, [
            Row(app, [
                Heading(app, f"IMG_{10000 + idx}.CR3", 12, "flex: 1;"),
                Badge(app, "RAW", "info")
            ], "gap: 6px;"),
            Text(app, f"Slot #{idx} — lazily mounted", "font-size: 11px; color: var(--text-muted);"),
            Button(app, "Inspect", lambda: selected_idx.set(idx), "secondary", "padding: 5px 10px; font-size: 11px;")
        ], f"padding: 10px; gap: 6px; height: 100%; border: 1px solid {border_col};")
        return tile

    grid = VirtualGrid(
        app,
        total_items,
        4,      # columns
        126,    # fixed row height (px)
        420,    # viewport height (px)
        10,     # gap (px)
        render_tile,
        2,      # overscan rows above & below
        lambda lo, hi: visible_range.set(f"{lo}..{hi}")
    )

    # Reactively update column count when the zoom slider moves
    app.effect(lambda: grid.set_columns(cols_sig.get()))

    # Global keyboard shortcuts
    keys = ShortcutManager(app)
    keys.bind("ctrl+k", lambda: palette_open.set(not palette_open.get()))
    keys.bind("esc", lambda: palette_open.set(false))
    keys.bind("+", lambda: cam.zoom_in())
    keys.bind("-", lambda: cam.zoom_out())
    keys.bind("0", lambda: cam.reset_view())

    # Icon-first studio toolbar with shared tooltip readout
    toolbar = Row(app, [
        IconBtn(app, "zoom_in", "Zoom In", "+", lambda: cam.zoom_in(), none, status_tip),
        IconBtn(app, "zoom_out", "Zoom Out", "-", lambda: cam.zoom_out(), none, status_tip),
        IconBtn(app, "split", "Toggle Split Curtain", "S", lambda: cam.toggle_split(), cam.split_on, status_tip),
        IconBtn(app, "refresh", "Reset Camera", "0", lambda: cam.reset_view(), none, status_tip),
        Button(app, "Jump to #5000", lambda: grid.scroll_to_index(5000), "secondary", "padding: 6px 10px; font-size: 12px;"),
        Text(app, lambda: f"Window: {visible_range.get()} | Live nodes: {app.live_node_count()}", "font-size: 12px; color: var(--text-muted); flex: 1;"),
        Text(app, "Cols:", "font-size: 12px; color: var(--text-muted);"),
        Slider(app, cols_sig, 2, 6, "width: 110px;")
    ], "gap: 8px; padding: 8px 14px; background: var(--surface); border-bottom: 1px solid var(--border);")

    # Right inspector pane with synchronized compare viewports + ColorPicker
    inspector = Column(app, [
        Row(app, [vp_left, vp_right], "height: 300px; gap: 10px;"),
        ColorPicker(app, accent_hex, "Studio Accent", lambda h: app.set_var("--accent", h))
    ], "width: 460px; gap: 12px; padding: 12px; border-left: 1px solid var(--border);")

    # Ctrl+K command launcher
    palette = CommandPalette(app, palette_open, [
        {"label": "Jump to Asset #5000", "shortcut": "G", "action": lambda: grid.scroll_to_index(5000)},
        {"label": "Jump to Top (#0)", "shortcut": "Home", "action": lambda: grid.scroll_to_index(0)},
        {"label": "Focus Face Region (200%)", "shortcut": "F", "action": lambda: cam.focus_point(49, 36, 200)},
        {"label": "Toggle Split Comparison", "shortcut": "S", "action": lambda: cam.toggle_split()}
    ], lambda q: status_tip.set(f"Search query: {q}"))

    palette_layer = Show(
        app,
        palette_open,
        lambda: Column(app, [palette], "position: absolute; top: 68px; left: 260px; width: 520px; z-index: 900;")
    )

    footer = Row(app, [
        Text(app, status_tip, "font-size: 12px; color: var(--text-muted); flex: 1;"),
        Badge(app, lambda: f"Selected: #{selected_idx.get()}", "accent")
    ], "padding: 6px 14px; background: var(--surface); border-top: 1px solid var(--border);")

    workspace = Row(app, [
        Column(app, [grid], "flex: 1; padding: 12px;"),
        inspector
    ], "flex: 1; align-items: stretch;")

    return Column(app, [
        WindowHeader(app, "Kirana Media Studio", none, none, none, 42, true),
        toolbar,
        workspace,
        footer,
        palette_layer
    ], "width: 100%; height: 100%; background: var(--bg);")

def main():
    with App("Kirana Media Studio", 1220, 780, "studio") as app:
        app.mount(build_media_studio(app))
        app.run()

main()
```

## Step 2: Load Real Images or Stream RGBA Frames

Both `Image` (`kiranaui.media`) and `ImageViewport` (`kiranaui.viewport`) accept either disk files (PNG, JPEG, BMP, GIF via embedded `stb_image`) or raw packed RGBA8 byte buffers:

```kirana
# Load from disk (supports UTF-8 / Indic file paths on Windows via _wfopen)
vp_left.load_file("assets/raw_frame.jpg")
vp_right.load_file("assets/graded_frame.jpg")

# Or stream an RGBA8 byte buffer directly from a decoder or procedural pipeline
vp_left.upload_rgba(640, 480, rgba_buf)
```

When an image or video node is unmounted or destroyed (including off-screen tiles recycled by `VirtualGrid`), the Zig core frees its `media_rgba` buffer immediately.

## Step 3: Verify Constant Node Count on 10,000+ Scroll Jumps

Check that `VirtualGrid` mounts only `O(visible)` nodes regardless of collection size using `TestDriver`:

```kirana
from kiranaui.testing import TestDriver

d = TestDriver(app)
d.render()
nodes_at_top = app.live_node_count()

grid.scroll_to_index(9500)
d.render()
nodes_at_9500 = app.live_node_count()

# Both counts remain small and roughly equal!
print(f"Nodes at #0: {nodes_at_top}, Nodes at #9500: {nodes_at_9500}")
```

## Key Performance Practices for Large Media Grids

- **Keep `row_height` fixed and accurate:** `VirtualGrid` computes `stride = row_height + gap` to size top/bottom spacers without measuring off-screen rows.
- **Tune `overscan` conservatively (`1` or `2`):** Overscan eliminates blank flashes during rapid wheel scrolling without multiplying live node counts.
- **Call `grid.refresh()` only when cell styling depends on external state:** If only the total item count changes, updating `total_sig` triggers `sync_window()` automatically.

## Next Steps

- See every method and prop on `VirtualGrid`, `ImageViewport`, `Image`, `VideoPlayer`, and `HistogramView` in [Data, Charts, and Media Reference](../reference/widgets-data-charts-and-media.md).
- Learn how the native engine recycles node IDs and pixel buffers in [Architecture and Rendering Pipeline](../topics/architecture-and-rendering.md).
- Test scrolling and clipping headlessly in [Test UI Headlessly](../how-to/test-ui-headlessly.md).
