import 'package:flutter/widgets.dart';
import 'package:signals/computed.dart';

/// Dynamic context trackers for reactive runtime discovery
Listener? currentListener;
Computed? currentComputed;

void trackDependency(
  Set<Listener> listeners,
  Set<Computed> computeds,
  dynamic dependency,
) {
  if (currentListener != null && listeners.add(currentListener!)) {
    currentListener!.dependencies.add(dependency);
  }
  if (currentComputed != null && computeds.add(currentComputed!)) {
    currentComputed!.dependencies.add(dependency);
  }
}

/// Coordinates framework reactive updates to UI elements
class Listener {
  Listener(this.notify);
  final VoidCallback notify;
  final dependencies = <dynamic>{};

  void unsubscribe() {
    for (final dep in dependencies) {
      dep.listeners.remove(this);
      if (dep is Computed && dep.listeners.isEmpty && dep.computeds.isEmpty) {
        dep.cleanUpUpstreamConnections();
      }
    }
    dependencies.clear();
  }
}
