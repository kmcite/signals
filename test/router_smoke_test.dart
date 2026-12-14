import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:signals/router/router.dart';

void main() {
  testWidgets('SignalRouter push/pop/replace drives Navigator', (tester) async {
    final router = SignalRouter<String>(
      initialRoute: 'home',
      builder: (route) => Text('page:$route', textDirection: TextDirection.ltr),
    );

    await tester.pumpWidget(
      WidgetsApp.router(
        routerConfig: router,
        color: const Color(0xFFFFFFFF),
      ),
    );
    expect(find.text('page:home'), findsOneWidget);
    expect(router.current, 'home');
    expect(router.canPop, isFalse);

    final resultFuture = router.push<String>('detail');
    await tester.pumpAndSettle();
    expect(find.text('page:detail'), findsOneWidget);
    expect(router.stack, ['home', 'detail']);

    await router.pop('done');
    await tester.pumpAndSettle();
    expect(await resultFuture, 'done');
    expect(router.current, 'home');

    router.push('a');
    router.push('b');
    await tester.pumpAndSettle();
    await router.replaceAll('root');
    await tester.pumpAndSettle();
    expect(router.stack, ['root']);
    expect(find.text('page:root'), findsOneWidget);

    router.dispose();
    expect(router.isDisposed, isTrue);
  });

  testWidgets('guards can veto a push', (tester) async {
    final router = SignalRouter<String>(
      initialRoute: 'home',
      guards: [(current, proposed) => proposed == 'blocked' ? null : proposed],
      builder: (route) => Text('page:$route', textDirection: TextDirection.ltr),
    );
    await tester.pumpWidget(
      WidgetsApp.router(routerConfig: router, color: const Color(0xFFFFFFFF)),
    );
    final result = await router.push('blocked');
    expect(result, isNull);
    expect(router.stack, ['home']);
    router.dispose();
  });
}
