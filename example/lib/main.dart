import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

void main() => runApp(const ProviderScope(child: ExampleApp()));

/// REPOSITORY LAYER

final count = signal(66, name: 'repository.count');
void incrementCounter() => count.value++;
void decrementCounter() => count.value--;

final countings = listSignal<int>([], name: 'repository.countings');

void createCounting([int value = 0]) => countings.add(value);
void removeCountingAt(int index) => countings.removeAt(index);
void updateCountingAt(int index, int value) => countings[index] = value;

/// CONTROLLER LAYER
void removeFirstCounting() => removeCountingAt(0);
void incrementBy(int by) => batch(() {
  for (var i = 0; i < by; i++) {
    incrementCounter();
  }
});

/// Scoped per row. Default 0 is only ever used if read outside a scope.
final rowCount = TreeScoping<int>(() => 0, name: 'row.count');

/// UI LAYER

class ExampleApp extends SignalConsumer {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: const CounterPage(),
  );
}

class CounterPage extends SignalConsumer {
  const CounterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 64),
          Center(
            child: Text(
              '${count()}',
              style: const TextStyle(fontSize: 36),
            ),
          ),
          for (final (i, value) in countings.value.indexed)
            rowCount.inherited(
              // Value, not Signal. Re-read each rebuild, pushed down on change.
              stateOverride: () => value,
              builder: (context) => _CountingRow(index: i),
            ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton(
                onPressed: createCounting,
                child: const Text('Add Counting'),
              ),
              const SizedBox(width: 16),
              ElevatedButton(
                // Guarded — the original threw RangeError on an empty list.
                onPressed: countings.isEmpty ? null : removeFirstCounting,
                child: const Text('Remove Counting'),
              ),
            ],
          ),
          const SizedBox(height: 32),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => incrementBy(5),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _CountingRow extends SignalConsumer {
  const _CountingRow({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    // rowCount(context) == of(context).watch(context) — value AND subscription.
    // This is what `counter()` was missing.
    final value = rowCount(context);

    return Padding(
      padding: const EdgeInsets.all(8),
      child: ElevatedButton(
        // Single write. The repo is the source of truth; resync carries the
        // new value back down into this scope on the next frame.
        onPressed: () => updateCountingAt(index, value + 1),
        child: Text('index:$index, value:$value'),
      ),
    );
  }
}
