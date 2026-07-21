import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

void main() {
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: SignalProviderShowcase()));
}

final showCaseProvider = provider(ShowCaseController.new);

class ShowCaseController extends Controller {
  ShowCaseController(super.ref);

  /// Example providers
  final counterProvider = signalProvider((ref) => 0, name: 'counterProvider');
  final flagProvider = signalProvider((ref) => false, name: 'flagProvider');
  late final statusProvider = computedProvider(
    (ref) {
      final count = ref(counterProvider).value;
      final flag = ref(flagProvider).value;
      return 'Count: $count • Flag: ${flag ? "ON" : "OFF"}';
    },
    name: 'statusProvider',
  );

  void incrementCounter() {
    ref(counterProvider).value++;
  }

  void toggleFlag() {
    ref(flagProvider).value = !ref(flagProvider).value;
  }

  void batchUpdate() {
    batch(() {
      ref(counterProvider).value += 5;
      ref(flagProvider).value = !ref(flagProvider).value;
    });
  }

  void createEffect() {
    effect(() {
      // Effect body reads signals to register dependencies
      print(ref(flagProvider)());
      print(ref(counterProvider)());
      // No side-effects here, just demonstration
    });
  }
}

/// Beautiful UI showcase for Signals & Providers
class SignalProviderShowcase extends ProviderConsumer {
  const SignalProviderShowcase({super.key});

  @override
  Widget build(BuildContext context, Ref ref) {
    // Access providers via globalContainer
    final controller = ref(showCaseProvider);
    final counter = globalContainer(controller.counterProvider);
    final flag = globalContainer(controller.flagProvider);
    final status = globalContainer(controller.statusProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Signals & Providers Showcase')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            // Signals card
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Signals',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Text('counterSignal: ${counter()}', style: const TextStyle(fontSize: 16)),
                    Text(
                      'flagSignal: ${flag() ? "ON" : "OFF"}',
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: controller.incrementCounter,
                          icon: const Icon(Icons.add),
                          label: const Text('Increment'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: controller.toggleFlag,
                          icon: const Icon(Icons.toggle_on),
                          label: const Text('Toggle Flag'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Computed card
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Computed',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'combinedStatus: ${status()}',
                      style: const TextStyle(fontSize: 16, color: Colors.blue),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Batch & Effect card
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Batch & Effect',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: controller.batchUpdate,
                      icon: const Icon(Icons.batch_prediction),
                      label: const Text('Run Batch Update'),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: controller.createEffect,
                      icon: const Icon(Icons.flash_on),
                      label: const Text('Create Effect'),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Providers card
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Providers',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 12),
                    Text('counterProvider -> Signal<int>'),
                    Text('flagProvider -> Signal<bool>'),
                    Text('statusProvider -> Computed<String>'),
                    SizedBox(height: 8),
                    Text(
                      'Providers are resolved via globalContainer.call(provider)',
                      style: TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
