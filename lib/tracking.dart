import 'package:flutter/foundation.dart' show debugPrint, VoidCallback;

import 'computed.dart';
import 'observable.dart';

/// ===============================================================
/// 1. Unified Graph Interfaces & Batching Engine
/// ===============================================================

abstract class Subscriber {
  Set<Observable> get dependencies;
  void markDirty();
}

Subscriber? currentSubscriber;

void trackDependency(Observable dependency) {
  if (currentSubscriber != null &&
      dependency.subscribers.add(currentSubscriber!)) {
    currentSubscriber!.dependencies.add(dependency);
  }
}

/// Batching State
int _batchDepth = 0;
final _batchedListeners = <Listener>{};

/// Groups multiple signal updates into a single UI rebuild/listener trigger.
void batch(void Function() fn) {
  _batchDepth++;
  if (enableReactivityLogging)
    debugPrint('📦 Batch started (Depth: $_batchDepth)');

  try {
    fn();
  } finally {
    _batchDepth--;
    if (_batchDepth == 0) {
      if (_batchedListeners.isNotEmpty) {
        if (enableReactivityLogging) {
          debugPrint(
            '🚀 Batch ended. Flushing ${_batchedListeners.length} listeners.',
          );
        }
        // Copy to fixed list to prevent concurrent modification if listeners trigger more updates
        final listenersToUpdate = _batchedListeners.toList(growable: false);
        _batchedListeners.clear();
        for (final listener in listenersToUpdate) {
          listener.notify();
        }
      } else if (enableReactivityLogging) {
        debugPrint('🚀 Batch ended. No listeners to flush.');
      }
    }
  }
}

/// ===============================================================
/// 5. Listener (Effect) & UI Consumer
/// ===============================================================

class Listener implements Subscriber {
  Listener(this.notify, {this.debugLabel});
  final VoidCallback notify;
  final String? debugLabel;

  @override
  final dependencies = <Observable>{};

  @override
  void markDirty() {
    if (_batchDepth > 0) {
      _batchedListeners.add(this);
      if (enableReactivityLogging)
        debugPrint('⏳ Listener(${debugLabel ?? 'unnamed'}) deferred to batch.');
    } else {
      if (enableReactivityLogging)
        debugPrint(
          '🔔 Listener(${debugLabel ?? 'unnamed'}) triggered immediately.',
        );
      notify();
    }
  }

  void unsubscribe() {
    _batchedListeners.remove(
      this,
    ); // Prevent memory leak if unsubscribed during a batch
    for (final dep in dependencies) {
      dep.removeSubscriber(this);
    }
    dependencies.clear();
  }
}
