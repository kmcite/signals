import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

class CounterPage extends StatelessWidget {
  const CounterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: CounterView(),
      ),
    );
  }
}

class CounterView extends SignalConsumer {
  const CounterView({super.key});

  static final counter = signal(0);

  static final doubled = computed(
    () => counter.value * 2,
  );

  static final isEven = computed(
    () => counter.value.isEven,
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          "Counter: ${counter.value}",
          style: const TextStyle(fontSize: 32),
        ),

        Text(
          "Doubled: ${doubled.value}",
        ),

        Text(
          isEven.value ? "Even" : "Odd",
        ),

        const SizedBox(height: 16),

        FilledButton(
          onPressed: () => counter.value--,
          child: const Text("-"),
        ),

        FilledButton(
          onPressed: () => counter.value++,
          child: const Text("+"),
        ),

        FilledButton(
          onPressed: () => counter.value = 0,
          child: const Text("Reset"),
        ),
      ],
    );
  }
}
