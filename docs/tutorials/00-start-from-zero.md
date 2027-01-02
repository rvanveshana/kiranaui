# Tutorial 0: Start From Zero — Learn KiranaUI Step by Step

Never built a desktop UI before? Start here. This guide explains every building block of KiranaUI from scratch — windows, layouts, styling, reactive state, events, lists, and keyboard shortcuts — using small, complete programs you can run immediately.

## 1. What Is KiranaUI?

When you build a desktop program in KiranaLang, your code needs a way to draw text, buttons, inputs, images, and charts in a real OS window and react when a user clicks or types.

KiranaUI handles that directly in native code:
- **No browser or WebView**: It does not bundle Chromium or HTML engines. A typical KiranaUI app uses ~11–24 MB of RAM and **0.0% CPU** when idle.
- **Simple mental model**: You build a **tree of UI nodes** (boxes, text, buttons, inputs), style them with familiar **CSS properties**, and connect them to **Signals** so the UI updates automatically whenever your data changes.

```mermaid
flowchart LR
    State["Your Data (Signals)"] -->|"auto updates"| Tree["UI Node Tree (Boxes, Text, Buttons)"]
    Tree -->|"Flexbox / Grid"| Layout["Exact Pixel Coordinates"]
    Layout -->|"Dirty-Rect Paint"| Screen["Native Desktop Window"]
    Screen -->|"Clicks & Keys"| State
```

## 2. Your Very First Window (5 Lines of Code)

Every KiranaUI program follows the same three steps:
1. Create an `App("Title", width, height, theme)` inside a `with` block (so native resources are always cleaned up automatically).
2. Build a root UI node and pass it to `app.mount(root)`.
3. Call `app.run()` to open the window and wait for user interaction.

```kirana
# kirana: language=en
from kiranaui import App

with App("Hello KiranaUI", 480, 260, "dark") as app:
    root = app.box("width: 100%; height: 100%; align-items: center; justify-content: center; background: var(--bg);")
    root.add(app.text("Hello, Desktop World!", "font-size: 24px; font-weight: bold; color: var(--text);"))
    app.mount(root)
    app.run()
```

### What each piece means
- `app.box(...)`: A rectangular container that holds other nodes. Think of it like a tray that arranges widgets inside it.
- `.add(child)`: Places one node inside another, building a parent-child tree.
- `var(--bg)` and `var(--text)`: **Theme variables** automatically provided by `"dark"`, `"light"`, `"studio"`, or `"emerald"` themes. Using variables means switching themes recolors your entire app in one line.

## 3. Understanding Layouts: Row, Column, and CSS Grid

You never have to manually calculate `x` and `y` pixel coordinates for every button. Instead, KiranaUI computes positions for you using **Flexbox** (`Row` and `Column`) and **CSS Grid**.

![KiranaUI Layout Visual Guide](../assets/ui_flexbox_grid_guide.png)

### The 4 layout rules you will use 95% of the time

| Layout Need | Widget / CSS | What It Does |
| :--- | :--- | :--- |
| Stack items **side by side** | `Row(app, [...], "gap: 10px;")` | Places children left-to-right with `10px` spacing between them. |
| Stack items **top to bottom** | `Column(app, [...], "gap: 12px;")` | Places children vertically with `12px` spacing between them. |
| Push left & right items apart | `"justify-content: space-between;"` | Spreads children across the full available width (great for toolbars and headers). |
| Make one panel fill remaining space | `"flex: 1;"` | Expands that child to absorb all leftover width (in a `Row`) or height (in a `Column`). |
| Uniform multi-column cards | `"display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px;"` | Splits space into 3 equal-width columns automatically. |

Here is a complete runnable layout example:

```kirana
# kirana: language=en
from kiranaui import App
from kiranaui.components import Row, Column, Card, Heading, Text

with App("Layout Basics", 720, 420, "studio") as app:
    header = Row(app, [
        Heading(app, "My App", 18),
        Text(app, "Status: Online", "font-size: 13px; color: var(--success);")
    ], "justify-content: space-between; align-items: center; padding: 12px 16px; background: var(--surface); border-radius: 8px;")

    sidebar = Card(app, [
        Heading(app, "Menu", 15),
        Text(app, "Dashboard", "font-size: 13px;"),
        Text(app, "Projects", "font-size: 13px; color: var(--text-muted);"),
        Text(app, "Settings", "font-size: 13px; color: var(--text-muted);")
    ], "width: 180px; padding: 16px; gap: 10px;")

    main_area = Card(app, [
        Heading(app, "Main Content", 18),
        Text(app, "This panel has flex: 1, so it automatically grows when you resize the window.", "font-size: 13px; color: var(--text-muted);")
    ], "flex: 1; padding: 20px; gap: 10px;")

    root = Column(app, [
        header,
        Row(app, [sidebar, main_area], "flex: 1; gap: 14px;")
    ], "width: 100%; height: 100%; padding: 16px; gap: 14px; background: var(--bg);")

    app.mount(root)
    app.run()
```

