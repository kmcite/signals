# Signals

A from-scratch reactive state management library for Flutter — no
`signals_flutter`, no external reactive dependency. Everything (the
core primitives, widget rebuilding, routing, blocs/cubits, Redux-style
stores, timer signals, tree-scoped DI) is built on one small engine in
`lib/injected/reactive_core.dart`.

Three core primitives:

- `Signal<T>` — Mutable reactive state.
- `Computed<T>` — Read-only derived state.
- `SignalConsumer` — A widget that automatically rebuilds whenever any accessed `Signal` or `Computed` changes.

Dependencies are tracked automatically during execution.

`import 'package:signals/signals.dart';` (the barrel in `lib/signals.dart`)
pulls in every module below.

## Modules

| Module | Docs | What it's for |
|---|---|---|
| Core engine | [`lib/injected/reactive_core.dart`](lib/injected/reactive_core.dart) | `Signal`, `Computed`, `ListSignal`, `effect`, `untracked`, `batch` — the foundation everything else is built on |
| `Injected` / `RM.inject` | [`lib/injected/injected.dart`](lib/injected/injected.dart) | A `Signal`+`Computed` hybrid: auto-derives from a tracked callback, but also accepts direct writes that stick until the next dependency change |
| Widget rebuilding | [`lib/injected/watch.dart`](lib/injected/watch.dart) | `Watch`, `WatchState`, `.watch(context)` — how a signal read in `build()` triggers a rebuild |
| `SignalConsumer` | [`lib/signal_consumer/signal_consumer.dart`](lib/signal_consumer/signal_consumer.dart) | A third rebuild-on-read option with `init`/`dispose` lifecycle hooks |
| Redux-style store | [`lib/redux/redux.dart`](lib/redux/redux.dart) | `ReduxStore<S, A>` — single write path through a reducer, middleware chain, selectors |
| Bloc/Cubit | [`lib/bloc_signal/bloc_signal.dart`](lib/bloc_signal/bloc_signal.dart) | `Cubit`/`Bloc`/`BlocObserver` — event-driven state with transformer-controlled concurrency |
| Router | [`lib/router/router.dart`](lib/router/router.dart) | `SignalRouter` — typed Navigator 2.0 routing with async guards and a multi-branch tab shell |
| Tree-scoped state | [`lib/tree_scoping/tree_scoping.dart`](lib/tree_scoping/tree_scoping.dart) | `TreeScoping<T>` — a signal scoped to a subtree (per row, per form) with a global fallback |
| Timer signals | [`lib/timers/timer_signals.dart`](lib/timers/timer_signals.dart) | `ClockSignal`, `CountdownSignal`, `StopwatchSignal`, `HeartbeatSignal`, `PeriodicSignal` |
| DI container | [`lib/riverpod/riverpod.dart`](lib/riverpod/riverpod.dart) | `Provider`/`ProviderScope` — a small, independent, context-scoped DI container |

`lib/signals.dart` also defines a few small standalone helpers directly:
`RM.inject(...)` (sugar over `Injected`), `dateSignal()`, `nullSignal<T>()`,
`BoolSignalExtension`/`BoolNullableSignalExtension` (`.toggle()` on a
`Signal<bool>`/`Signal<bool?>`), `kSpacing`, and the timer-signal factory
functions (`periodicSignal`, `clockSignal`, `countdownSignal`,
`stopwatchSignal`, `heartbeatSignal`).

---

## Creating Signals

```dart
final counter = signal(0);
final username = signal("Adnan");
final loading = signal(false);
```

or

```dart
final counter = Signal(0);
```

Read the value:

```dart
counter.value
```

Update the value:

```dart
counter.value++;
counter.value = 10;
```

---

## Creating Computed Values

Computed values automatically observe every `Signal` or `Computed` used while evaluating.

```dart
final doubled = computed(() => counter.value * 2);
```

or

```dart
final doubled = Computed(
  () => counter.value * 2,
);
```

Multiple dependencies:

```dart
final fullName = computed(
  () => "${firstName.value} ${lastName.value}",
);
```

Computed values may depend on other computed values.

```dart
final greeting = computed(
  () => "Hello ${fullName.value}",
);
```

Computed values are read-only.

```dart
print(doubled.value);
```

---

## SignalConsumer

Extend `SignalConsumer` anywhere you need automatic rebuilding.

```dart
class CounterText extends SignalConsumer {
  const CounterText({
    super.key,
    required this.counter,
  });

  final Signal<int> counter;

  @override
  Widget build(BuildContext context) {
    return Text(
      "${counter.value}",
    );
  }
}
```

Every `Signal` and `Computed` accessed inside `build()` becomes a dependency automatically.

No subscriptions or listeners are required.

---

## Nested Consumers

Keep rebuilding as granular as possible.

```dart
Column(
  children: [

    CounterText(counter: counter),

    UsernameText(username: username),

  ],
)
```

Updating `counter` only rebuilds `CounterText`.

Updating `username` only rebuilds `UsernameText`.

---

## Best Practices

- Store mutable state inside `Signal`.
- Store derived state inside `Computed`.
- Keep `Computed` functions pure.
- Prefer many small `SignalConsumer` widgets over one large consumer.
- Keep `Signal`s inside presentation objects, repositories, or services instead of widgets.
- Never duplicate derived state; use `Computed`.

---

## Summary

| Type | Mutable | Purpose |
|------|---------|---------|
| Signal | ✅ | Source of truth |
| Computed | ❌ | Derived state |
| SignalConsumer | — | Automatic widget rebuilding |