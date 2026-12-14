import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:signals/signals.dart';

final _instanceIdProvider = provider<int>((_) => DateTime.now().microsecondsSinceEpoch);

final _counterProvider = provider<Signal<int>>(
  (_) => signal(0, name: 'diCounter'),
  name: 'counter',
);

void main() {
  group('ProviderScope', () {
    testWidgets('caches one instance per provider key', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: Builder(
            builder: (context) {
              final a = _instanceIdProvider(context);
              final b = context(_instanceIdProvider);
              return Text('$a-$b', textDirection: TextDirection.ltr);
            },
          ),
        ),
      );

      final text = tester.widget<Text>(find.byType(Text)).data!;
      final parts = text.split('-');
      expect(parts.length, 2);
      expect(parts[0], parts[1]);
    });

    testWidgets('Watch rebuilds when a provider-held signal changes',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: Watch(
            (context) => Text(
              '${_counterProvider(context).value}',
              textDirection: TextDirection.ltr,
            ),
          ),
        ),
      );

      expect(find.text('0'), findsOneWidget);

      final element = tester.element(find.text('0'));
      _counterProvider(element).value = 3;
      await tester.pump();

      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('nested override shadows parent, parent cache still shared',
        (tester) async {
      final custom = lazyProvider<String>(name: 'cfg');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [custom.override('root')],
          child: Builder(
            builder: (root) => ProviderScope(
              overrides: [custom.override('nested')],
              child: Builder(
                builder: (nested) {
                  return Text(
                    '${custom(root)}|${custom(nested)}',
                    textDirection: TextDirection.ltr,
                  );
                },
              ),
            ),
          ),
        ),
      );

      expect(find.text('root|nested'), findsOneWidget);
    });
  });
}