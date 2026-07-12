import 'package:flutter/material.dart'
    show StatefulWidget, Widget, BuildContext, State;
import 'package:signals/tracking.dart';

/// ===============================================================
/// SignalConsumer Widget
/// ===============================================================
abstract class SignalConsumer extends StatefulWidget {
  const SignalConsumer({super.key});
  Widget build(BuildContext context);

  @override
  State<SignalConsumer> createState() => _SignalConsumerState();
}

class _SignalConsumerState extends State<SignalConsumer> {
  late final _listener = Listener(() {
    if (mounted) setState(() {});
  });

  @override
  void dispose() {
    _listener.unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _listener.unsubscribe(); // Reset tracking for this build phase

    final previousListener = currentListener;
    currentListener = _listener;

    try {
      return widget.build(context);
    } finally {
      currentListener = previousListener;
    }
  }
}
