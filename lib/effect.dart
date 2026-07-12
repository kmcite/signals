import 'package:flutter/material.dart';

import 'observable.dart';
import 'signal.dart';
import 'tracking.dart';

/// ===============================================================
/// 6. EFFECT (The Sink)
/// ===============================================================

/// Represents a side-effect (like a UI rebuild or a callback closure)
class Effect implements Subscriber {
  Effect(this.notify, {this.debugLabel});
  final VoidCallback notify;
  final String? debugLabel;

  @override
  final dependencies = <Observable>{};

  @override
  void markDirty() {
    if (_batchDepth > 0) {
      _batchedEffects.add(this);
      Signal.observer?.onEffectTriggered(this, isDeferred: true);
    } else {
      Signal.observer?.onEffectTriggered(this, isDeferred: false);
      notify();
    }
  }

  void unsubscribe() {
    _batchedEffects.remove(
      this,
    ); // Prevent memory leaks if unsubscribed during batching
    for (final dep in dependencies) {
      dep.removeSubscriber(this);
    }
    dependencies.clear();
  }
}

int _batchDepth = 0;
final _batchedEffects = <Effect>{};

/// Groups multiple signal updates into a single UI rebuild or effect trigger.
void batch(void Function() fn) {
  _batchDepth++;
  Signal.observer?.onBatchStarted(_batchDepth);

  try {
    fn();
  } finally {
    _batchDepth--;
    if (_batchDepth == 0) {
      // Snapshot to avoid concurrent modifications if effects trigger new updates
      final effectsToUpdate = _batchedEffects.toList(growable: false);
      _batchedEffects.clear();

      Signal.observer?.onBatchEnded(_batchDepth, effectsToUpdate.length);

      for (final effect in effectsToUpdate) {
        effect.notify();
      }
    }
  }
}