## 4. Making Your UI Interactive with Signals

Static layouts are nice, but real apps respond to clicks, typing, and toggles. KiranaUI uses **Signals** — reactive containers that know exactly which widgets read them.

![My First Reactive KiranaUI App](../assets/ui_beginner_counter.png)

### How Signals, Computed, and Effects work together

1. **`count = app.signal(0)`** — Stores a mutable value.
   - Read it with `count.get()`.
   - Replace it with `count.set(5)` or transform it with `count.update(lambda c: c + 1)`.
2. **`label = app.computed(lambda: f"Count: {count.get()}")`** — Automatically recalculates only when `count` changes.
3. **`app.effect(lambda: ...)`** — Runs a side effect (such as switching the window theme) whenever any signal read inside it changes.

```kirana
# kirana: language=en
from kiranaui import App
from kiranaui.components import Column, Row, Card, Heading, Text, Badge, Button, Input, Toggle, Divider

with App("My First KiranaUI App", 760, 440, "dark") as app:
    count = app.signal(0)
    name = app.signal("Ananya")
    dark = app.signal(true)

    # Automatically switch between dark and light themes when the toggle flips
    app.effect(lambda: app.set_theme("dark" if dark.get() else "light"))

    counter_card = Card(app, [
        Row(app, [
            Heading(app, "Counter State", 16, "flex: 1;"),
            Badge(app, lambda: f"Count: {count.get()}", "success")
        ], "align-items: center;"),
        Text(app, lambda: f"Hello, {name.get()}! You clicked {count.get()} times.", "font-size: 14px; color: var(--text-muted);"),
        Row(app, [
            Button(app, "+ Increment", lambda: count.update(lambda c: c + 1), "primary"),
            Button(app, "- Decrement", lambda: count.update(lambda c: c - 1), "secondary"),
            Button(app, "Reset", lambda: count.set(0), "outline")
        ], "gap: 10px;")
    ], "flex: 1; padding: 20px; gap: 14px;")

    inputs_card = Card(app, [
        Heading(app, "Live Inputs", 16),
        Text(app, "Your Name", "font-size: 12px; color: var(--text-muted);"),
        Input(app, name, "Type your name..."),
        Divider(app, "margin: 4px 0px;"),
        Toggle(app, dark, "Dark Theme Enabled")
    ], "width: 280px; padding: 20px; gap: 12px;")

    root = Column(app, [
        Heading(app, "My First KiranaUI App", 24),
        Row(app, [counter_card, inputs_card], "gap: 16px; flex: 1;")
    ], "width: 100%; height: 100%; padding: 24px; gap: 18px; background: var(--bg);")

    app.mount(root)
    app.run()
```

> **Why is this fast?** When you click **+ Increment**, only the badge and greeting text update. KiranaUI's **dirty-rect renderer** repaints only the pixels inside those changed widgets instead of redrawing the entire window.

## 5. Handling Clicks, Event Bubbling, and Dynamic Lists

### Stopping parent clicks (`app.stop_propagation()`)

When a button sits inside a clickable card, clicking the button fires the button's `on_click` handler and then **bubbles up** to the card's `on_click` handler. Call `app.stop_propagation()` inside the inner button's handler when you want only the button action to run:

```kirana
card = app.box("padding: 12px; background: var(--surface); border-radius: 8px;")
card.on_click(lambda ev, nid: select_card())

def on_delete(ev, nid):
    app.stop_propagation()  # Do not trigger select_card() on the parent
    delete_card()

del_btn = app.button("Remove").on_click(on_delete)
card.add(del_btn)
```

### Rendering dynamic lists with keyed `For()`

![Keyed List and Form State](../assets/ui_keyed_list_form.png)

Use `For(app, list_signal, render_fn, css, key_fn=...)` to render a list that grows, shrinks, or reorders dynamically. Always pass `key_fn` when items have a unique ID (like `item["id"]`) so KiranaUI reuses existing widgets in place — preserving cursor position and keyboard focus while automatically destroying removed rows:

