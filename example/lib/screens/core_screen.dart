import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

/// Custom reactive class: extend [Node], expose fields through
/// `link(value)` (tracked read) and call `notify()` after mutating.
class TemperatureNotifier extends Node {
  double _celsius = 20;

  double get celsius => link(_celsius);
  set celsius(double v) {
    if (_celsius != v) {
      _celsius = v;
      notify();
    }
  }

  @override
  String get name => 'Temperature';
}

class CoreScreen extends StatefulWidget {
  const CoreScreen({super.key});

  @override
  State<CoreScreen> createState() => _CoreScreenState();
}

class _CoreScreenState extends State<CoreScreen> {
  final counter = signal<int>(0, name: 'counter');
  final dark = signal<bool>(false, name: 'dark');
  final temperature = TemperatureNotifier();
  final effectLog = listSignal<String>([], name: 'effectLog');

  // A computed re-derives lazily from any signal read inside it.
  late final doubled = computed<int>(() => counter.value * 2, name: 'doubled');

  late final Dispose _stopEffect = Effect(() {
    // Runs immediately and re-runs whenever `counter` changes.
    effectLog.add('effect saw counter = ${counter.value}');
  }, name: 'counter_logger').dispose;

  @override
  void dispose() {
    _stopEffect();
    counter.dispose();
    dark.dispose();
    effectLog.dispose();
    temperature.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Core signals',
      explanation:
          'signal() holds a value; Watch() rebuilds only when signals read '
          'inside it change. computed() derives values, effect() runs side '
          'effects, batch() groups mutations, and Node is the base class '
          'for custom reactive objects.',
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Watch(
                  (context) => Text(
                    'counter = ${counter.value}   doubled (computed) = ${doubled.value}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: () => counter.value++,
                      child: const Text('+1'),
                    ),
                    OutlinedButton(
                      onPressed: () => counter.set(counter.peek() - 1),
                      child: const Text('-1 (peek+set)'),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        // batch(): subscribers fire once, after the block.
                        batch(() {
                          counter.value += 1;
                          counter.value += 1;
                          counter.value += 1;
                        });
                      },
                      child: const Text('+3 in batch'),
                    ),
                    OutlinedButton(
                      // counter.value (via call) applies a mutation function.
                      onPressed: () => counter((v) => v * 10),
                      child: const Text('×10 via call()'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Watch((context) {
                  final isDark = dark.value;
                  return Row(
                    children: [
                      Icon(isDark ? Icons.dark_mode : Icons.light_mode),
                      const SizedBox(width: 8),
                      Text('Signal<bool> is ${isDark ? 'ON' : 'OFF'}'),
                    ],
                  );
                }),
                FilledButton.tonal(
                  onPressed: dark.toggle, // Signal<bool>.toggle() extension
                  child: const Text('toggle()'),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Custom Node subclass',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Watch(
                  (context) => Slider(
                    value: temperature.celsius,
                    min: -20,
                    max: 45,
                    label: '${temperature.celsius.toStringAsFixed(0)} °C',
                    onChanged: (v) => temperature.celsius = v,
                  ),
                ),
                Watch(
                  (context) =>
                      Text('${temperature.celsius.toStringAsFixed(1)} °C'),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'effect() log (batch shows one entry per batch, not three)',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Watch(
                  (context) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final line in effectLog.value.reversed.take(5))
                        Text(line, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Shared page chrome used by every demo screen.
class DemoScaffold extends StatelessWidget {
  const DemoScaffold({
    super.key,
    required this.title,
    required this.explanation,
    required this.children,
  });

  final String title;
  final String explanation;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The nearest enclosing SignalRouter is the root app router here.
      appBar: AppBar(
        title: Text(title),
        leading: BackButton(onPressed: () => context.router.pop()),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(explanation),
            ),
          ),
          ...children,
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
