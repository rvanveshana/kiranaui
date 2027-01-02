# How to Manage Reactive State

Use `Signal`, `Computed`, `Effect`, `batch()`, `untrack()`, `on_cleanup()`, dependency injection, and `Element` lifecycle hooks without leaking subscriptions or triggering redundant redraws.

KiranaUI manages state through an isolated `ReactiveRoot` attached to each `App` (`app.reactive`). Every widget subscribes only to the exact signals it reads.

## Create Signals, Computed Values, and Effects

```kirana
price = app.signal(49)
qty = app.signal(3)
tax_pct = app.signal(18)

subtotal = app.computed(lambda: price.get() * qty.get())
total_label = app.computed(lambda: f"Total: ${subtotal.get() + (subtotal.get() * tax_pct.get()) // 100}")

# Runs immediately and re-runs whenever total_label changes
eff = app.effect(lambda: print(total_label.get()))

qty.update(lambda n: n + 1)
eff.dispose()
```

### Avoid the In-Place Mutation Trap

`Signal.set(next_val)` performs an equality check (`if self._value == next_val: return`). Mutating a list or dict in place and passing the same object back will not notify subscribers. Always construct a new container:

```kirana
tags = app.signal(["Signals", "HiDPI"])

def add_tag(new_tag: str):
    nxt = []
    for t in tags.peek():
        nxt.append(t)
    nxt.append(new_tag)
    tags.set(nxt)
```

## Batch Multi-Signal Mutations

When updating several related signals together, wrap them in `app.batch(fn)`. Effects are deduplicated by `Effect.id` and flushed once when the outermost batch exits (nested batches are supported):

```kirana
def reset_filters():
    query.set("")
    category.set("all")
    page.set(1)

app.batch(reset_filters)
```

## Read Signals Without Subscribing (`peek` & `untrack`)

Inside an `Effect`, call `sig.peek()` or `app.reactive.untrack(fn)` when you need a value for logging or comparison without subscribing the effect to future changes of that signal:

```kirana
selected_id = app.signal(1)
log_prefix = app.signal("[AUDIT]")

app.effect(lambda: print(f"{app.reactive.untrack(lambda: log_prefix.get())} selected #{selected_id.get()}"))
# Changing log_prefix will NOT re-run the effect; changing selected_id WILL.
```

## Tear Down Side Effects with `on_cleanup`

Register cleanup callbacks inside an executing effect via `app.reactive.on_cleanup(fn)`. Registered cleanups run right before the effect re-executes and when `effect.dispose()` is called:

```kirana
active_file = app.signal("draft.md")

def watch_file():
    path = active_file.get()
    print(f"Acquired lock: {path}")
    app.reactive.on_cleanup(lambda: print(f"Released lock: {path}"))

eff = app.effect(watch_file)
active_file.set("spec.md")  # Releases draft.md, acquires spec.md
eff.dispose()               # Releases spec.md
```

## Share Stores Across Views with `provide()` and `inject()`

Avoid threading store references through every intermediate layout container by storing them on the reactive root:

```kirana
# In your root shell:
app.provide("store", AppStore(app))
app.provide("api_url", "http://127.0.0.1:8080")

# In any nested page builder:
def build_status_bar(app):
    st = app.inject("store")
    url = app.inject("api_url", "http://localhost:8000")
    return Text(app, lambda: f"{url} | route={st.route.get()}")
```

## Write Leak-Free Custom Components (`Element` & `on_dispose`)

When creating custom stateful components, subclass `Element` (`kiranaui.element`) and register all effects through `self.track_effect(fn)` rather than raw `app.effect(fn)`. When the element unmounts (for example, during a `PageRouter`, `Show`, or `For` switch), `unmount_lifecycle()` automatically unmounts child elements, disposes all tracked effects, and calls `on_unmount()`.

