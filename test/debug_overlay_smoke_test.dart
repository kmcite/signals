import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:signals/core/signals.dart';
import 'package:signals/debug/debug.dart';

void main() {
  testWidgets('DebugOverlay opens, switches tabs, closes', (tester) async {
    final counter = signal(0, name: 'counter');
    addTearDown(counter.dispose);

    await tester.pumpWidget(
      DebugOverlay(child: const Scaffold(body: Text('app-body'))),
    );
    expect(find.text('app-body'), findsOneWidget);

    // Open the panel via the hub button.
    await tester.tap(find.byIcon(Icons.hub));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('SIGNALS DEVTOOLS'), findsOneWidget);

    // Overview shows the census of the live node.
    expect(find.text('Nodes'), findsWidgets);

    // Walk every tab.
    for (final icon in [
      Icons.account_tree_outlined,
      Icons.list_alt,
      Icons.bolt,
      Icons.grid_view,
    ]) {
      await tester.tap(find.byIcon(icon));
      await tester.pump(const Duration(milliseconds: 300));
    }

    // Close again.
    await tester.tap(find.byTooltip('Close'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('SIGNALS DEVTOOLS'), findsNothing);
  });
}
