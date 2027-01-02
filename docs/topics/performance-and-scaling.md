# Performance and Scaling Architecture

KiranaUI is engineered so desktop applications stay responsive, minimal in memory, and free of artificial limits — whether you are building a lightweight utility or a 100,000-photo native studio tool.

This topic explains every subsystem responsible for KiranaUI's speed, memory safety, and scalability, along with practical guidelines for choosing the right API for your workload.

## 1. Dirty-Rect Partial Repainting & Partial GDI Blitting

Redrawing every pixel of a 4K window (`3840 x 2160 x 4 = 33 MB`) whenever a single button hovers or a slider moves wastes CPU and memory bandwidth. KiranaUI avoids full-frame repaints by tracking **exact damaged rectangles** through the scene tree and all the way to the OS framebuffer blit.

```mermaid
flowchart LR
    Mut["Mutation (hover, text, slider, media pan)"] --> Mark["tree.markNodeVisualDirty(id)\nUnions prev_rect + visualBounds()"]
    Mark --> Lay["Layout Pass\nMarks old + new bounds if any node moved"]
    Lay --> Paint["renderTreeRegion(dirty_rect)\nClears & repaints only overlapping nodes"]
    Paint --> Blit["Win32 presentBgraRect(rx, ry, rw, rh)\nBlits only the damaged sub-rect"]
```

### How dirty tracking stays pixel-accurate
- **Visual bounds include shadows and borders:** Every node computes `visualBounds()`, expanding its layout box by its drop-shadow offset and blur radius so shadow edges never leave artifacts behind.
- **Previous-frame geometry (`prev_rect`):** When a node moves, resizes, hides, or is destroyed, KiranaUI unions both its **old** visual bounds and its **new** visual bounds into `tree.dirty_rect`.
- **Automatic full-repaint fallback:** Window resizes, DPI/scale changes, theme variable updates (`set_var`), and framebuffer format switches automatically call `tree.invalidateFullRepaint()`.
- **Byte-for-byte verified:** KiranaUI's engine test suite asserts that an incremental dirty-rect repaint matches a forced full-viewport repaint **every single RGBA byte**.

## 2. Per-Node CSS Caching (`style_dirty`)

Parsing inline CSS strings (`display`, `flex`, `box-shadow`, `linear-gradient`, `var(--token)`) for thousands of unchanged nodes on every interaction would bottleneck large UIs.

- Every `Node` carries a `style_dirty: bool` flag.
- Only the specific node whose CSS string or pseudo-state (`hover`, `active`, `focus`) changed gets marked `style_dirty = true`.
- Unchanged siblings skip CSS parsing completely during `recomputeAllStyles()`.
- Calling `app.set_var("--accent", ...)` calls `tree.markAllStylesDirty()` so theme switches cascade cleanly to every node that uses CSS variables.

## 3. Generational `NodeId`s & Safe Slot Recycling

Dynamic views (`PageRouter`, `Show`, `For`, `CommandPalette`, `VirtualGrid`) create and destroy nodes repeatedly. KiranaUI recycles freed node slots in `O(1)` time via a free list (`tree.free_slots`) while eliminating use-after-free / ABA bugs:

- Each `NodeId` is a **46-bit positive integer** (bit-exact in both 48-bit Kirana VM integers and 64-bit AOT):
  - **Low 24 bits**: 1-based slot index (up to 16.7 million concurrent live nodes).
  - **Upper 22 bits**: per-slot generation counter (4.19 million reuses per slot before wrap).
- When a node is destroyed via `Node.destroy()` or `Node.clear_destroy()`, its slot's `media_rgba` buffer is freed immediately, its generation increments, and its slot returns to `free_slots`.
- Any stale handle holding the old `NodeId` fails the generation check in `tree.get(id)` and safely resolves to `null` — even after the slot is reused for a brand-new node.

## 4. Zero Hardcoded Scaling Caps

KiranaUI avoids fixed compile-time ceilings on user content:

