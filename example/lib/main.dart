import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

void main() => runApp(const ProviderScope(child: ExampleApp()));

/// REPOSITORY LAYER

final counterRepository = provider(
  (f) => CounterRepository(
    f,
    signal(66, name: 'repository.count'),
  ),
);

class CounterRepository {
  final BuildContext context;
  const CounterRepository(this.context, this.count);
  final Signal<int> count;
  void incrementCounter() => count.value++;
  void decrementCounter() => count.value--;
}

final counterProvider = provider(
  (f) => CounterProvider(
    counterRepository(f),
    listSignal<int>(
      [],
      name: 'repository.countings',
    ),
    computed(() => counterRepository(f).count()),
  ),
);

/// CONTROLLER LAYER
class CounterProvider {
  final ListSignal<int> countings;
  final Computed<int> count;

  void createCounting([int value = 0]) => countings.add(value);
  void removeCountingAt(int index) => countings.removeAt(index);
  void updateCountingAt(int index, int value) => countings[index] = value;
  final CounterRepository counterRepository;

  const CounterProvider(
    this.counterRepository,
    this.countings,
    this.count,
  );
  void removeFirstCounting() => removeCountingAt(0);
  void incrementBy(int by) => batch(() {
    for (var i = 0; i < by; i++) {
      counterRepository.incrementCounter();
    }
  });
}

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
    final counter = counterProvider(context);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 64),
          Center(
            child: Text(
              '${counter.count()}',
              style: const TextStyle(fontSize: 36),
            ),
          ),
          for (final (i, value) in counter.countings.value.indexed)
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
                onPressed: counter.createCounting,
                child: const Text('Add Counting'),
              ),
              const SizedBox(width: 16),
              ElevatedButton(
                // Guarded — the original threw RangeError on an empty list.
                onPressed: counter.countings.isEmpty
                    ? null
                    : counter.removeFirstCounting,
                child: const Text('Remove Counting'),
              ),
            ],
          ),
          const SizedBox(height: 32),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => counter.incrementBy(5),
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
    final counter = counterProvider(context);
    final value = rowCount(context);

    return Padding(
      padding: const EdgeInsets.all(8),
      child: ElevatedButton(
        // Single write. The repo is the source of truth; resync carries the
        // new value back down into this scope on the next frame.
        onPressed: () => counter.updateCountingAt(index, value + 1),
        child: Text('index:$index, value:$value'),
      ),
    );
  }
}
