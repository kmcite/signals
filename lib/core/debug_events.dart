// ═══════════════════════════════════════════════════════════════════
// DEBUG EVENTS — a bounded, chronological log of notable things that
// happen in the reactive system: bloc events/transitions, redux
// dispatches, router navigation, effect runs, timer start/stop,
// injected writes, scope updates. Subsystems emit via [emitDebugEvent];
// the debug UI renders the log and listens for changes through
// [debugEventVersion].
// ═══════════════════════════════════════════════════════════════════

import 'dart:collection';

import 'package:flutter/foundation.dart';

/// One entry in the [debugEvents] log.
class DebugEvent {
  const DebugEvent({
    required this.time,
    required this.category,
    required this.title,
    this.detail,
  });

  final DateTime time;
  final String category;
  final String title;
  final String? detail;

  @override
  String toString() => '[$category] $title';
}

/// Maximum number of events kept; older events are dropped.
const kDebugEventsCapacity = 500;

/// Ring buffer of recent debug events, oldest first.
final debugEvents = ListQueue<DebugEvent>();

/// Bumped on every [emitDebugEvent] / [clearDebugEvents]; the debug UI
/// listens to it to stay live.
final debugEventVersion = ValueNotifier<int>(0);

/// Record an event. [category] groups events by subsystem (see the
/// `kDebugCategory*` constants below); [title] is a one-line summary and
/// [detail] an optional longer payload (stack traces, state dumps...).
void emitDebugEvent(String category, String title, [String? detail]) {
  debugEvents.addLast(
    DebugEvent(
      time: DateTime.now(),
      category: category,
      title: title,
      detail: detail,
    ),
  );
  while (debugEvents.length > kDebugEventsCapacity) {
    debugEvents.removeFirst();
  }
  debugEventVersion.value++;
}

/// Drop all recorded events.
void clearDebugEvents() {
  debugEvents.clear();
  debugEventVersion.value++;
}

// Event categories, one per subsystem.
const kDebugCategoryCore = 'core';
const kDebugCategoryBloc = 'bloc';
const kDebugCategoryRedux = 'redux';
const kDebugCategoryRiverpod = 'riverpod';
const kDebugCategoryRouter = 'router';
const kDebugCategoryTimer = 'timer';
const kDebugCategoryInjected = 'injected';
const kDebugCategoryScope = 'scope';
