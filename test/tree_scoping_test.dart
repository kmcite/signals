import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:signals/signals.dart';

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  group('TreeScope', () {
    testWidgets('of() returns the scoped signal and watch rebuilds on change', (
      tester,
    ) async {
      final token = treeScope<int>(name: 'counter');

      await tester.pumpWidget(
        _app(
          token.scope(
            stateOverride: () => 1,
            builder: (context) =>
                Watch((_) => Text('${token.of(context).value}')),
          ),
        ),
      );

      expect(find.text('1'), findsOneWidget);

      final element = tester.element(find.text('1'));
      token.set(element, 10);
      await tester.pump();
      expect(find.text('10'), findsOneWidget);
    });

    testWidgets('read()/peek() do not subscribe', (tester) async {
      final token = treeScope<int>();
      late BuildContext captured;

      await tester.pumpWidget(
        _app(
          token.scope(
            stateOverride: () => 5,
            builder: (context) {
              captured = context;
              return Text('${token.read(context)}');
            },
          ),
        ),
      );

      expect(find.text('5'), findsOneWidget);
      token.set(captured, 6);
      await tester.pump();
      // No rebuild scheduled from read(): text stays stale until next build.
      expect(token.peek(captured), 6);
    });

    testWidgets('update() transforms current value', (tester) async {
      final token = treeScope<int>();
      late BuildContext captured;

      await tester.pumpWidget(
        _app(
          token.scope(
            stateOverride: () => 2,
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      );

      token.update(captured, (v) => v * 3);
      expect(token.read(captured), 6);
    });

    testWidgets('maybeOf returns null outside any scope', (tester) async {
      final token = treeScope<int>();
      late BuildContext captured;

      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(token.maybeOf(captured), isNull);
      expect(() => token.of(captured), throwsStateError);
    });

    testWidgets('nested scopes: inner token shadows via nearest marker chain', (
      tester,
    ) async {
      final outer = treeScope<String>(name: 'outer');
      final inner = treeScope<String>(name: 'inner');

      await tester.pumpWidget(
        _app(
          outer.scope(
            stateOverride: () => 'outer-value',
            builder: (_) => inner.scope(
              stateOverride: () => 'inner-value',
              builder: (context) => Watch(
                (_) => Column(
                  children: [
                    Text(context.watch(outer)),
                    Text(context.watch(inner)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('outer-value'), findsOneWidget);
      expect(find.text('inner-value'), findsOneWidget);
    });

    testWidgets('scope re-syncs when stateOverride result changes', (
      tester,
    ) async {
      final token = treeScope<int>();
      var provided = 1;

      Widget build() => _app(
        token.scope(
          stateOverride: () => provided,
          builder: (context) =>
              Watch((_) => Text('${context.watch(token)}')),
        ),
      );

      await tester.pumpWidget(build());
      expect(find.text('1'), findsOneWidget);

      provided = 42;
      await tester.pumpWidget(build());
      expect(find.text('42'), findsOneWidget);
    });

    testWidgets('context.signal() exposes the raw Signal', (tester) async {
      final token = treeScope<int>();

      await tester.pumpWidget(
        _app(
          token.scope(
            stateOverride: () => 7,
            builder: (context) {
              final s = context.signal(token);
              expect(s, isA<Signal<int>>());
              expect(s.peek(), 7);
              return const SizedBox();
            },
          ),
        ),
      );
    });
  });
}
