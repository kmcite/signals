/// Rebuild-on-signal-read for stateless-shaped widgets, built on a custom
/// [Element] — a direct `markNeedsBuild()` on dependency change, no
/// `StatefulWidget`/`State`/`setState()` layer in between. [Watch] is the
/// ad-hoc form (`Watch((context) => Text('${count()}'))`); [SignalConsumer]
/// is the subclass form, for when a widget also needs guaranteed one-time
/// [SignalConsumer.init]/[SignalConsumer.dispose] hooks tied to its actual
/// mount/unmount, or [SignalConsumer.local] mutable state that survives the
/// widget object itself being replaced by a parent rebuild (the [State]-field
/// equivalent for a stateless-shaped widget). [WatchExtension]
/// (`signal.watch(context)`) is the tracked read used inside either one's
/// build.
library;

import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../injected/reactive_core.dart';
import '../observer/system_observer.dart';

/// Auto-tracking widget backed by a custom Element.
///
/// Signals read in [build] are tracked implicitly; changes rebuild only
/// this element. [init] runs once per element with a live context;
/// [dispose] runs once at unmount.
abstract class SignalConsumer extends StatelessWidget {
  const SignalConsumer({super.key});

  String get debugName => runtimeType.toString();

  /// Once per element, immediately before the first build. The context
  /// is mounted and active: inherited lookups — including
  /// `context(providerFn)` — are legal here and register as permanent
  /// dependencies (their change rebuilds, but does not re-init).
  void init(BuildContext context) {}

  /// Once per element, at permanent removal from the tree.
  void dispose(BuildContext context) {}

  @override
  Widget build(BuildContext context);

  /// Per-element storage that survives this widget being rebuilt as a new
  /// instance — unlike a plain instance field, which resets to whatever the
  /// constructor set every time a parent rebuild constructs a fresh
  /// [SignalConsumer]. [create] runs once, the first time [key] is read on
  /// this element; later reads (including from a later, distinct widget
  /// instance at the same element) return the same value. [key]
  /// disambiguates multiple slots on one element — a `#symbol` or any other
  /// value stable across rebuilds works.
  T local<T>(BuildContext context, Object key, T Function() create) =>
      (context as _SignalConsumerElement)._local<T>(key, create);

  @override
  StatelessElement createElement() => _SignalConsumerElement(this);
}

/// Ad-hoc [SignalConsumer]: `Watch((context) => Text('${count()}'))`.
class Watch extends SignalConsumer {
  const Watch(this.builder, {super.key});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => builder(context);
}

/// Tracked read for widget code: `signal.watch(context)`.
///
/// Only widgets built inside a [SignalConsumer] (or [Watch]) are tracked —
/// this package does not globally patch every [Element]. Reading
/// `.watch(context)` anywhere else silently returns the current value
/// without subscribing, which usually manifests as "the UI doesn't
/// update" — so this asserts loudly in debug mode instead.
extension WatchExtension<T> on ReadonlySignal<T> {
  T watch(BuildContext context) {
    assert(
      isTracking,
      'watch() called outside a tracked build. Wrap the widget in Watch(...) '
      'or extend SignalConsumer.',
    );
    return value;
  }
}

class _SignalConsumerElement extends StatelessElement {
  _SignalConsumerElement(SignalConsumer super.widget);

  SignalConsumer get _w => super.widget as SignalConsumer;

  bool _initialized = false;
  Dispose? _stop;
  Map<Object, Object?>? _locals;

  T _local<T>(Object key, T Function() create) =>
      (_locals ??= {}).putIfAbsent(key, create) as T;

  @override
  void performRebuild() {
    if (!_initialized) {
      _initialized = true;
      _w.init(this); // the element IS the context
      SystemObserver.instance?.onWidgetInit(_w, this);
    }
    super.performRebuild();
  }

  @override
  Widget build() {
    _stop?.call(); // drop the previous build's subscriptions
    Widget? child;
    var tracking = true;
    _stop = effect(() {
      if (tracking) {
        child = super.build(); // widget.build(this), reads tracked
      } else {
        _invalidate(); // a dependency changed
      }
    });
    tracking = false;
    return child!;
  }

  void _invalidate() {
    if (!mounted || dirty) return;
    SystemObserver.instance?.onWidgetRebuild(_w, this);
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      // Signal written mid-frame (build/layout/paint): direct
      // markNeedsBuild would assert. Defer.
      scheduleMicrotask(() {
        if (mounted && !dirty) markNeedsBuild();
      });
    } else {
      markNeedsBuild();
    }
  }

  @override
  void unmount() {
    _stop?.call();
    _stop = null;
    _w.dispose(this);
    SystemObserver.instance?.onWidgetDispose(_w, this);
    _locals = null;
    super.unmount();
  }
}
