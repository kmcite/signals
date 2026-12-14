import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

import 'core_screen.dart';

class TimersScreen extends StatefulWidget {
  const TimersScreen({super.key});

  @override
  State<TimersScreen> createState() => _TimersScreenState();
}

class _TimersScreenState extends State<TimersScreen> {
  // All timer signals share start()/stop()/reset()/isRunning and must be
  // disposed when the widget goes away.
  final clock = clockSignal(name: 'clock');
  final countdown = countdownSignal(
    const Duration(seconds: 10),
    name: 'countdown',
  );
  final stopwatch = stopwatchSignal(name: 'stopwatch');
  late final periodic = periodicSignal<int>(
    period: const Duration(milliseconds: 500),
    builder: (tick) => tick,
    name: 'periodic',
  );
  final heartbeat = heartbeatSignal(
    period: const Duration(milliseconds: 300),
    name: 'heartbeat',
  );

  @override
  void dispose() {
    clock.dispose();
    countdown.dispose();
    stopwatch.dispose();
    periodic.dispose();
    heartbeat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Timer signals',
      explanation:
          'Ready-made ticking signals: a wall clock, a countdown, a '
          'stopwatch, a periodic value builder and a heartbeat. Each exposes '
          'start/stop/reset/isRunning.',
      children: [
        _TimerCard(
          title: 'clockSignal',
          controls: _controls(clock),
          child: Watch(
            (context) => Text(
              '${clock.value}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        _TimerCard(
          title: 'countdownSignal(10s)',
          controls: _controls(countdown),
          child: Watch(
            (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(
                  value: countdown.value.inMilliseconds / 10000,
                ),
                Text(
                  '${countdown.value.inSeconds}s left'
                  '${countdown.isFinished ? ' — finished!' : ''}',
                ),
              ],
            ),
          ),
        ),
        _TimerCard(
          title: 'stopwatchSignal',
          controls: _controls(stopwatch),
          child: Watch(
            (context) => Text(
              '${(stopwatch.value.inMilliseconds / 1000).toStringAsFixed(1)}s',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        _TimerCard(
          title: 'periodicSignal (tick counter)',
          controls: _controls(periodic),
          child: Watch((context) => Text('tick #${periodic.value}')),
        ),
        _TimerCard(
          title: 'heartbeatSignal',
          controls: _controls(heartbeat),
          child: Watch(
            (context) => Icon(
              Icons.favorite,
              color: heartbeat.value ? Colors.red : Colors.grey,
              size: 32,
            ),
          ),
        ),
      ],
    );
  }

  Widget _controls(TimerSignal timer) {
    return Watch(
      (context) => Wrap(
        spacing: 8,
        children: [
          FilledButton.tonal(
            onPressed: timer.isRunning ? null : timer.start,
            child: const Text('start'),
          ),
          OutlinedButton(
            onPressed: timer.isRunning ? timer.stop : null,
            child: const Text('stop'),
          ),
          OutlinedButton(onPressed: timer.reset, child: const Text('reset')),
        ],
      ),
    );
  }
}

class _TimerCard extends StatelessWidget {
  const _TimerCard({
    required this.title,
    required this.controls,
    required this.child,
  });

  final String title;
  final Widget controls;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            child,
            const SizedBox(height: 8),
            controls,
          ],
        ),
      ),
    );
  }
}
