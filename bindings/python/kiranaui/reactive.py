"""Fine-grained Signals runtime for Python KiranaUI apps (mirrors KiranaLang reactive.krn)."""

from __future__ import annotations

from typing import Callable, Generic, TypeVar

T = TypeVar("T")

_observer_stack: list[Effect | None] = []
_batch_depth = 0
_pending: list[Effect] = []


def _schedule(eff: Effect) -> None:
    if eff._disposed:
        return
    if _batch_depth > 0:
        if eff not in _pending:
            _pending.append(eff)
        return
    eff.run()


def batch(fn: Callable[[], None]) -> None:
    global _batch_depth, _pending
    _batch_depth += 1
    try:
        fn()
    finally:
        _batch_depth -= 1
        if _batch_depth == 0:
            while _pending:
                queue = _pending
                _pending = []
                for eff in queue:
                    if not eff._disposed:
                        eff.run()


class Signal(Generic[T]):
    def __init__(self, initial: T) -> None:
        self._value = initial
        self._subs: list[Effect] = []

    def get(self) -> T:
        if _observer_stack and _observer_stack[-1] is not None:
            obs = _observer_stack[-1]
            assert obs is not None
            if obs not in self._subs:
                self._subs.append(obs)
                obs._sources.append(self)
        return self._value

    def peek(self) -> T:
        return self._value

    def set(self, value: T) -> None:
        if self._value == value:
            return
        self._value = value
        for eff in list(self._subs):
            _schedule(eff)

    def update(self, fn: Callable[[T], T]) -> None:
        self.set(fn(self._value))


class Effect:
    def __init__(self, fn: Callable[[], None]) -> None:
        self._fn = fn
        self._sources: list[Signal] = []
        self._disposed = False
        self.run()

    def _clear(self) -> None:
        for src in self._sources:
            if self in src._subs:
                src._subs.remove(self)
        self._sources.clear()

    def run(self) -> None:
        if self._disposed:
            return
        self._clear()
        _observer_stack.append(self)
        try:
            self._fn()
        finally:
            _observer_stack.pop()

    def dispose(self) -> None:
        self._disposed = True
        self._clear()


class Computed(Generic[T]):
    def __init__(self, fn: Callable[[], T]) -> None:
        self._sig: Signal[T] = Signal(fn())
        self._eff = Effect(lambda: self._sig.set(fn()))

    def get(self) -> T:
        return self._sig.get()

    def dispose(self) -> None:
        self._eff.dispose()


def signal(initial: T) -> Signal[T]:
    return Signal(initial)


def computed(fn: Callable[[], T]) -> Computed[T]:
    return Computed(fn)


def effect(fn: Callable[[], None]) -> Effect:
    return Effect(fn)
