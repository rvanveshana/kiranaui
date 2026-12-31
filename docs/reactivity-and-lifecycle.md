# Reactivity & Component Lifecycle

KiranaUI adopts a **fine-grained reactive architecture** inspired by **Angular Signals** and **SolidJS `createRoot`** — completely eliminating Virtual DOM diffing and full-component re-renders. When a `Signal` changes, **only the exact native UI node property or structural branch subscribed to that signal updates**.

Paired with KiranaUI's OOP **`Element`** and **`OverlayElement`** classes, every reactive `Effect` and native FFI callback is deterministically tracked and disposed when a component unmounts — guaranteeing **zero memory leaks** across long-running desktop sessions.

---

## Scoped Reactive Runtime (`ReactiveRoot`)

Every `App` owns an isolated `ReactiveRoot` (`app.reactive`) with zero global mutable state. You can also create standalone reactive roots for unit tests or background services with `create_root()` from `kiranaui.reactive`.

```kirana
from kiranaui.reactive import create_root

rt = create_root()
count = rt.signal(1)
doubled = rt.computed(lambda: count.get() * 2)
rt.effect(lambda: print(f"count={count.get()}, doubled={doubled.get()}"))
count.set(5)   # prints: count=5, doubled=10
rt.dispose()   # disposes all effects and computed graphs cleanly
```

Inside a desktop application, call the convenience wrappers directly on `app`: `app.signal()`, `app.computed()`, `app.effect()`, `app.batch()`, `app.provide()`, and `app.inject()`.

---

## Signals (`Signal`)

A `Signal` is a reactive state container. Reading it with `.get()` inside an `Effect` or `Computed` automatically subscribes that observer; mutating it with `.set()` or `.update()` notifies subscribers only when the new value differs (`next_val != current`).

### `Signal` API Reference

| Method | Signature | Description |
| :--- | :--- | :--- |
| `get` | `sig.get()` | Returns the current value and **subscribes** the active observer (`Effect`/`Computed`), if any. |
| `peek` | `sig.peek()` | Returns the current value **without** creating a reactive dependency. |
| `set` | `sig.set(next_val)` | Updates the value and notifies subscribers if `next_val != current`. |
| `set_silent` | `sig.set_silent(next_val)` | Overwrites the stored value without notifying any subscribers. |
| `update` | `sig.update(updater)` | Computes `next_val = updater(current)` and delegates to `sig.set(next_val)`. |

```kirana
count = app.signal(0)
items = app.signal(["Design", "Build"])

# Functional update
count.update(lambda n: n + 1)

# Updating collections (replace with a new list reference to trigger notification)
next_items = []
for item in items.peek():
    next_items.append(item)
next_items.append("Ship")
items.set(next_items)
```

> **Immutability Rule for Lists & Dicts:** `Signal.set()` compares `self._value == next_val`. Always pass a newly constructed list or dictionary when updating collection signals instead of mutating the existing container in place.

---

## Derived State (`Computed`)

`Computed` derives a read-only reactive value from one or more signals. It recomputes automatically whenever any signal read inside its callback changes, and downstream observers only re-run when the derived output actually changes.

| Method | Signature | Description |
| :--- | :--- | :--- |
| `get` | `comp.get()` | Reads the derived value and subscribes the active observer. |
| `peek` | `comp.peek()` | Reads the derived value without subscribing. |
| `dispose` | `comp.dispose()` | Permanently stops recomputation and unsubscribes from source signals. |

```kirana
price = app.signal(49)
qty = app.signal(3)
tax_rate = app.signal(18)

subtotal = app.computed(lambda: price.get() * qty.get())
total_label = app.computed(lambda: f"Total: ${subtotal.get() + (subtotal.get() * tax_rate.get()) // 100}")

# Pass Computed directly to reactive widgets like Text, Heading, Badge, or Button!
summary = Text(app, total_label, "font-size: 16px; font-weight: bold;")
```

---

## Side Effects (`Effect`), `batch()`, `untrack()`, and `on_cleanup()`

### `Effect`

An `Effect` runs immediately upon creation, dynamically records every `Signal` / `Computed` read via `.get()` during execution, and re-runs automatically whenever any of those dependencies change. Dependencies are **dynamically re-tracked** on every run — if a conditional branch stops reading a signal, that signal is automatically unsubscribed.

```kirana
theme = app.signal("dark")
eff = app.effect(lambda: app.set_theme(theme.get()))

# Stop watching at any time:
eff.dispose()
```

