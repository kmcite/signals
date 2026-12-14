import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

import 'core_screen.dart';

/// A plain provider: resolved lazily and cached per ProviderScope.
final greetingProvider = provider<String>(
  (_) => 'Hello from provider!',
  name: 'greeting',
);

/// Providers can create reactive objects too.
final counterProvider = provider<Signal<int>>(
  (_) => signal<int>(0, name: 'diCounter'),
  name: 'counter',
);

/// A lazyProvider has no factory — every scope must supply an override.
final configProvider = lazyProvider<String>(name: 'config');

class ProvidersScreen extends StatelessWidget {
  const ProvidersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Riverpod-style DI',
      explanation:
          'provider() declares a lazily-created, cached dependency. Read it '
          'with p(context) or context(p). lazyProvider() must be filled in by '
          'a ProviderScope override — nested scopes can substitute values.',
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Builder(
              builder: (context) {
                // Root scope: no override anywhere → lazyProvider throws.
                String config;
                try {
                  config = configProvider(context);
                } catch (e) {
                  config = '(unimplemented: no override in this scope)';
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('greetingProvider: ${greetingProvider(context)}'),
                    const SizedBox(height: 4),
                    Text('configProvider (root scope): $config'),
                  ],
                );
              },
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
                  'Counter from counterProvider (tracked in Watch):',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Builder(
                  builder: (context) => Column(
                    children: [
                      Watch(
                        // context(p) is the same read as p(context).
                        (context) => Text(
                          '${context(counterProvider).value}',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      FilledButton(
                        onPressed: () => counterProvider(context).value++,
                        child: const Text('increment'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            // Nested ProviderScope with an override for the lazyProvider.
            child: ProviderScope(
              overrides: [configProvider.override('override: production')],
              child: Builder(
                builder: (context) => Text(
                  'configProvider (nested scope): ${configProvider(context)}',
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
