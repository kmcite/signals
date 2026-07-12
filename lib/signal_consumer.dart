import 'package:flutter/material.dart';

import 'effect.dart';
import 'tracking.dart';

/// ===============================================================
/// 7. FLUTTER INTEGRATION (SignalConsumer)
/// ===============================================================

/// A powerful alternative to StatefulWidget that automatically tracks
/// signal reads and rebuilds the UI surgically.
abstract class SignalConsumer extends StatefulWidget {
  const SignalConsumer({super.key});

  /// Called once when the widget is inserted into the tree.
  void init(BuildContext context) {}

  /// Called once when the widget is removed from the tree.
  void dispose(BuildContext context) {}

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

    // Delayed instantiation optimizes memory by guaranteeing it only builds
    // when the framework mounts the widget.
    _effect = Effect(
      _markNeedsBuild,
      debugLabel: 'Widget-${widget.runtimeType}',
    );

    widget.init(context);
  }

  void _markNeedsBuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _effect.unsubscribe();
    widget.dispose(context);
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
