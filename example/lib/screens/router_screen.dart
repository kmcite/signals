import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

// ─── SignalRouter demo (pushed as AppRoute.routerDemo) ───────────────

class RouterDemoPage extends StatefulWidget {
  const RouterDemoPage({super.key});

  @override
  State<RouterDemoPage> createState() => _RouterDemoPageState();
}

class _RouterDemoPageState extends State<RouterDemoPage> {
  // A self-contained nested router, so guards can be demoed without
  // affecting the app's main navigation.
  late final SignalRouter<String> router = SignalRouter<String>(
    initialRoute: 'home',
    name: 'nested_router',
    guards: [
      // Returning null vetoes the transition.
      (current, proposed) => proposed == 'secret' ? null : proposed,
      // Returning a different route redirects.
      (current, proposed) => proposed == 'admin' ? 'denied' : proposed,
    ],
    builder: (route) => switch (route) {
      'home' => _homePage(),
      'secret' || 'denied' => Scaffold(
        appBar: AppBar(title: const Text('Access denied')),
        body: const Center(child: Text('The guard sent you here.')),
      ),
      _ => Scaffold(
        appBar: AppBar(title: Text('Details: $route')),
        body: Center(
          child: FilledButton(
            onPressed: () async {
              // pop can deliver a result back to the pusher.
              final result = await router.push<String>(
                'details/${DateTime.now().millisecond}',
              );
              debugPrint('popped with: $result');
            },
            child: const Text('push deeper'),
          ),
        ),
      ),
    },
  );

  Widget _homePage() {
    return Scaffold(
      appBar: AppBar(title: const Text('SignalRouter home')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'This page hosts a nested SignalRouter<String>. Guards run '
                  'before every transition: "secret" is vetoed (null), '
                  '"admin" is redirected to a denied page. The back button '
                  'above pops the ROOT router.',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Watch(
              (context) =>
                  Text('stack: ${router.stack}  (canPop: ${router.canPop})'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => router.push('details/42'),
              child: const Text('push details/42'),
            ),
            OutlinedButton(
              onPressed: () async {
                final vetoed = await router.push('secret');
                debugPrint('secret push result (vetoed): $vetoed');
              },
              child: const Text('push secret (guard vetoes)'),
            ),
            OutlinedButton(
              onPressed: () => router.push('admin'),
              child: const Text('push admin (guard redirects)'),
            ),
            OutlinedButton(
              onPressed: () => router.replaceAll('home'),
              child: const Text('replaceAll home'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SignalRouter'),
        // This context sits ABOVE the nested Router, so context.router
        // resolves to the root AppRoute router.
        leading: BackButton(onPressed: () => context.router.pop()),
      ),
      body: Router(
        routerDelegate: router.routerDelegate,
        backButtonDispatcher: router.backButtonDispatcher,
      ),
    );
  }
}

// ─── BranchedShell demo (pushed as AppRoute.branchedShell) ──────────

class BranchedShellDemoPage extends StatelessWidget {
  const BranchedShellDemoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BranchedShell(
      branches: [
        BranchSpec<String>(
          initialRoute: 'feed',
          debugLabel: 'feed_branch',
          builder: (route) => _branchPage('Feed', route, Colors.indigo),
        ),
        BranchSpec<String>(
          initialRoute: 'profile',
          debugLabel: 'profile_branch',
          builder: (route) => _branchPage('Profile', route, Colors.teal),
        ),
      ],
      builder: (context, activeBranch, branchContent, switchBranch) => Scaffold(
        appBar: AppBar(
          title: const Text('BranchedShell'),
          // The shell builder's context is below the root RouterScope but
          // above every branch router, so this pops the root router.
          leading: BackButton(onPressed: () => context.router.pop()),
        ),
        body: branchContent,
        bottomNavigationBar: NavigationBar(
          selectedIndex: activeBranch,
          onDestinationSelected: switchBranch,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.rss_feed), label: 'Feed'),
            NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
          ],
        ),
      ),
    );
  }

  static Widget _branchPage(String branch, String route, Color color) {
    return Builder(
      builder: (context) => Container(
        color: color.withValues(alpha: 0.08),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$branch branch — route: $route'),
              const SizedBox(height: 8),
              FilledButton(
                // Each branch has its own router, reachable via context.
                onPressed: () => context
                    .branchRouter(context.shell.index)
                    .push('details/${DateTime.now().millisecond}'),
                child: const Text('push inside this branch'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
