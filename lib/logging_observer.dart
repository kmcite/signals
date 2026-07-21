import 'package:flutter/foundation.dart';
import 'package:signals/provider_observer.dart';

import 'signal_observer.dart';

/// A concrete implementation of [SignalObserver] for minimal console logging.
class LoggingSignalObserver extends SignalObserver {
  LoggingSignalObserver();

  @override
  void onSignalCreated(String signalName) {
    debugPrint('[${signalName}][signalCreated]');
  }

  @override
  void onSignalUpdated(String signalName, Object? newValue) {
    debugPrint('[${signalName}][signalUpdated][$newValue]');
  }

  @override
  void onComputedCreated(String computedName) {
    debugPrint('[${computedName}][computedCreated]');
  }

  @override
  void onComputedUpdated(String computedName, Object? newValue) {
    debugPrint('[${computedName}][computedUpdated][value][$newValue]');
  }

  @override
  void onEffectCreated(String effectName) {
    debugPrint('[${effectName}][effectCreated]');
  }

  @override
  void onEffectTriggered(String effectName, String phase) {
    debugPrint('[${effectName}][effectTriggered][${phase}]');
  }

  @override
  void onBatchStarted(String batchName) {
    debugPrint('[${batchName}][batchStarted]');
  }

  @override
  void onBatchEnded(String batchName) {
    debugPrint('[${batchName}][batchEnded]');
  }

  @override
  void onSignalConsumerRegistered(String consumerName, String reactiveName) {
    debugPrint('[${consumerName}][signalConsumerRegistered][${reactiveName}]');
  }
}

class LoggingProviderObserver extends ProviderObserver {
  @override
  void onProviderCreated(String providerName, Object? value) {
    debugPrint('[${providerName}][providerCreated][$value]');
  }

  @override
  void onProviderRead(String providerName, Object? value) {
    debugPrint('[${providerName}][providerRead][$value]');
  }

  @override
  void onProviderRegistered(String providerName) {
    debugPrint('[${providerName}][providerRegistered]');
  }

  @override
  void onProviderDisposed(String providerName, Object? previousValue) {
    debugPrint('[${providerName}][providerDisposed][$previousValue]');
  }
}
