import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

import 'core_screen.dart';

class ReduxScreen extends StatefulWidget {
  const ReduxScreen({super.key});

  @override
  State<ReduxScreen> createState() => _ReduxScreenState();
}

class _ReduxScreenState extends State<ReduxScreen> {
  final log = listSignal<String>([], name: 'reduxLog');

  late final store = reduxStore<int, String>(
    0,
    (state, action) => switch (action) {
      'inc' => state + 1,
      'dec' => state - 1,
      'boom' => throw StateError('bad action'),
      _ => state,
    },
    name: 'counterStore',
    middleware: [
      logger<int, String>(tag: 'demo'),
      // guard catches errors thrown by the reducer/middleware chain.
      // guard's onError returns a recovery action to dispatch instead.
      guard<int, String>((e, s) {
        log.add('guard caught: $e');
        return 'noop';
      }),
    ],
  );

  // select() creates a memoized derived slice; cacheKey reuses it.
  late final parity = store.select(
    (s) => s.isEven ? 'even' : 'odd',
    cacheKey: 'parity',
    name: 'parity',
  );

  @override
  void initState() {
    super.initState();
    store.subscribe((s) => log.add('subscribe saw state = $s'));
  }

  @override
  void dispose() {
    store.dispose();
    log.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Redux store',
      explanation:
          'reduxStore combines a single immutable state, a pure reducer and '
          'composable middleware. dispatch() routes actions through the '
          'chain; store.value is the tracked read; select() derives memoized '
          'slices.',
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Watch(
                  (context) => Text(
                    'value = ${store.value}  (${parity.value})',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: () => store.dispatch('inc'),
                      child: const Text('dispatch inc'),
                    ),
                    OutlinedButton(
                      onPressed: () => store.dispatch('dec'),
                      child: const Text('dispatch dec'),
                    ),
                    OutlinedButton(
                      onPressed: () => store.dispatch('boom'),
                      child: const Text('dispatch boom (guard)'),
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
                Text(
                  'subscribe() + guard log',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Watch(
                  (context) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final line in log.value.reversed.take(6))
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
