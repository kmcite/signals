import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:signals/signals.dart';

/// ===============================================================
/// 5. STREAM INTEROPERABILITY
/// ===============================================================

/// Converts any Dart Stream into a synchronous, reactive Signal.
class StreamSignal<T> extends Signal<T> {
  StreamSignal(Stream<T> stream, {required T initialValue, super.name}) : super(initialValue) {
    _subscription = stream.listen((data) {
      value = data;
    });
  }

  late final StreamSubscription<T> _subscription;

  /// Frees up memory and stops listening to the stream.
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

/// Extension to convert any Observable (Signal) into a Dart Stream.
extension ObservableStreamExtension<T> on Signal<T> {
  Stream<T> asStream() {
    late VoidCallback unsubscribe;
    late StreamController<T> controller;

    controller = StreamController<T>(
      onListen: () {
        unsubscribe = () => removeListener(
          () => controller.add(value),
        );
      },
      onCancel: () => unsubscribe(),
    );

    return controller.stream;
  }
}
