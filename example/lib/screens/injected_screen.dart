import 'dart:math';

import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

import 'core_screen.dart';

class InjectedScreen extends StatefulWidget {
  const InjectedScreen({super.key});

  @override
  State<InjectedScreen> createState() => _InjectedScreenState();
}

class _InjectedScreenState extends State<InjectedScreen> {
  final celsius = signal<double>(20, name: 'celsius');

  // Injected re-derives whenever a signal read inside `creator` changes.
  late final fahrenheit = Injected<double>(
    () => celsius.value * 9 / 5 + 32,
    name: 'fahrenheit',
  );

  var _fetchCount = 0;

  // Simulated network fetch: fails ~30% of the time to show AsyncError.
  late final quote = injectedFuture<String>(
    () async {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      _fetchCount++;
      if (Random().nextInt(10) < 3) {
        throw Exception('server error #$_fetchCount');
      }
      return 'Quote #$_fetchCount: "Simplicity is the soul of efficiency."';
    },
    name: 'quote',
  );

  @override
  void dispose() {
    celsius.dispose();
    fahrenheit.dispose();
    quote.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Injected & async',
      explanation:
          'Injected derives its value from other signals and re-computes when '
          'they change. You can temporarily override() it and reset() back to '
          'the derived value. injectedFuture wraps an async call in an '
          'AsyncState you can pattern-match with when().',
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Watch(
                  (context) => Slider(
                    value: celsius.value,
                    min: -20,
                    max: 45,
                    onChanged: (v) => celsius.value = v,
                  ),
                ),
                Watch(
                  (context) => Text(
                    '${celsius.value.toStringAsFixed(1)} °C = '
                    '${fahrenheit.value.toStringAsFixed(1)} °F'
                    '${fahrenheit.isOverridden ? '  (OVERRIDDEN)' : ''}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => fahrenheit.override(999),
                      child: const Text('override(999)'),
                    ),
                    OutlinedButton(
                      onPressed: () => fahrenheit.update((f) => f + 10),
                      child: const Text('update(+10)'),
                    ),
                    FilledButton.tonal(
                      onPressed: fahrenheit.reset,
                      child: const Text('reset()'),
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
                Watch(
                  (context) => quote.state.when(
                    initial: () => const Text('not started'),
                    loading: () => const Row(
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text('loading…'),
                      ],
                    ),
                    data: (text) => Text(text),
                    error: (e, _) => Text(
                      'error: $e',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: quote.refresh,
                  child: const Text('refresh()'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
