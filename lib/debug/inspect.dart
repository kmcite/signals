import 'package:flutter/widgets.dart';
import 'package:signals/collections/collections.dart';
import 'package:signals/core/core.dart';
import 'package:signals/core/signals.dart';
import 'package:signals/signal_consumer/signal_consumer.dart';
import 'package:signals/timers/timer_signals.dart';

/// Clips [text] for one-line display.
String truncate(String text, [int max = 80]) =>
    text.length <= max ? text : '${text.substring(0, max)}…';

/// Human-readable component kind for a reactive-graph node. Most specific
/// types first — timer signals are Signals, collections are not.
String debugKindOf(NodeMixin node) {
  if (node is ClockSignal) return 'Clock';
  if (node is CountdownSignal) return 'Countdown';
  if (node is StopwatchSignal) return 'Stopwatch';
  if (node is HeartbeatSignal) return 'Heartbeat';
  if (node is PeriodicSignal) return 'Periodic timer';
  if (node is ListSignal) return 'ListSignal';
  if (node is SetSignal) return 'SetSignal';
  if (node is MapSignal) return 'MapSignal';
  if (node is Effect) return 'Effect';
  if (node is Signal) return 'Signal';
  if (node is Node) return 'Node (${node.runtimeType})';
  if (node is Element) return 'Widget consumer';
  return '${node.runtimeType}';
}

/// Grouping key for the Nodes list and Overview breakdown.
String debugSectionOf(NodeMixin node) {
  if (node is PeriodicTimerSignal) return 'Timers';
  if (node is ListSignal || node is SetSignal || node is MapSignal) {
    return 'Collections';
  }
  if (node is Signal) return 'Signals';
  if (node is Effect) return 'Effects';
  if (node is Node) return 'Nodes';
  if (node is Element) return 'Widget consumers';
  return 'Other';
}

/// The node's current value, where cheaply available. Reads through the
/// tracked getters so calling inside a [Watch] keeps the display live.
String? debugValueOf(NodeMixin node) {
  try {
    if (node is CountdownSignal) {
      return '${node.value} (${node.isRunning ? 'running' : 'stopped'}'
          '${node.isFinished ? ', finished' : ''})';
    }
    if (node is PeriodicTimerSignal) {
      return '${node.value} (${node.isRunning ? 'running' : 'stopped'})';
    }
    if (node is ListSignal) return 'length ${node.value.length} — ${node.value}';
    if (node is SetSignal) return 'length ${node.value.length} — ${node.value}';
    if (node is MapSignal) return 'length ${node.value.length} — ${node.value}';
    if (node is Signal) return '${node.value}';
  } catch (_) {
    return null; // disposed mid-inspection
  }
  return null;
}

/// Display label: the node's `name` where set, otherwise a readable
/// `Type#shortHash` fallback instead of the raw `Node#hashCode` default.
String debugLabelOf(NodeMixin node) {
  final name = node.name;
  if (!name.startsWith('Node#')) return name;
  var type = node.runtimeType.toString();
  if (type.startsWith('_')) type = type.substring(1);
  return '$type#${node.hashCode.abs() % 1000}';
}

/// Subtitle shown under node labels: `kind · value · N sinks / M sources`.
String debugSubtitleOf(NodeMixin node) {
  final parts = <String>[debugKindOf(node)];
  final value = debugValueOf(node);
  if (value != null) parts.add(truncate(value, 40));
  parts.add('${node.sinks.length} sinks / ${node.sources.length} sources');
  return parts.join(' · ');
}
