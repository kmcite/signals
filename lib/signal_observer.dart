import 'package:signals/effect.dart';

import 'computed.dart';
import 'signal.dart';

/// ===============================================================
/// 1. OBSERVER API (Telemetry & Logging)
/// ===============================================================

/// Interface to hook into the reactivity engine's lifecycle events.
/// Useful for dev-tools, analytics, or debugging. Set to [null] in
/// production for zero-overhead performance.
abstract interface class SignalObserver {
  void onSignalUpdated(Signal signal, Object? newValue);
  void onComputedDirty(Computed computed);
  void onComputedEvaluated(Computed computed, Object? newValue);
  void onEffectTriggered(Effect effect, {required bool isDeferred});
  void onBatchStarted(int depth);
  void onBatchEnded(int depth, int flushedCount);
}