```kirana
# kirana: language=en
from kiranaui import App
from kiranaui.components import Column, Row, Card, Heading, Badge, Button, Input, Checkbox
from kiranaui.control_flow import For

with App("Keyed Tasks", 720, 420, "dark") as app:
    next_id = [4]
    draft = app.signal("")
    tasks = app.signal([
        {"id": "t1", "title": "Learn Flexbox Row & Column", "done": true},
        {"id": "t2", "title": "Connect Signals to Widgets", "done": false}
    ])

    def add_task():
        txt = draft.peek().strip()
        if txt == "":
            return
        updated = []
        for t in tasks.peek():
            updated.append(t)
        updated.append({"id": "t" + str(next_id[0]), "title": txt, "done": false})
        next_id[0] = next_id[0] + 1
        tasks.set(updated)
        draft.set("")

    def remove_task(tid: str):
        kept = []
        for t in tasks.peek():
            if t["id"] != tid:
                kept.append(t)
        tasks.set(kept)

    def render_row(item, idx):
        done_sig = app.signal(item["done"])
        tid = item["id"]
        return Row(app, [
            Checkbox(app, done_sig, item["title"], "flex: 1;"),
            Button(app, "Remove", lambda: remove_task(tid), "outline")
        ], "align-items: center; padding: 10px 14px; background: var(--surface-2); border-radius: 8px; gap: 10px;")

    list_view = For(app, tasks, render_row, "gap: 10px;", key_fn = lambda item, i: item["id"])

    root = Column(app, [
        Row(app, [
            Heading(app, "My Task List", 22, "flex: 1;"),
            Badge(app, lambda: f"{tasks.get().length()} items", "accent")
        ], "align-items: center;"),
        Row(app, [
            Input(app, draft, "Add a task...", "flex: 1;"),
            Button(app, "Add", add_task, "primary")
        ], "gap: 10px;"),
        Card(app, [list_view], "flex: 1; padding: 16px;")
    ], "width: 100%; height: 100%; padding: 24px; gap: 16px; background: var(--bg);")

    app.mount(root)
    app.run()
```

> **Important beginner tip:** Notice how `add_task` builds a **new list** `updated` and passes it to `tasks.set(updated)`. Mutating the old list in place (`tasks.peek().append(...)`) does not trigger updates because `Signal.set` checks whether the new value is different.

## 6. Keyboard Shortcuts & Studio Controls

![KiranaUI Studio Viewport and Shortcuts](../assets/ui_studio_shortcuts_hud.png)

Attach keyboard shortcuts to any app using `ShortcutManager(app)` — including `Ctrl`, `Shift`, `Alt` combinations and `F1`..`F12` function keys:

```kirana
from kiranaui.studio_widgets import ShortcutManager

keys = ShortcutManager(app)
keys.bind("ctrl+k", lambda: palette_open.set(true))
    .bind("ctrl+shift+z", lambda: redo_edit())
    .bind("alt+left", lambda: navigate_back())
    .bind("f1", lambda: help_open.set(true))
```

## Common Beginner Mistakes (and How to Avoid Them)

1. **Forgetting `width: 100%; height: 100%;` on the root box**: Without it, your background color only covers the minimum height of its children instead of filling the window.
2. **Putting a `flex: 1;` child inside a `Row` without `height` or `align-items: stretch;`**: Remember that `Row` centers children vertically by default. Give image or scroll panels an explicit height (or `height: 100%;` with `align-items: stretch;`) so they fill the full row height.
3. **Mutating a `Signal` list/dict in place**: Always create a fresh list/dict and call `sig.set(new_val)` so KiranaUI knows the signal changed.
4. **Creating raw nodes in a loop without `key_fn` or `clear_destroy()`**: Use `For(..., key_fn=...)` for dynamic lists up to a few hundred rows, or `VirtualGrid` for 1,000 to 1,000,000+ rows.

## Where to Go Next

- [Tutorial 1: Build Your First Desktop App](01-first-desktop-app.md) — Scaffold a full multi-file project with `kirana run cli/main.krn`.
- [Tutorial 2: Interactive Dashboard](02-interactive-dashboard.md) — Charts, tabs, and themes.
- [Performance & Scaling Architecture](../topics/performance-and-scaling.md) — Learn how dirty-rect partial repainting, per-node CSS caching, and generational `NodeId`s keep apps fast at any scale.
