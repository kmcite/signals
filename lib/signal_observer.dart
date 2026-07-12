import 'dart:async' show FutureOr;

import 'computed.dart';
import 'effect.dart';
import 'signal.dart';

/// EVENTS

sealed class SignalEvents {
  const SignalEvents();
}

class SignalCreated extends SignalEvents {
  final Signal signal;
  const SignalCreated(this.signal);
}

class SignalUpdated extends SignalEvents {
  final Signal signal;
  final Object? newValue;

  const SignalUpdated(this.signal, this.newValue);
}

class ComputedIsTriggeredDirty extends SignalEvents {
  final Computed computed;

  const ComputedIsTriggeredDirty(this.computed);
}

class ComputedBeingEvaluated extends SignalEvents {
  final Computed computed;
  final Object? newValue;
  const ComputedBeingEvaluated(this.computed, this.newValue);
}

class EffectTriggered extends SignalEvents {
  final Effect effect;
  final bool isDeferred;
  const EffectTriggered(this.effect, {this.isDeferred = false});
}

class BatchStarted extends SignalEvents {
  final int depth;
  const BatchStarted(this.depth);
}

class BatchEnded extends SignalEvents {
  final int depth;
  final int flushedCount;

  const BatchEnded(this.depth, this.flushedCount);
}

typedef EventHandler<T> = FutureOr<void> Function(T event);

mixin class EventMixin<E extends Object> {
  final Map<Type, EventHandler<Object>> _handlers = {};

  /// Registers a handler for a event type.
  ///
  /// Example:
  /// on<LoginEvent>(_login);
  /// on<RefreshEvent>(_refresh);
  void on<T extends E>(EventHandler<T> handler) {
    final type = T;

    assert(
      !_handlers.containsKey(type),
      'A handler for $type has already been registered.',
    );

    _handlers[type] = (event) => handler(event as T);
  }

  /// Dispatches a event.
  ///
  /// Example:
  /// controller(LoginEvent());
  Future<void> call(E event) async {
    final handler = _handlers[event.runtimeType];

    if (handler == null) {
      throw UnsupportedError(
        'No handler registered for ${event.runtimeType}.',
      );
    }

    await handler(event);
  }
}

abstract class SignalObserver with EventMixin<SignalEvents> {}
