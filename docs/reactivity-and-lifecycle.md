# Reactivity & Component Lifecycle

KiranaUI uses a **fine-grained reactive architecture** modeled on **SolidJS `createRoot`** and **Angular Signals** — completely eliminating Virtual DOM diffing and full-tree re-renders. When a `Signal` changes, only the specific native node property or structural branch subscribed to that signal updates.

Combined with KiranaUI's OOP **`Element`** and **`OverlayElement`** base classes and automatic `node.on_dispose(...)` hooks on every built-in widget, every reactive `Effect`, `Computed`, and FFI callback is deterministically cleaned up on unmount — preventing stale subscriptions and keeping memory flat across long-running sessions.

---

## Scoped Reactive Runtime (`ReactiveRoot`)

Every `App` owns an isolated `ReactiveRoot` (`app.reactive`) with zero global mutable state. You can also create standalone roots for unit tests or background services with `create_root()` from `kiranaui.reactive`:

```kirana
from kiranaui.reactive import create_root

rt = create_root()
count = rt.signal(1)
doubled = rt.computed(lambda: count.get() * 2)
rt.effect(lambda: print(f"count={count.get()}, doubled={doubled.get()}"))
count.set(5)   # prints: count=5, doubled=10
rt.dispose()   # disposes all effects and computed graphs cleanly
```

Inside a desktop app, call the convenience methods directly on `app`: `app.signal()`, `app.computed()`, `app.effect()`, `app.batch()`, `app.provide()`, and `app.inject()`.

---

## Signals (`Signal`)

A `Signal` holds a reactive value. Reading it with `.get()` inside an `Effect` or `Computed` automatically subscribes the active observer; calling `.set()` or `.update()` notifies subscribers only when `next_val != current`.

### `Signal` API Reference

| Method | Signature | Description |
| :--- | :--- | :--- |
| `get` | `sig.get()` | Returns the current value and **subscribes** the active observer (`Effect`/`Computed`), if any. |
| `peek` | `sig.peek()` | Returns the current value **without** creating a reactive dependency. |
| `set` | `sig.set(next_val)` | Updates the value and notifies subscribers if `next_val != current`. |
| `set_silent` | `sig.set_silent(next_val)` | Overwrites the stored value without notifying subscribers. |
| `update` | `sig.update(updater)` | Computes `next_val = updater(current)` and calls `sig.set(next_val)`. |

```kirana
count = app.signal(0)
items = app.signal(["Design", "Build"])

# Functional update
count.update(lambda n: n + 1)

# Updating collections: construct a new list so Signal.set() detects the change
next_items = []
for item in items.peek():
    next_items.append(item)
next_items.append("Ship")
items.set(next_items)
```

> **Collection Updates:** `Signal.set()` checks `self._value == next_val`. Always pass a new list or dictionary rather than mutating the existing container in place.

---

## Derived State (`Computed`)

`Computed` derives a read-only reactive value from one or more signals. It recomputes automatically when any dependency changes, and downstream observers re-run only when the derived output changes.

| Method | Signature | Description |
| :--- | :--- | :--- |
| `get` | `comp.get()` | Reads the derived value and subscribes the active observer. |
| `peek` | `comp.peek()` | Reads the derived value without subscribing. |
| `dispose` | `comp.dispose()` | Permanently stops recomputation and removes the effect from `ReactiveRoot`. |

```kirana
price = app.signal(49)
qty = app.signal(3)
tax_rate = app.signal(18)

subtotal = app.computed(lambda: price.get() * qty.get())
total_label = app.computed(lambda: f"Total: ${subtotal.get() + (subtotal.get() * tax_rate.get()) // 100}")

summary = Text(app, total_label, "font-size: 16px; font-weight: bold;")
```

---

## Side Effects (`Effect`), `batch()`, `untrack()`, and `on_cleanup()`

### `Effect`

An `Effect` runs immediately on creation, dynamically records every `Signal` / `Computed` read via `.get()`, and re-runs whenever those dependencies change. Dependencies are re-tracked on every run, so signals read only in inactive branches are automatically unsubscribed.

```kirana
theme = app.signal("dark")
eff = app.effect(lambda: app.set_theme(theme.get()))

# Stop watching and remove from ReactiveRoot._effects:
eff.dispose()
```

### Safety Guards Built Into `ReactiveRoot`

- **Automatic Registry Pruning**: Calling `eff.dispose()` or `comp.dispose()` immediately removes the disposed instance from `ReactiveRoot._effects`, so long-running apps never accumulate dead effect objects.
- **Cycle Protection (1,000-Iteration Flush Cap)**: If a buggy effect mutates its own dependency in an infinite loop during `batch()` flushing, `ReactiveRoot._flush()` aborts after 1,000 iterations and reports the error through `report_error()`.
- **No Silent Error Swallowing**: Unhandled exceptions inside effects are forwarded to `app.on_error(handler)` if registered, or logged clearly to stdout (`[KiranaUI] unhandled reactive error: ...`) so bugs never vanish silently.

### `batch(fn)` — Atomic Multi-Signal Updates

