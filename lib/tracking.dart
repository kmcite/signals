
import 'observable.dart';

/// ===============================================================
/// 2. CORE GRAPH TRACKING & BATCHING ENGINE
/// ===============================================================

/// Represents any node that reacts to an [Observable]
abstract class Subscriber {
  Set<Observable> get dependencies;
  void markDirty();
}

/// Dynamic tracker pointer for automatic dependency collection
Subscriber? currentSubscriber;

void trackDependency(Observable dependency) {
  if (currentSubscriber != null &&
      dependency.subscribers.add(currentSubscriber!)) {
    currentSubscriber!.dependencies.add(dependency);
  }
}

