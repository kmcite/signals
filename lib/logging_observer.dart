import 'package:flutter/foundation.dart';
import 'signal_observer.dart';

/// A concrete implementation of [SignalObserver] for minimal console logging.
class LoggingSignalObserver extends SignalObserver {
  LoggingSignalObserver() {
    on<SignalCreated>((s) {
      debugPrint(
        '[CREATED ][${s.signal.debugLabel ?? 'NO-NAME'}][${s.signal.value}]',
      );
    });
    on<SignalUpdated>((s) {
      debugPrint(
        '[UPDATED ][${s.signal.debugLabel ?? 'NO-NAME'}][${s.signal.value}]',
      );
    });
    on<ComputedIsTriggeredDirty>((s) {
      debugPrint(
        '[MARKED  ][${s.computed.debugLabel ?? 'NO-NAME'}]',
      );
    });
    on<ComputedBeingEvaluated>((s) {
      debugPrint(
        '[COMPUTED][${s.computed.debugLabel ?? 'NO-NAME'}][EVALUATED]${s.newValue}',
      );
    });
    on<EffectTriggered>((s) {
      final status = s.isDeferred ? 'BATCHING' : 'TRIGGERED';
      debugPrint('[EFFECT  ][${s.effect.debugLabel ?? 'NO-NAME'}][$status]');
    });
    on<BatchStarted>((s) {
      debugPrint('[STARTED ][BATCH][${s.depth} DEPTH]');
    });
    on<BatchEnded>((s) {
      debugPrint('[ENDED   ][BATCH][${s.flushedCount} AFFECTED]');
    });
  }
}
