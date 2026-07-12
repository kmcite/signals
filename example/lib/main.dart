import 'dart:async';
import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

// Note: This assumes all the previous engine code and extensions
// are imported here (e.g., from 'package:my_app/core/reactivity.dart').

void main() {
  // 1. TELEMETRY: Attach the observer before the app starts.
  // In production, simply remove this line for zero-overhead performance.
  Signal.observer = LoggingSignalObserver();

  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ICUPatientMonitorView(),
    ),
  );
}

/// A mock stream to simulate incoming heart rate vitals from a hardware monitor
Stream<int> mockHeartRateStream() async* {
  int hr = 75;
  while (true) {
    await Future.delayed(const Duration(seconds: 1));
    hr += (DateTime.now().second % 5 == 0) ? 15 : -3; // Random spikes
    yield hr;
  }
}

final Signal<String?> patientName = nullSignal<String>(
  debugLabel: 'patientName',
);
final Signal<bool> isDoctorOnCall = signal(false, debugLabel: 'isDoctorOnCall');
final StreamSignal<int> heartRate = streamSignal(
  mockHeartRateStream(),
  75,
  debugLabel: 'heartRate',
);
late final Computed<String> alertStatus = computed(() {
  final hr = heartRate.value;
  if (hr > 100) return 'CRITICAL: Tachycardia';
  if (hr < 50) return 'CRITICAL: Bradycardia';
  return 'STABLE';
}, debugLabel: 'alertStatus');

late final VoidCallback _criticalAlertUnsubscribe = alertStatus.subscribe((
  status,
) {
  if (status.startsWith('CRITICAL') && !isDoctorOnCall.value) {
    debugPrint('🚨 PAGING DOCTOR: Patient requires immediate attention!');
  }
});

// 2. SIGNAL CONSUMER: Replaces StatefulWidget, tracking dependencies automatically
class ICUPatientMonitorView extends SignalConsumer {
  const ICUPatientMonitorView({super.key});

  @override
  void dispose() {
    // Clean up streams and manual subscriptions to prevent memory leaks
    heartRate.dispose();
    _criticalAlertUnsubscribe();
  }

  void _admitNewPatient() {
    // 8. BATCHING: Grouping multiple state changes into a single UI rebuild
    batch(() {
      patientName.value = 'Ahmad Khan';
      isDoctorOnCall.value = true;
      // The UI will only rebuild ONCE after this block finishes.
    });
  }

  @override
  Widget build(BuildContext context) {
    // Every time we read `.value` or `()` inside build, it tracks the dependency.

    // 9. EXTENSIONS: Using your custom functional helpers
    final displayName = patientName.whenNull(
      'No Patient Assigned',
      (value) => value,
    );
    final cardColor = isDoctorOnCall.choose(
      Colors.blue.shade50,
      Colors.grey.shade200,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Bed 4 - Telemetry')),
      body: ListView(
        padding: const EdgeInsets.all(kSpacing * 2),
        children: [
          Card(
            color: cardColor,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Patient: $displayName',
                    style: const TextStyle(fontSize: 20),
                  ),
                  const SizedBox(height: kSpacing * 2),

                  // Notice how we read the computed value directly here
                  Text(
                    'Status: ${alertStatus()}',
                    style: TextStyle(
                      color: alertStatus().startsWith('CRITICAL')
                          ? Colors.red
                          : Colors.green,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: kSpacing * 2),

                  Text(
                    'BPM: ${heartRate()}',
                    style: const TextStyle(fontSize: 32),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: kSpacing * 3),

          ElevatedButton.icon(
            // 10. MUTATION EXTENSION: Using your `.toggle()` logic cleanly
            onPressed: () => isDoctorOnCall.toggle(),
            icon: Icon(isDoctorOnCall.choose(Icons.person, Icons.person_off)),
            label: Text(isDoctorOnCall.choose('End Shift', 'Start Shift')),
          ),
          const SizedBox(height: kSpacing),

          OutlinedButton(
            onPressed: _admitNewPatient,
            child: const Text('Admit New Patient (Batch Test)'),
          ),
        ],
      ),
    );
  }
}
