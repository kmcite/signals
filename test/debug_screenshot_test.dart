// Temporary harness: renders the debug panel at portrait size for review.
// Run: flutter test test/debug_screenshot_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:signals/bloc/bloc.dart';
import 'package:signals/collections/collections.dart';
import 'package:signals/core/signals.dart';
import 'package:signals/debug/debug.dart';
import 'package:signals/redux/redux.dart';
import 'package:signals/riverpod/riverpod.dart';
import 'package:signals/timers/timer_signals.dart';

import 'package:signals/main.dart';

class _CounterCubit extends Cubit<int> {
  _CounterCubit() : super(41, name: 'counter_cubit');
  void bump() => emit(state + 1);
}

Future<void> _shoot(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 700));
  await expectLater(
    find.byType(MaterialApp).first,
    matchesGoldenFile(File('screenshots/portrait_$name.png').path),
  );
}

void main() {
  testWidgets('portrait screenshots', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));

    final counter = signal(42, name: 'counter');
    final doubled = computed(() => counter.value * 2, name: 'doubled');
    final items = ListSignal<int>([1, 2, 3, 4, 5], name: 'items');
    final timer = PeriodicSignal<int>(
      builder: (tick) => tick,
      period: const Duration(seconds: 1),
      name: 'ticker',
    );
    final cubit = _CounterCubit();
    final store = ReduxStore<int, String>(
      7,
      (state, action) => action.length,
      name: 'prefs_store',
      middleware: [debugMiddleware()],
    );
    final loggerEffect = Effect(() {
      counter.value;
      doubled.value;
      items.value;
    });
    final sub = counter.subscribe((_) {});

    await tester.pumpWidget(
      ProviderScope(child: DebugOverlay(child: const Application())),
    );
    await tester.pump();

    await tester.tap(find.byType(FloatingActionButton).first);
    cubit.bump();
    store.dispatch('hello');
    counter.value = 43;
    await tester.pump();

    await tester.tap(find.byType(FloatingActionButton).last);
    await _shoot(tester, '1_overview');

    for (final (label, name) in [
      ('Graph', '2_graph'),
      ('Nodes', '3_nodes'),
      ('Events', '4_events'),
      ('Systems', '5_systems'),
    ]) {
      await tester.tap(find.byTooltip(label));
      await _shoot(tester, name);
    }

    sub();
    loggerEffect.dispose();
    timer.dispose();
    cubit.close();
    store.dispose();
  });
}