```kirana
from kiranaui.element import Element
from kiranaui.layout import Card, Row
from kiranaui.feedback import Heading, Badge
from kiranaui.inputs import Button

class MetricStepper(Element):
    def __init__(app, title: str, initial: int = 0):
        self.title = title
        self.value = app.signal(initial)
        super.__init__(app, Card(app, [], "padding: 16px; gap: 10px;"))

    def on_init():
        self._badge = Badge(self.app, "", "accent")
        self.add(Row(self.app, [
            Heading(self.app, self.title, 15, "flex: 1;"),
            self._badge
        ], "gap: 8px;"))
        self.add(Row(self.app, [
            Button(self.app, "-1", lambda: self.value.update(lambda v: v - 1), "outline"),
            Button(self.app, "+1", lambda: self.value.update(lambda v: v + 1), "primary")
        ], "gap: 8px;"))
        # Automatically disposed when MetricStepper unmounts
        self.track_effect(lambda: self._badge.text(str(self.value.get())))

    def on_mount():
        print(f"Mounted {self.title}")

    def on_unmount():
        print(f"Unmounted {self.title}")
```

If you write a functional widget helper that returns a plain `Node` and creates an `app.effect(...)`, always bind disposal to the node so recycled native node IDs are never written by orphaned effects:

```kirana
def StatusLabel(app, sig):
    lbl = app.text("", "font-size: 13px; color: var(--text);")
    eff = app.effect(lambda: lbl.text(str(sig.get())))
    lbl.on_dispose(lambda: eff.dispose())
    return lbl
```

## Render Conditional Branches and Keyed Lists with `Show` and `For`

![Keyed List and Form State](../assets/ui_keyed_list_form.png)

Use `Show` and `For` (`kiranaui.control_flow` / `kiranaui.components`) instead of manually clearing containers inside effects. Both automatically destroy old subtrees and dispose their own effect when unmounted.

When rendering editable or reorderable items, pass `key_fn = lambda item, idx: item["id"]` to `For()` so existing native nodes, input focus, and callbacks stay alive across reorders while removed keys are destroyed immediately:

```kirana
from kiranaui.components import Show, For, Alert, Row, Badge, Input

status_panel = Show(
    app,
    lambda: items.get().length() > 0,
    lambda: For(
        app,
        items,
        lambda item, idx: Row(app, [
            Badge(app, f"#{idx + 1}", "muted"),
            Input(app, item["label_sig"], "Item title...")
        ], "gap: 8px;"),
        "gap: 8px;",
        key_fn = lambda item, idx: item["id"]
    ),
    lambda: Alert(app, "Empty", "Add an item to begin.", "info")
)
```

## Control Event Bubbling and Modifier Shortcuts

- **Stop parent click bubbling:** Click events bubble from the clicked node up through ancestor `on_click` handlers. Call `app.stop_propagation()` inside a child button's handler (such as a delete button inside a selectable row) to keep the parent click from firing:
  ```kirana
  def on_remove(ev, nid):
      app.stop_propagation()
      delete_row(row_id)
  ```
- **Modifier & function-key shortcuts:** Read `app.key_modifiers()` (`MOD_CTRL | MOD_SHIFT | MOD_ALT | MOD_SUPER`) directly or let `ShortcutManager` dispatch combos like `"ctrl+shift+z"`, `"alt+left"`, and `"f1"`..`"f12"`:
  ```kirana
  from kiranaui.studio_widgets import ShortcutManager

  keys = ShortcutManager(app)
  keys.bind("ctrl+shift+z", lambda: redo())
      .bind("alt+left", lambda: go_back())
      .bind("f1", lambda: toggle_help())
  ```

![Studio Viewport and Keyboard Shortcuts](../assets/ui_studio_shortcuts_hud.png)

## Handle Reactive Errors and Prevent Cycles

- **Cycle guard:** `ReactiveRoot._flush()` aborts after 1,000 iterations during batched flushes and reports `"Reactive flush exceeded 1000 iterations (possible cyclic effect)"` through `report_error()`.
- **Global error boundary:** Register `app.on_error(handler)` so unhandled exceptions inside effects, callbacks, or tick hooks route to your UI toast or logger instead of silently failing.

## Related Documentation

- Start from scratch with visual examples: [Tutorial 0: Start From Zero](../tutorials/00-start-from-zero.md).
- Dirty-rect repainting, generational IDs, and scaling: [Performance and Scaling Architecture](../topics/performance-and-scaling.md).
- Internals of observer tracking, disposal, and batching: [Reactivity Internals](../topics/reactivity-internals.md).
- Headless verification of reactive updates and leak budgets: [Test UI Headlessly](test-ui-headlessly.md).
