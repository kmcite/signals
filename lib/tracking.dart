import 'package:flutter/widgets.dart';
import 'package:signals/computed.dart';

/// ===============================================================
/// 1. Core Interfaces & Tracking (Optimized for AOT Compilation)
/// ===============================================================

/// Replaces `dynamic` to allow Dart's AOT compiler to optimize memory and speed.
abstract class Trackable {
  Set<Listener> get listeners;
  Set<Computed> get computeds;
  void removeListener(Listener listener);
  void removeComputed(Computed computed);
}

/// Dynamic context trackers
Listener? currentListener;
Computed? currentComputed;

void trackDependency(Trackable dependency) {
  if (currentListener != null && dependency.listeners.add(currentListener!)) {
    currentListener!.dependencies.add(dependency);
  }
  if (currentComputed != null && dependency.computeds.add(currentComputed!)) {
    currentComputed!.dependencies.add(dependency);
  }
}

class Listener {
  Listener(this.notify);
  final VoidCallback notify;
  final dependencies = <Trackable>{}; // Strongly typed instead of dynamic

  void unsubscribe() {
    for (final dep in dependencies) {
      dep.removeListener(this);
    }
    dependencies.clear();
  }
}
