import 'package:flutter/foundation.dart';

import 'signal.dart';
import 'subscriber.dart';

final List<VoidCallback> scheduledObservers = <VoidCallback>[];
bool isBatching = false;

int _batchCounter = 0;

void batch(void Function() fn) {
  final batchName = 'batch#${_batchCounter++}';
  // notify static Signal observer
  try {
    Signal.observer?.onBatchStarted(batchName);
  } catch (_) {}
  isBatching = true;
  try {
    fn();
  } finally {
    isBatching = false;
    final queue = List<VoidCallback>.from(scheduledObservers);
    scheduledObservers.clear();
    for (final cb in queue) {
      try {
        cb();
      } catch (_) {}
    }
    // notify static Signal observer
    try {
      Signal.observer?.onBatchEnded(batchName);
    } catch (_) {}
  }
}

int _effectCounter = 0;

void effect(void Function() fn) {
  final effectName = 'effect#${_effectCounter++}';

  // notify static Signal observer that an effect was created
  try {
    Signal.observer?.onEffectCreated(effectName);
  } catch (_) {}

  // Each effect gets its own callback that re-runs the effect body when dependencies change.
  late VoidCallback effectCallback;

  void runEffect() {
    // notify static observer that effect is triggered (scheduled)
    try {
      Signal.observer?.onEffectTriggered(effectName, 'scheduled');
    } catch (_) {}

    // If batching, schedule this effect to run after batch completes.
    if (isBatching) {
      if (!scheduledObservers.contains(effectCallback)) {
        scheduledObservers.add(effectCallback);
      }
      return;
    }

    // Remove any listeners that were registered during previous run
    for (final d in trackedNotifiers) {
      d.removeListener(effectCallback);
    }
    trackedNotifiers.clear();

    // Run the effect while collecting dependencies
    final prevObserver = globalObserver;
    globalObserver = effectCallback;
    try {
      // notify static observer that effect is running
      try {
        Signal.observer?.onEffectTriggered(effectName, 'running');
      } catch (_) {}

      fn();

      // notify static observer that effect completed
      try {
        Signal.observer?.onEffectTriggered(effectName, 'completed');
      } catch (_) {}
    } finally {
      globalObserver = prevObserver;
    }
  }

  effectCallback = () {
    runEffect();
  };

  // initial run (collects dependencies and registers listeners)
  runEffect();
}