Wrapping multiple `.set()` calls inside `app.batch(fn)` deduplicates and defers dependent effects so they flush once when the outermost batch finishes. Nested batches are supported.

```kirana
def reset_filters():
    query.set("")
    category.set("all")
    page.set(1)

app.batch(reset_filters)
```

### `untrack(fn)` — Reading Signals Without Subscribing

Use `app.reactive.untrack(fn)` (or `sig.peek()`) inside an `Effect` when you need a signal's current value without subscribing to future updates:

```kirana
selected_id = app.signal(1)
audit_prefix = app.signal("[STUDIO]")

def log_selection():
    prefix = app.reactive.untrack(lambda: audit_prefix.get())
    print(f"{prefix} Selected item #{selected_id.get()}")

app.effect(log_selection)
# Changing audit_prefix will NOT re-run log_selection; changing selected_id WILL.
```

### `on_cleanup(fn)` — Deterministic Side-Effect Teardown

Register cleanup logic inside a running effect via `app.reactive.on_cleanup(fn)`. Cleanups execute right before the effect re-runs and when the effect is disposed:

```kirana
active_doc = app.signal("notes.md")

def watch_doc():
    doc = active_doc.get()
    print(f"Opened lock on {doc}")
    app.reactive.on_cleanup(lambda: print(f"Released lock on {doc}"))

eff = app.effect(watch_doc)
active_doc.set("spec.md")  # Prints "Released lock on notes.md", then "Opened lock on spec.md"
eff.dispose()              # Prints "Released lock on spec.md"
```

### Resolving Static or Reactive Props (`read_reactive`)

When building custom widgets, call `read_reactive(val)` from `kiranaui.reactive` so callers can pass a plain value, a `Signal`, a `Computed`, or a zero-argument `lambda`:

```kirana
from kiranaui.reactive import read_reactive

resolved = read_reactive(prop_value)
```

---

## Dependency Injection (`provide()` & `inject()`)

Share stores, services, or config across deeply nested pages without prop-drilling:

```kirana
# Root shell setup
store = app.provide("studio_store", StudioStore(app))
app.provide("api_base", "http://127.0.0.1:8080")

# Deeply nested view
def build_settings_page(app):
    st = app.inject("studio_store")
    api = app.inject("api_base", "http://localhost:8000")
    return Text(app, lambda: f"Endpoint: {api} | Theme: {st.theme.get()}")
```

---

## OOP Component Lifecycle: `Element` & `OverlayElement`

Every rich widget in KiranaUI (`WindowHeader`, `TabBar`, `PageRouter`, `DataTable`, `ColorPicker`, `ModalDialog`, `Spinner`, `VirtualGrid`, all 9 charts) inherits from **`Element`** (`kiranaui.element`).

### Lifecycle Execution Flow

```text
MyWidget(app, ...)
  ├── super.__init__(app, root_node)
  │     ├── Registers root_node.on_dispose(unmount_lifecycle)
  │     └── Calls on_init()
  │
  ├── Attached to live tree (app.mount() / parent.add() / PageRouter / Show / For)
  │     └── mount_lifecycle()  ──▶  sets mounted = true
  │                            ──▶  calls on_mount()
  │                            ──▶  recursively mounts child Elements
  │
  ├── Reactive updates while mounted
  │     └── track_effect(...)  ──▶  updates nodes / calls on_update()
  │
  └── Unmounted / Disposed (dispose() / root.destroy() / PageRouter route switch)
        └── unmount_lifecycle() ──▶ recursively unmounts child Elements
                                ──▶ disposes ALL tracked Effects (0 leaks)
                                ──▶ sets mounted = false
                                ──▶ calls on_unmount() (e.g. Spinner.off_tick())
                                ──▶ unregisters FFI callbacks & recycles Zig node IDs
```

### `Element` API Reference

| Method | Signature | Description |
| :--- | :--- | :--- |
| `on_init` | `def on_init():` | Runs once at the end of `super.__init__(app, root_node)` before mounting. |
| `on_mount` | `def on_mount():` | Runs once when the element enters the live UI tree (idempotent). |
| `on_update` | `def on_update():` | Hook called when reactive presentation state updates (used by `OverlayElement`). |
| `on_unmount` | `def on_unmount():` | Runs after child elements and tracked effects are disposed during teardown. |
| `track_effect` | `self.track_effect(fn) -> Effect` | Creates a reactive effect **owned by this element** and auto-disposed on unmount. |
| `add` | `self.add(child) -> self` | Appends a `Node` or child `Element` (auto-propagating `mount_lifecycle()`). |
| `node` | `self.node() -> Node` | Returns the underlying native `Node` backing this element. |
| `dispose` | `self.dispose()` | Destroys the root native node and runs deterministic unmount cleanup. |
| Styling & Events | `.style()`, `.hover_style()`, `.active_style()`, `.focus_style()`, `.test_id()`, `.drag_region()`, `.on_click()`, `.on_hover()`, `.on_context_menu()` | Fluent chainable wrappers delegated to `self.root`. |

