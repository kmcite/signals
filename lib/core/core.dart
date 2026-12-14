// ═══════════════════════════════════════════════════════════════════
// CORE — the reactive-graph primitives shared by Signal / Computed /
// Effect and the widget-binding Element.
//
// Dependency-tracking model
// -------------------------
// Every reactive node mixes in [NodeMixin]. A node read while a
// consumer is tracking (see [NodeMixin.track]) becomes a *source* and
// the tracking node becomes its *sink*. Edges are stored both ways:
//
//   source.sinks   -> { sink }    (so a source knows who to notify)
//   sink.sources  -> { source }   (so a sink can drop stale edges before a
//                                  re-track)
//
// [NodeMixin.link] records an edge from the current source to the
// active consumer. [NodeMixin.track] re-runs a callback with `this` as
// the active consumer, clearing the previous dependency set first so reads
// that no longer happen drop their edges.
// ═══════════════════════════════════════════════════════════════════

/// Every [Node] ever created and not yet [NodeMixin.dispose]d.
/// Used by the debug overlay; pruned on dispose.
final globalSources = <NodeMixin>[];

/// Census of every [NodeMixin] that participates in the reactive graph and
/// has not been disposed — unlike [globalSources] this also includes plain
/// signals, collections, timer signals and widget elements, which register
/// lazily via [_debugRegister] (on naming, tracked reads and tracking).
/// The debug UI renders this set; pruned on dispose.
final globalNodes = <NodeMixin>{};

/// The stack of currently-tracking consumers (effects / computeds / widget
/// elements). The innermost is the [active] one.
final activeSinks = <NodeMixin>[];

/// True while a tracking consumer is on the stack — i.e. inside an
/// [NodeMixin.track] callback (an [Effect] body or a [SignalConsumer]
/// build). Reading a source while this is false does not subscribe.
bool get active => activeSinks.lastOrNull != null;

/// Alias for [active]: true while a tracked read is meaningful.
bool get isTracking => active;

int batchDepth = 0;
final Set<NodeMixin> pendingSinks = {};

/// Coalesce notifications: changes inside [fn] defer all sink notifications
/// until [fn] returns, then flush them once (each sink at most once).
T batch<T>(T Function() fn) {
  batchDepth++;
  try {
    return fn();
  } finally {
    batchDepth--;
    if (batchDepth == 0 && pendingSinks.isNotEmpty) {
      final dueSinks = pendingSinks.toList();
      pendingSinks.clear();
      for (final sink in dueSinks) {
        sink.notify();
      }
    }
  }
}

/// Base class for "named", debug-listed nodes ([Computed], [Effect]).
/// Registers itself in [globalSources] on construction; [NodeMixin.dispose]
/// removes it.
abstract class Node with NodeMixin {
  Node({String? name}) {
    this.name = name;
    globalSources.add(this);
  }
}

/// A node in the reactive graph: tracks its dependencies ([sources]) and
/// its dependents ([sinks]).
mixin NodeMixin {
  /// Nodes this one reads from (cleared and rebuilt on each [track]).
  final sources = <NodeMixin>{};

  /// Nodes that read from this one (notified by [notify]).
  final sinks = <NodeMixin>{};

  String? _name;

  bool _debugRegistered = false;
  bool _debugDisposed = false;

  /// Register this node in [globalNodes] at most once (and never after
  /// [dispose]). Called from the points where a node becomes observable:
  /// naming, tracked reads ([link]) and tracking ([track]).
  void _debugRegister() {
    if (_debugRegistered || _debugDisposed) return;
    _debugRegistered = true;
    globalNodes.add(this);
  }

  /// Debug label. Falls back to `Node#hashCode` when unset.
  String get name => _name ?? 'Node#$hashCode';
  set name(String? value) {
    _name = value;
    if (value != null) _debugRegister();
  }

  /// Read-side hook for sources: records `this` as a dependency of the
  /// current tracking consumer and returns [value] untouched. Call from a
  /// getter, e.g. `T get value => link(_value);`. A node never subscribes
  /// to itself, guarding against self-loops.
  T link<T>(T value) {
    _debugRegister();
    if (active) {
      final consumer = activeSinks.last;
      if (consumer != this) {
        if (sinks.add(consumer)) {
  
          consumer.sources.add(this);
          onSinkAdded(consumer);
        }

      }
    }
    return value;
  }

  void onSinkAdded(NodeMixin sink) {}
  void onSinkRemoved(NodeMixin sink) {}

  void removeSink(NodeMixin sink) {
    if (sinks.remove(sink)) {
      onSinkRemoved(sink);
    }
  }

  bool _notifying = false;

  /// Notify dependents. Inside a [batch], sinks are queued into
  /// [pendingSinks] and flushed when the outermost batch exits. Outside a
  /// batch, sinks are notified synchronously. Re-entrant calls into the
  /// same notifier while it is already propagating are dropped, to keep a
  /// cyclic graph from recursing without bound.
  void notify() {
    if (batchDepth > 0) {
      pendingSinks.addAll(sinks);
      return;
    }
    if (_notifying) return;
    _notifying = true;
    try {
      for (final sink in sinks.toList()) {
        sink.notify();
      }
    } finally {
      _notifying = false;
    }
  }

  /// Re-run [fn] with `this` as the active consumer, first dropping all
  /// previously-tracked dependency edges so reads that don't happen again
  /// stop being notified. A nested [track] (a dependency itself tracking
  /// during this run) is supported via the [activeSinks] stack.
  T track<T>(T Function() fn) {
    _debugRegister();
    for (final source in sources.toList()) {
      source.removeSink(this);
    }
    sources.clear();
    try {
      activeSinks.add(this);
      return fn();
    } finally {
      activeSinks.removeLast();
    }
  }

  /// Sever all dependency edges and unregister from [globalSources]. After
  /// this the node will neither receive nor emit notifications. Subclasses
  /// that keep a "disposed" flag should set it before calling this.
  void dispose() {
    for (final source in sources) {
      source.removeSink(this);
    }
    sources.clear();
    for (final sink in sinks) {
      sink.sources.remove(this);
    }
    sinks.clear();
    globalSources.remove(this);
    globalNodes.remove(this);
    _debugRegistered = false;
    _debugDisposed = true;
  }
}
