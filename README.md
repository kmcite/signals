# Signals

Signals provide lightweight reactive state management with three primitives:

- `Signal<T>` — Mutable reactive state.
- `Computed<T>` — Read-only derived state.
- `SignalConsumer` — A widget that automatically rebuilds whenever any accessed `Signal` or `Computed` changes.

Dependencies are tracked automatically during execution.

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