> **Best Practice:** Inside custom `Element` subclasses, always use `self.track_effect(fn)` instead of raw `app.effect(fn)`. Inside functional widget helpers returning a `Node`, bind `node.on_dispose(lambda: eff.dispose())` so unmounted nodes never touch recycled native `NodeId`s. All built-in KiranaUI widgets already do this automatically.

### Building a Custom Reusable `Element`

```kirana
from kiranaui.element import Element
from kiranaui.layout import Card, Row
from kiranaui.feedback import Heading, Badge
from kiranaui.inputs import Button

class CounterCard(Element):
    def __init__(app, title: str, initial: int = 0):
        self.title = title
        self.count = app.signal(initial)
        super.__init__(app, Card(app, [], "padding: 18px; gap: 12px;"))

    def on_init():
        self._badge = Badge(self.app, "", "accent")
        self.add(Row(self.app, [
            Heading(self.app, self.title, 16, "flex: 1;"),
            self._badge
        ], "gap: 8px;"))
        self.add(Row(self.app, [
            Button(self.app, "-1", lambda: self.count.update(lambda n: n - 1), "outline"),
            Button(self.app, "+1", lambda: self.count.update(lambda n: n + 1), "primary")
        ], "gap: 8px;"))
        # Disposed automatically when CounterCard unmounts!
        self.track_effect(lambda: self._badge.text(f"Count: {self.count.get()}"))

    def on_mount():
        print(f"CounterCard '{self.title}' mounted")

    def on_unmount():
        print(f"CounterCard '{self.title}' cleaned up")
```

### `OverlayElement` — Reactive Show/Hide Overlays

`OverlayElement(app, root_node, open_sig=none, visible_css="")` extends `Element` for modals, drawers, and popovers. Toggling `open_sig` automatically switches between `visible_css` (calling `on_update()`) and `"display: none;"`.

| Method / Property | Description |
| :--- | :--- |
| `self.open_sig` | Boolean `Signal` controlling overlay visibility. |
| `is_open() -> bool` | Reads `self.open_sig.get()`. |
| `show()` / `hide()` / `toggle_open()` | Fluent state mutators returning `self`. |

---

## Structural Control Flow: `Show` and `For`

Imported from `kiranaui.control_flow` (or `kiranaui.components`), `Show` and `For` dynamically mount and tear down UI subtrees in response to signals — deterministically destroying previous native nodes and disposing previous `Element`s (and disposing their own tracking effect when unmounted).

### `Show` — Conditional Branch Rendering

```kirana
Show(app, when_fn, render_fn, fallback_fn = none, css: str = "")
```

```kirana
from kiranaui.components import Show, Card, Text, Alert

is_logged_in = app.signal(false)
user_name = app.signal("Ravikirana")

panel = Show(
    app,
    is_logged_in,
    lambda: Card(app, [Text(app, lambda: f"Signed in as {user_name.get()}")]),
    lambda: Alert(app, "Guest Mode", "Sign in to sync your studio workspace.", "info")
)
```

### `For` — Reactive Collection Rendering

```kirana
For(app, each_fn, render_fn, css: str = "")
```

```kirana
from kiranaui.components import For, Row, Badge

tags = app.signal(["Signals", "HiDPI", "Zero-WebView"])

tag_list = For(
    app,
    tags,
    lambda tag, idx: Row(app, [
        Badge(app, f"#{idx + 1}", "muted"),
        Badge(app, tag, "accent")
    ], "gap: 8px;"),
    "gap: 6px;"
)
```

> **Scaling Tip:** Use `For` for dynamic lists up to a few hundred rows. For 1,000–100,000+ item collections, use [`VirtualGrid`](charts-media-and-virtualization.md#virtualgrid-10000-item-virtualization) which mounts only `O(visible)` rows at 60fps.

---

## Reactive Store Pattern (Persistent State + Lazy Views)

For multi-page desktop apps, store domain state in a dedicated Store class provided via DI (`app.provide("store", AppStore(app))`) and let `PageRouter` lazily mount and unmount views:

```kirana
class AppStore:
    def __init__(app):
        self.app = app
        self.route = app.signal("dashboard")
        self.theme = app.signal("dark")
        self.search_query = app.signal("")
        self.records = app.signal([])
        self.record_count = app.computed(lambda: self.records.get().length())

    def navigate(target: str):
        self.route.set(target)
```

When switching from page A to page B and back:
1. Page A's native Zig nodes, effects, and FFI callbacks are completely destroyed and recycled while away.
2. All user edits remain live in `AppStore` signals (~1 KB of memory).
3. Returning to page A remounts fresh controls bound directly to `AppStore`.

---

## Next Steps

- **[Layout, CSS & Theming](layout-css-and-theming.md)** — Style reactive trees with Flexbox, CSS Grid, pseudo-states, themes, and Kannada/Indic OpenType fonts.
- **[Navigation, Overlays & Dialogs](navigation-overlays-and-dialogs.md)** — Pair your `AppStore` with `PageRouter`, `TabBar`, `MenuBar`, and `ModalDialog`.