### `batch(fn)` — Atomic Multi-Signal Updates

Mutating several signals sequentially normally triggers dependent effects after each `.set()`. Wrapping mutations in `app.batch(...)` (or `rt.batch(...)`) defers and deduplicates all triggered effects so they flush **exactly once** when the outermost batch completes. Nested `batch()` calls are fully supported.

```kirana
first = app.signal("Aarav")
last = app.signal("Rao")
full_name = app.computed(lambda: f"{first.get()} {last.get()}")

# Without batch: full_name recomputes twice.
# With batch: full_name recomputes once with both updated values.
app.batch(lambda: (first.set("Diya"), last.set("Menon")))
```

For multi-statement batches, define a local helper function:

```kirana
def reset_filters():
    query.set("")
    category.set("all")
    page.set(1)

app.batch(reset_filters)
```

### `untrack(fn)` — Reading Signals Without Subscribing

Use `app.reactive.untrack(fn)` (or `sig.peek()`) inside an `Effect` when you need to read another signal's value without re-running the effect whenever that secondary signal changes:

```kirana
selected_id = app.signal(1)
audit_prefix = app.signal("[STUDIO]")

app.effect(lambda: (
    prefix := app.reactive.untrack(lambda: audit_prefix.get()),
    print(f"{prefix} Selected item #{selected_id.get()}")
))
# Changing audit_prefix will NOT re-run this effect; changing selected_id WILL.
```

### `on_cleanup(fn)` — Deterministic Side-Effect Teardown

Register cleanup logic inside a running effect via `app.reactive.on_cleanup(fn)`. Cleanups execute **right before the effect re-runs** and **when the effect is disposed**:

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

When authoring reusable custom widgets, use `read_reactive(val)` from `kiranaui.reactive` so callers can pass a plain value, a `Signal`, a `Computed`, or a zero-argument `lambda`:

```kirana
from kiranaui.reactive import read_reactive

# Accepts "Hello", title_sig, computed_title, or lambda: f"Page: {route.get()}"
resolved = read_reactive(prop_value)
```

---

## Dependency Injection (`provide()` & `inject()`)

Share application stores, API services, or configuration objects cleanly across deeply nested views without prop-drilling using `app.provide(key, value)` and `app.inject(key, default_val=none)`.

```kirana
# In shell.krn (root setup)
store = app.provide("studio_store", StudioStore(app))
app.provide("api_base", "http://127.0.0.1:8080")

# In any deeply nested view or custom Element
def build_settings_page(app):
    st = app.inject("studio_store")
    api = app.inject("api_base", "http://localhost:8000")
    return Text(app, lambda: f"Endpoint: {api} | Theme: {st.theme.get()}")
```

---

## OOP Component Lifecycle: `Element` & `OverlayElement`

Every rich widget in KiranaUI (`WindowHeader`, `TabBar`, `PageRouter`, `DataTable`, `ColorPicker`, `ModalDialog`, `VirtualGrid`, all 9 charts, etc.) inherits from **`Element`** (`kiranaui.element`).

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
                                ──▶ calls on_unmount()
                                ──▶ unregisters FFI callbacks & recycles Zig node IDs
```

### `Element` API Reference

| Method | Signature | Description |
| :--- | :--- | :--- |
| `on_init` | `def on_init():` | Runs once at the end of `super.__init__(app, root_node)` before mounting. |
| `on_mount` | `def on_mount():` | Runs once when the element enters the live UI tree (idempotent). |
| `on_update` | `def on_update():` | Hook invoked when reactive presentation state updates (used by `OverlayElement`). |
| `on_unmount` | `def on_unmount():` | Runs after child elements and tracked effects are disposed during teardown. |
| `track_effect` | `self.track_effect(fn) -> Effect` | Creates a reactive effect **owned by this element** and auto-disposed on unmount. |
| `add` | `self.add(child) -> self` | Appends a `Node` or child `Element` (auto-propagating `mount_lifecycle()`). |
| `node` | `self.node() -> Node` | Returns the underlying native `Node` backing this element. |
| `dispose` | `self.dispose()` | Destroys the root native node and runs deterministic unmount cleanup. |
| Styling & Events | `.style()`, `.hover_style()`, `.active_style()`, `.focus_style()`, `.test_id()`, `.drag_region()`, `.on_click()`, `.on_hover()`, `.on_context_menu()` | Fluent chainable wrappers delegated to `self.root`. |

> **Best Practice:** Inside custom `Element` subclasses, **always use `self.track_effect(fn)` instead of `app.effect(fn)`**. Effects registered with `self.track_effect()` are automatically disposed when `PageRouter`, `Show`, or `For` unmounts the component, whereas raw `app.effect()` lives until `app.destroy()`.

### Building a Custom Reusable `Element`

```kirana
from kiranaui.element import Element
from kiranaui.layout import Card, Row
from kiranaui.feedback import Heading, Text, Badge
from kiranaui.inputs import Button

