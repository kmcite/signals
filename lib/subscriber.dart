import 'package:flutter/foundation.dart';
import 'package:signals/signals.dart';

/// ===============================================================
/// CORE GRAPH TRACKING & BATCHING ENGINE
/// ===============================================================

final List<Signal<dynamic>> trackedNotifiers = <Signal<dynamic>>[];
VoidCallback? globalObserver;
