import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

import 'screens/bloc_screen.dart';
import 'screens/collections_screen.dart';
import 'screens/core_screen.dart';
import 'screens/injected_screen.dart';
import 'screens/providers_screen.dart';
import 'screens/redux_screen.dart';
import 'screens/router_screen.dart';
import 'screens/timers_screen.dart';
import 'screens/tree_scoping_screen.dart';

/// Every destination of the app, handled by a single root [SignalRouter].
enum AppRoute {
  dashboard,
  core,
  collections,
  injected,
  bloc,
  redux,
  providers,
  timers,
  treeScoping,
  routerDemo,
  branchedShell,
}

void main() => runApp(
  // ProviderScope enables the riverpod-style DI module; DebugOverlay adds a
  // floating button that opens a live inspector of every reactive node.
  ProviderScope(child: DebugOverlay(child: SignalsDemoApp())),
);

class SignalsDemoApp extends StatefulWidget {
  const SignalsDemoApp({super.key});

  @override
  State<SignalsDemoApp> createState() => _SignalsDemoAppState();
}

class _SignalsDemoAppState extends State<SignalsDemoApp> {
  // The root router IS the app's navigation: dashboard at the bottom of the
  // stack, feature screens pushed on top. No guards here — guard behaviour
  // is demoed inside the SignalRouter feature screen itself.
  late final SignalRouter<AppRoute> router = SignalRouter<AppRoute>(
    initialRoute: AppRoute.dashboard,
    name: 'root_router',
    builder: _buildRoute,
  );

  Widget _buildRoute(AppRoute route) => switch (route) {
    AppRoute.dashboard => const DashboardScreen(),
    AppRoute.core => const CoreScreen(),
    AppRoute.collections => const CollectionsScreen(),
    AppRoute.injected => const InjectedScreen(),
    AppRoute.bloc => const BlocScreen(),
    AppRoute.redux => const ReduxScreen(),
    AppRoute.providers => const ProvidersScreen(),
    AppRoute.timers => const TimersScreen(),
    AppRoute.treeScoping => const TreeScopingScreen(),
    AppRoute.routerDemo => const RouterDemoPage(),
    AppRoute.branchedShell => const BranchedShellDemoPage(),
  };

  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'signals demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      routerConfig: router,
    );
  }
}

/// Home: a grid of cards, one per feature module.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  static const _cards = [
    (Icons.flash_on, 'Core signals', 'signal, computed, effect, batch, Node', AppRoute.core),
    (Icons.list, 'Collections', 'listSignal, setSignal, mapSignal', AppRoute.collections),
    (Icons.autorenew, 'Injected', 'derived state & injectedFuture', AppRoute.injected),
    (Icons.layers, 'Cubit / Bloc', 'emit, events, undo/redo', AppRoute.bloc),
    (Icons.account_tree, 'Redux', 'store, reducer, middleware', AppRoute.redux),
    (Icons.inventory_2, 'DI', 'provider, lazyProvider, overrides', AppRoute.providers),
    (Icons.timer, 'Timers', 'clock, countdown, stopwatch…', AppRoute.timers),
    (Icons.park, 'Tree scoping', 'scoped state, shop demo', AppRoute.treeScoping),
    (Icons.route, 'SignalRouter', 'push/pop, guards, redirects', AppRoute.routerDemo),
    (Icons.tab, 'BranchedShell', 'per-tab nested routers', AppRoute.branchedShell),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('signals demo')),
      body: GridView.count(
        crossAxisCount: 2,
        padding: const EdgeInsets.all(12),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.25,
        children: [
          for (final (icon, title, subtitle, route) in _cards)
            _DashboardCard(
              icon: icon,
              title: title,
              subtitle: subtitle,
              onTap: () => context.routerOf<AppRoute>().push(route),
            ),
          // replaceAll demo: jumps straight to Timers and RESETS the stack,
          // so back from there exits instead of returning to the dashboard.
          _DashboardCard(
            icon: Icons.link,
            title: 'Deep link',
            subtitle: 'replaceAll(Timers) — resets the stack',
            onTap: () =>
                context.routerOf<AppRoute>().replaceAll(AppRoute.timers),
          ),
        ],
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const Spacer(),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