class CounterCard(Element):
    def __init__(app, title: str, initial: int = 0):
        self.title = title
        self.count = app.signal(initial)
        super.__init__(app, Card(app, [], "padding: 18px; gap: 12px;"))

    def on_init():
        self._badge = Badge(app, "", "accent")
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

`OverlayElement(app, root_node, open_sig=none, visible_css="")` extends `Element` for modals, drawers, and popovers. It binds `self.open_sig` so toggling visibility automatically switches between `visible_css` (calling `on_update()`) and `"display: none;"`.

| Method / Property | Description |
| :--- | :--- |
| `self.open_sig` | Boolean `Signal` controlling overlay visibility. |
| `is_open() -> bool` | Reads `self.open_sig.get()`. |
| `show() -> self` | Sets `open_sig` to `true`. |
| `hide() -> self` | Sets `open_sig` to `false`. |
| `toggle_open() -> self` | Flips `open_sig` between `true` and `false`. |

---

## Structural Control Flow: `Show` and `For`

Imported from `kiranaui.control_flow` (or `kiranaui.components`), `Show` and `For` dynamically mount and tear down UI subtrees in response to signals — deterministically destroying previous native nodes and calling `dispose()` on previous `Element`s.

### `Show` — Conditional Branch Rendering

```kirana
Show(app, when_fn, render_fn, fallback_fn = none, css: str = "")
```

| Parameter | Type | Description |
| :--- | :--- | :--- |
| `when_fn` | `Signal` / `Computed` / `fn` / `bool` | Reactive condition evaluated via `read_reactive()`. |
| `render_fn` | `() -> Node \| Element` | Builder invoked when `when_fn` is truthy. |
| `fallback_fn` | `() -> Node \| Element` / `none` | Optional builder invoked when `when_fn` is falsy. |
| `css` | `str` | Optional extra CSS merged onto the flex-column host box. |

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

| Parameter | Type | Description |
| :--- | :--- | :--- |
| `each_fn` | `Signal` / `Computed` / `fn` / `list` | Reactive list evaluated via `read_reactive()`. |
| `render_fn` | `(item, index) -> Node \| Element` | Called for each item to construct its row widget. |
| `css` | `str` | Optional extra CSS merged onto the vertical host (`gap: 8px;`). |

```kirana
from kiranaui.components import For, Row, Badge, Button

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

> **Scaling Tip:** Use `For` for dynamic lists up to a few hundred items (e.g., tags, form rows, filtered tables). For 1,000 to 100,000+ item collections, use [`VirtualGrid`](charts-media-and-virtualization.md#virtualgrid-10000-item-virtualization) which mounts only `O(visible)` rows at 60fps.

---

## Reactive Store Architecture (Persistent State + Lazy Views)

For multi-page desktop applications, keep all domain state in a dedicated **Store class** provided via DI (`app.provide("store", AppStore(app))`) and let `PageRouter` lazily mount and unmount page UI trees:

```kirana
class AppStore:
    def __init__(app):
        self.app = app
        self.route = app.signal("dashboard")
        self.theme = app.signal("dark")
        self.search_query = app.signal("")
        self.records = app.signal([])

        # Derived state computed once and shared across all pages
        self.filtered_count = app.computed(lambda: self.records.get().length())

    def navigate(target: str):
        self.route.set(target)
```

When a user edits a form on page A, switches to page B, and returns to page A:
1. Page A's native Zig UI nodes, effects, and FFI callbacks are **completely destroyed** while away (keeping RAM flat).
2. All user edits remain alive in `AppStore` signals (~1 KB of memory).
3. Returning to page A remounts fresh controls automatically synchronized with `AppStore`.

---

## Next Steps

- **[Layout, CSS & Theming](layout-css-and-theming.md)** — Style reactive trees with Flexbox, CSS Grid, pseudo-states, themes, and custom OpenType fonts.
- **[Navigation, Overlays & Dialogs](navigation-overlays-and-dialogs.md)** — Pair your `AppStore` with `PageRouter`, `TabBar`, `MenuBar`, and `ModalDialog`.