| Subsystem | Scaling Strategy |
| :--- | :--- |
| **Flexbox children per container** | Fast zero-allocation stack path for `<= 128` children; automatically spills to a heap slice via `tree.allocator` for any larger count while staying strictly $O(N)$. |
| **Z-index overlays (`z-index > 0`)** | Dynamically collected into an `ArrayListUnmanaged(NodeId)` — supports arbitrarily many stacked modals, tooltips, menus, and popovers. |
| **C-ABI text & JSON returns** | Per-`App` growable `text_buf` and `json_buf` buffers replace fixed static buffers, returning arbitrarily large textarea contents or tree dumps without truncation or cross-window races. |
| **Media frame uploads** | Stateless `kui_media_upload_frame` (and `Node.upload_frame`) supports frames up to `16384 x 16384` with checked integer overflow math. |
| **TrueType glyph atlas** | Bounded by a **8 MB byte-budget LRU cache** (`FontEngine.max_cache_bytes`). When full, only the oldest 25% of glyphs (by `last_used` tick) are evicted instead of wiping the entire cache and causing a frame hitch. |
| **Multi-window Win32 state** | Every `Win32Window` stores its state per-`HWND` in `GWLP_USERDATA` (zero process-global window state), enabling independent multi-window apps with isolated event queues, DPI scales, and pointer capture. |

## 5. Choosing the Right List Strategy

Picking the right rendering primitive keeps both RAM and layout time flat as data grows:

| Item Count | Recommended Primitive | Why |
| :--- | :--- | :--- |
| **1 – 20 static items** | `For(app, items, render_fn)` | Simplest code; negligible rebuild cost. |
| **5 – 500 interactive/editable items** | `For(app, items, render_fn, css, key_fn=...)` | Reuses native `NodeId`s by key so inputs keep cursor/focus and callbacks stay attached across reorders and insertions. |
| **500 – 1,000,000+ items** | `VirtualGrid` (`kiranaui.virtual_grid`) | Mounts only the visible viewport window + overscan rows (`O(visible)` live nodes, ~80 nodes even for 100,000 items). |

### Example: Keyed `For()` vs. `VirtualGrid`

```kirana
# Keyed For() — preserves focus and node identity on reorder
rows_view = For(
    app,
    tasks_sig,
    lambda item, idx: Input(app, item["title_sig"]),
    "gap: 8px;",
    key_fn = lambda item, idx: item["id"]
)

# VirtualGrid — constant O(visible) memory for 100,000 photos
grid = VirtualGrid(
    app,
    total_count_sig,
    columns = 4,
    row_height = 180,
    viewport_height = 720,
    gap = 10,
    render_item = lambda idx: build_photo_tile(app, idx)
)
```

## 6. Leak-Free Callbacks & Lifecycle Hygiene

- **Automatic callback replacement:** Calling `node.on_click(fn2)` (or `on_change`, `on_hover`, `on_submit`, `on_focus`, `on_blur`, `on_context_menu`, `app.on_global_key`, `app.on_close_request`) automatically unregisters the previous callback ID from `app.registry.handlers`.
- **Safe detachment:** `parent.remove(child)` removes `child` from `parent`'s internal child tracker without releasing `child`'s handles, so re-parented nodes keep working even if the old parent later calls `clear_destroy()`.
- **Idempotent teardown:** `app.destroy()` is guarded by an internal `_destroyed` flag, so calling it manually and exiting a `with App(...) as app:` block never double-frees native memory.
- **0.0% idle CPU:** Keep `app.on_tick(...)` registered only while an animation or background poller actually runs; call `app.off_tick(...)` when idle to return immediately to `INFINITE` OS event waiting, and use `app.wakeup()` from worker threads to trigger a single frame refresh on demand.

## Related Documentation

- [Tutorial 0: Start From Zero](../tutorials/00-start-from-zero.md)
- [Architecture and Rendering Pipeline](architecture-and-rendering.md)
- [How to Manage Reactive State](../how-to/manage-reactive-state.md)
