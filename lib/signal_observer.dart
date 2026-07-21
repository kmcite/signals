/// -----------------------------
/// Observer Interfaces (new unified system)
/// -----------------------------

/// Signal lifecycle observer interface.
/// Client code can set `Signal.observer = MySignalObserver();`
abstract class SignalObserver {
  /// Called when a Signal instance is created.
  void onSignalCreated(String signalName) {}

  /// Called when a Signal's value is updated.
  void onSignalUpdated(String signalName, Object? newValue) {}

  /// Called when a Computed instance is created.
  void onComputedCreated(String computedName) {}

  /// Called when a Computed's value is updated.
  void onComputedUpdated(String computedName, Object? newValue) {}

  /// Called when an Effect is created.
  void onEffectCreated(String effectName) {}

  /// Called when an Effect is triggered. `phase` can be 'scheduled', 'running', 'completed'.
  void onEffectTriggered(String effectName, String phase) {}

  /// Called when a Batch starts.
  void onBatchStarted(String batchName) {}

  /// Called when a Batch ends.
  void onBatchEnded(String batchName) {}
  void onSignalConsumerRegistered(String consumerName, String reactiveName) {}
}
