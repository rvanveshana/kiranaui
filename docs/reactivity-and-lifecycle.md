# Reactivity & Component Lifecycle

KiranaUI combines **fine-grained Signals** (inspired by SolidJS, Angular Signals, and Svelte 5 Runes) with an **object-oriented `Element` parent class hierarchy** providing deterministic mount/update/unmount lifecycle hooks.

## Fine-Grained Signals (`kiranaui.reactive`)

Every `App` owns an isolated `ReactiveRoot` (zero global mutable state):

```kirana
count = app.signal(0)
doubled = app.computed(lambda: count.get() * 2)

# Runs immediately and whenever `count` or `doubled` changes
eff = app.effect(lambda: print(f"Count={count.get()}, Doubled={doubled.get()}"))

# Coalesce multiple writes into one synchronous flush
app.batch(lambda: (count.set(5), count.set(10)))

# Dependency Injection Context
app.provide("store", my_store)
store = app.inject("store")
```

- **Zero Virtual DOM Diffing**: Updating a `Signal` mutates only the exact native `Node` property bound to that `Effect` in O(1).
- **Diamond-Safe `Computed`**: Derived signals evaluate lazily and only notify downstream observers when their computed value actually changes.

## OOP `Element` & `OverlayElement` Parent Classes (`kiranaui.element`)

All rich KiranaUI widgets (`WindowHeader`, `MenuBar`, `ContextMenu`, `IconButton`, `Tooltip`, `ColorPicker`, `DataTable`, `LineChart`, `BarChart`, `DonutChart`, `Sparkline`, `KpiCard`, `Image`, `VideoPlayer`) inherit from **`Element`**:

```kirana
from kiranaui.element import Element

class CounterCard(Element):
    def __init__(app, initial: int = 0):
        self.count = app.signal(initial)
        super.__init__(app, app.box("padding: 16px; background: var(--surface); border-radius: 12px;"))

        self.label = app.text("", "font-size: 18px; font-weight: bold;")
        self.add(self.label)

        # Scoped effect: automatically disposed when this Element unmounts!
        self.track_effect(lambda: self.label.text(f"Value: {self.count.get()}"))

    def on_init():
        # Called during construction after root node creation
        pass

    def on_mount():
        # Called when attached to the live mounted tree (App.mount / Show / For)
        pass

    def on_update():
        # Called by reactive state updates (e.g. OverlayElement visibility toggles)
        pass

    def on_unmount():
        # Called automatically before native subtree destruction & callback release
        pass
```

### Lifecycle Guarantees
1. **Seamless Composition**: Pass any `Element` subclass directly to `app.mount(...)`, `parent.add(...)`, `Column(...)`, `Row(...)`, `Grid(...)`, `Show(...)`, or `For(...)`.
2. **Automatic Effect Disposal**: Effects registered with `self.track_effect(fn)` are automatically disposed in `unmount_lifecycle()`, preventing dangling reactive updates to destroyed nodes.
3. **Zero-Leak Callback Cleanup**: `Node.destroy()` walks all child nodes, fires `on_dispose` hooks (`unmount_lifecycle()`), and removes every registered FFI callback ID from `app.registry.handlers`.

## Structural Control Flow (`Show` & `For`)

```kirana
Show(app, is_logged_in,
    lambda: DashboardView(app),
    lambda: LoginView(app))

For(app, items_signal,
    lambda item, idx: ItemRow(app, item, idx))
```

When `Show` switches branches or `For` reconciles a list, previous subtrees are cleanly unmounted (`dispose()` -> `on_unmount()` -> effect disposal -> callback unregistration -> Zig node slot recycling).
