# KiranaUI Studio Widgets & Virtualization (v0.5)

KiranaUI v0.5 introduces professional creative-studio primitives engineered for **10,000+ item galleries**, **synced multi-up image comparison**, **live vector histograms**, and **keyboard-first workflows**—without sacrificing KiranaUI's ~11 MB RAM footprint.

## 1. `VirtualGrid` (`kiranaui.virtual_grid`)

Rendering 10,000 thumbnail cards naively creates 50,000+ UI nodes and consumes gigabytes of RAM. `VirtualGrid` maintains **O(visible)** live nodes:

- Tracks container scroll offset via native `kui_node_get_scroll` / `kui_node_set_scroll` and `on_change` scroll events.
- Renders only visible rows plus configurable `overscan` rows inside CSS Grid row bands (`grid-template-columns: N`), padding above/below with exact spacer boxes.
- Destroys off-screen row subtrees cleanly on scroll so memory stays completely flat (`~83` live nodes for 10,000 items).

## 2. `ImageViewport` & `SyncViewportGroup` (`kiranaui.viewport`)

Built for photography, CAD, and medical/inspection apps:
- **Synchronized Pan & Zoom**: Share one `SyncViewportGroup(app)` across 2–4 `ImageViewport` instances so zooming to 225% (`focus_point(nx, ny, 225)`) or panning locks every candidate frame together.
- **Before / After Split Curtain**: Toggle `sync.toggle_split()` to compare original vs. graded frames interactively.
- **Zero-Copy RGBA Upload**: `viewport.upload_rgba(w, h, rgba_buf)` uploads native buffers straight into the viewport image node with zero disk I/O.

## 3. Studio Chrome & Widgets (`kiranaui.studio_widgets`)

| Widget / Helper | Purpose |
| :--- | :--- |
| **`"studio"` Theme** | Color-accurate neutral dark charcoal palette (`#0d0e11` canvas, `#15171c` surfaces) that never tints photo perception |
| **`ShortcutManager`** | Global single-key (`G`, `V`, `C`, `S`, `X`, `Left`/`Right`, `Esc`) and chord (`Ctrl+K`) dispatch via native `kui_app_on_key` |
| **`IconBtn`** | 34×34 SVG icon button for 48px VS Code/Lightroom-style activity rails with live tooltip signal and active pill state |
| **`CommandPalette`** | Instant filterable `Ctrl+K` command launcher + custom semantic-search callback |
| **`HistogramView`** | 64-bin translucent RGB + Luma vector histogram rendered via `NODE_CANVAS` (`svg()` vector commands) |
| **Native OS Dialogs** | `app.pick_folder(title)` (`SHBrowseForFolderW`) and `app.pick_file(title)` (`GetOpenFileNameW`) + `app.wakeup()` |
