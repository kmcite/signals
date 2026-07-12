import 'package:flutter/foundation.dart';
import 'package:signals/effect.dart';

import 'computed.dart';
import 'signal.dart';
import 'signal_observer.dart';

/// A concrete implementation of [SignalObserver] for minimal console logging.
class LoggingSignalObserver implements SignalObserver {
  const LoggingSignalObserver();

  @override
  void onSignalUpdated(Signal signal, Object? newValue) {
    debugPrint(
      '⚡ Signal(${signal.debugLabel ?? 'unnamed'}) updated -> $newValue',
    );
  }

  @override
  void onComputedDirty(Computed computed) {
    debugPrint('🔄 Computed(${computed.debugLabel ?? 'unnamed'}) marked dirty');
  }

  @override
  void onComputedEvaluated(Computed computed, Object? newValue) {
    debugPrint(
      '⚙️ Computed(${computed.debugLabel ?? 'unnamed'}) re-evaluated: $newValue',
    );
  }

  @override
  void onEffectTriggered(Effect effect, {required bool isDeferred}) {
    final status = isDeferred ? 'deferred to batch' : 'triggered immediately';
    debugPrint('🔔 Effect(${effect.debugLabel ?? 'unnamed'}) $status.');
  }

  @override
  void onBatchStarted(int depth) {
    debugPrint('📦 Batch started (Depth: $depth)');
  }

  @override
  void onBatchEnded(int depth, int flushedCount) {
    debugPrint('🚀 Batch ended. Flushed $flushedCount effects.');
  }
}
