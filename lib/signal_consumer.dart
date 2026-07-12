import 'dart:async';
import 'package:flutter/material.dart';

import 'effect.dart';
import 'subscriber.dart';

/// ===============================================================
/// FLUTTER INTEGRATION (SignalConsumer)
/// ===============================================================

abstract class SignalConsumer extends StatefulWidget {
  const SignalConsumer({super.key});

  /// Called once when the widget is inserted into the tree.
  void init(BuildContext context) {}

  /// Called once when the widget is removed from the tree.
  /// Note: Context is not available here as the widget is unmounted.
  void dispose() {}

  /// Builds the UI. Any Signals read inside this method are automatically tracked.
  Widget build(BuildContext context);

  @override
  State<SignalConsumer> createState() => _SignalConsumerState();
}

class _SignalConsumerState extends State<SignalConsumer> {
  late final Effect _effect;

  @override
  void initState() {
    super.initState();

    _effect = Effect(
      _markNeedsBuild,
      debugLabel: '${widget.runtimeType}',
    );

    // FIX: Ensure the widget is still mounted before executing init logic.
    scheduleMicrotask(() {
      if (!mounted) return;
      widget.init(context);
    });
  }

  void _markNeedsBuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _effect.unsubscribe();
    // FIX: dispose no longer relies on context, preventing access after unmount.
    widget.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Clear old dependencies to accurately track changing `if`/`else` branches.
    _effect.unsubscribe();

    final previousSubscriber = currentSubscriber;
    currentSubscriber = _effect;

    try {
      return widget.build(context);
    } finally {
      currentSubscriber = previousSubscriber;
    }
  }
}
