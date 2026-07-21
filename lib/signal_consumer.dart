import 'package:flutter/widgets.dart';

import 'provider.dart';
import 'signal.dart';
import 'subscriber.dart';

/// -----------------------------
/// Widget Binding (SignalConsumer)
/// -----------------------------

abstract class SignalConsumer extends StatefulWidget {
  const SignalConsumer({super.key});

  /// Provide a debug name via overriding this getter if desired.
  String get debugName => runtimeType.toString();

  Widget build(BuildContext context);

  @override
  State<SignalConsumer> createState() => _SignalConsumerState();
}

class _SignalConsumerState extends State<SignalConsumer> {
  final List<ValueNotifier<dynamic>> _subscribedNotifiers = <ValueNotifier<dynamic>>[];

  /// Debug name for this widget instance
  late final String debugName = '${widget.debugName}#${hashCode}';

  late final VoidCallback _rebuild = () {
    if (mounted) setState(() {});
  };

  @override
  Widget build(BuildContext context) {
    // detach previous listeners
    for (final n in _subscribedNotifiers) {
      n.removeListener(_rebuild);
    }
    _subscribedNotifiers.clear();

    // set global observer so accessed signals register this widget's rebuild callback
    final prevObserver = globalObserver;
    globalObserver = _rebuild;

    // clear global tracking list before building so we capture only this build's dependencies
    trackedNotifiers.clear();

    try {
      return widget.build(context);
    } finally {
      Signal.observer?.onSignalConsumerRegistered(
        debugName,
        trackedNotifiers.map((n) => n.name).join(', '),
      );
      // capture dependencies observed during build and subscribe to them
      _subscribedNotifiers.addAll(trackedNotifiers);
      for (final n in _subscribedNotifiers) {
        n.addListener(_rebuild);
      }
      // restore previous global observer
      globalObserver = prevObserver;
    }
  }

  @override
  void dispose() {
    for (final n in _subscribedNotifiers) {
      n.removeListener(_rebuild);
    }
    _subscribedNotifiers.clear();
    super.dispose();
  }
}

abstract class ProviderConsumer extends StatefulWidget {
  const ProviderConsumer({super.key});

  /// Provide a debug name via overriding this getter if desired.
  String get debugName => runtimeType.toString();

  Widget build(BuildContext context, Ref ref);

  @override
  State<ProviderConsumer> createState() => _ProviderConsumerState();
}

class _ProviderConsumerState extends State<ProviderConsumer> {
  final List<ValueNotifier<dynamic>> _subscribedNotifiers = <ValueNotifier<dynamic>>[];

  /// Debug name for this widget instance
  late final String debugName = '${widget.debugName}#${hashCode}';

  late final VoidCallback _rebuild = () {
    if (mounted) setState(() {});
  };

  @override
  Widget build(BuildContext context) {
    // detach previous listeners
    for (final n in _subscribedNotifiers) {
      n.removeListener(_rebuild);
    }
    _subscribedNotifiers.clear();

    // set global observer so accessed signals register this widget's rebuild callback
    final prevObserver = globalObserver;
    globalObserver = _rebuild;

    // clear global tracking list before building so we capture only this build's dependencies
    trackedNotifiers.clear();

    try {
      return widget.build(context, Ref(globalContainer));
    } finally {
      Signal.observer?.onSignalConsumerRegistered(
        debugName,
        trackedNotifiers.map((n) => n.name).join(', '),
      );
      // capture dependencies observed during build and subscribe to them
      _subscribedNotifiers.addAll(trackedNotifiers);
      for (final n in _subscribedNotifiers) {
        n.addListener(_rebuild);
      }
      // restore previous global observer
      globalObserver = prevObserver;
    }
  }

  @override
  void dispose() {
    for (final n in _subscribedNotifiers) {
      n.removeListener(_rebuild);
    }
    _subscribedNotifiers.clear();
    super.dispose();
  }
}
