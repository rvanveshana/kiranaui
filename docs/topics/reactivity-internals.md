# Reactivity Internals

Explore how KiranaUI's scoped `ReactiveRoot`, fine-grained dependency graph, batched effect scheduling, dynamic re-tracking, and `Element` / `Node` disposal prevent memory leaks and redundant work.

KiranaUI has no Virtual DOM and no tree-diffing phase. Instead, each `Signal` tracks the exact `Effect` instances that read it, and each `Effect` mutates only the specific native `Node` property it controls.

## Isolated `ReactiveRoot` Ownership

Every `App` creates its own `ReactiveRoot` (`self.reactive = create_root()`), and standalone tests or services can create independent roots with `create_root()` (`kiranaui.reactive`). Because there is no global mutable reactive state:
- Observer stacks (`_observers`), pending flush queues (`_pending`), batch depth (`_batch_depth`), tracked effects (`_effects`), DI context (`_context`), and error handlers (`_error_handler`) stay strictly scoped to one `App` or test run.
- Calling `app.destroy()` calls `self.reactive.dispose()`, deterministically tearing down every remaining `Effect` and `Computed`.

## Fine-Grained Dependency Graph

```mermaid
flowchart LR
    S1["Signal A"] -->|"subscribe / notify"| C["Computed C (Effect + Signal)"]
    S2["Signal B"] -->|"subscribe / notify"| C
    C -->|"subscribe / notify"| E["Effect E (updates Node.text)"]
    S1 -->|"subscribe / notify"| E
```

### Automatic Tracking and Dynamic Re-Subscription

1. When `Effect.execute()` runs:
   - It first executes all registered `_cleanups` from the previous run (`_run_cleanups()`).
   - It unsubscribes itself from every `Signal` in `self._sources` (`_clear_deps()`).
   - It pushes `self` onto `ReactiveRoot._observers`, invokes `self._fn()`, and pops itself in a `finally` block.
2. Any `Signal.get()` or `Computed.get()` called during `self._fn()` inspects `rt.current_observer()`. If non-`none`, it deduplicates by `eff.id` and records a bidirectional link (`signal._subscribers` and `effect._sources`).
3. Because dependencies are cleared and rebuilt on every run, conditional branches automatically drop stale subscriptions: if `cond.get()` is `false`, reading `detail.get()` inside the `true` branch is no longer subscribed until `cond` becomes `true` again.

### Untracked Reads (`peek()` and `untrack()`)

- `sig.peek()` returns `self._value` directly without consulting `current_observer()`.
- `rt.untrack(fn)` pushes `none` onto `_observers` for the duration of `fn()` (restored in `finally`), so nested calls to `Signal.get()` or `Computed.get()` inside `fn()` will not subscribe the enclosing effect.

## Batching, Deduplication, and Glitch Prevention

### Equality Guard on `Signal.set()`

`Signal.set(next_val)` immediately returns if `self._value == next_val`. A `Computed` wraps an internal `Signal` and tracking `Effect`: when upstream signals change, `Computed.recompute()` computes `next_val` and calls `self._signal.set(next_val)`. Downstream effects subscribed to the `Computed` only run if the derived output actually changed.

### `batch(fn)` and Diamond Dependencies

Consider a diamond graph where `first` and `last` both feed `full_name = computed(...)`, and an effect reads `full_name`:
- **Outside a batch:** Updating `first.set("Ada")` notifies `full_name` and the effect immediately; updating `last.set("Lovelace")` notifies them a second time.
- **Inside `app.batch(fn)`:** `ReactiveRoot._batch_depth` increments. Calls to `schedule(eff)` deduplicate effects by `eff.id` into `self._pending` instead of executing immediately. When the outermost batch exits (`_batch_depth == 0`), `_flush()` snapshots and drains `_pending` in a loop so downstream effects execute once against the consistent final state.

### Infinite Cycle Guard

If an effect mutates one of its own dependencies during `_flush()`, `_pending` refills on each pass. `ReactiveRoot._flush()` enforces a hard cap of `1000` flush iterations; exceeding it clears `_pending` and routes `"Reactive flush exceeded 1000 iterations (possible cyclic effect)"` to `report_error()` rather than hanging the UI thread.

## Deterministic Lifecycle and Memory Cleanup

```mermaid
flowchart TD
    D["Node.destroy() / PageRouter switch / Show / For"] --> R["Node.release_handles()"]
    R --> C1["Recursively release child Nodes"]
    R --> C2["Run node._cleanups (Element.unmount_lifecycle + effect.dispose)"]
    R --> C3["Remove cb_ids from App.registry.handlers"]
    C2 --> U["Element.unmount_lifecycle()"]
    U --> U1["Recursively unmount _sub_elements"]
    U --> U2["Dispose all tracked _effects (pruned from ReactiveRoot._effects)"]
    U --> U3["Set mounted = false & invoke on_unmount()"]
```

### Why Bidirectional Pruning Matters

In long-running desktop studios where users switch routes hundreds of times:
1. **`Element.track_effect(fn)`** stores every created `Effect` in `self._effects`.
2. When `Element.unmount_lifecycle()` runs (triggered automatically via `root_node.on_dispose`), every tracked `Effect.dispose()` unsubscribes from its source `Signal`s, runs its `on_cleanup` callbacks, and calls `rt.remove_effect(self.id)` so `ReactiveRoot._effects` never retains dead objects.
3. **`Node.release_handles()`** removes every registered FFI callback ID from `app.registry.handlers` before Zig recycles the native `NodeId`.
4. **`Element.on_unmount()`** lets widgets release external resources — for instance, `Spinner.on_unmount()` calls `app.off_tick(self._tick_fn)` so the event loop returns to 0.0% idle CPU.

### `read_reactive(val)` Convention

Built-in widgets (`Text`, `Heading`, `Badge`, `Progress`, `Button`, `Show`, `For`) accept static values, `Signal`, `Computed`, or zero-argument lambdas via `read_reactive(val)`:
- `Signal` / `Computed` -> calls `.get()`
- `function` / `closure` -> invokes `val()`
- anything else -> returns `val` unchanged

## Related Documentation

- Practical recipes for signals, batching, DI, and custom `Element`s: [Manage Reactive State](../how-to/manage-reactive-state.md).
- Native node slot recycling and event loop sleep: [Architecture and Rendering Pipeline](architecture-and-rendering.md).
