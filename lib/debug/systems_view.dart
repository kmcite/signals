import 'package:flutter/material.dart';
import 'package:signals/bloc/bloc.dart';
import 'package:signals/injected/async_injected.dart';
import 'package:signals/injected/injected.dart';
import 'package:signals/redux/redux.dart';
import 'package:signals/riverpod/riverpod.dart';
import 'package:signals/router/router.dart';
import 'package:signals/signal_consumer/signal_consumer.dart';
import 'package:signals/tree_scoping/tree_scoping.dart';

import 'debug.dart';
import 'inspect.dart';
import 'shared.dart';
import 'theme.dart';

/// Tab 5 — one live section per non-graph subsystem: blocs, redux stores,
/// provider containers, routers, injected and tree scopes. Sections hide
/// themselves while empty; liveness comes from the panel refresh timer plus
/// [Watch]-tracked reads of the underlying signals.
class SystemsView extends StatelessWidget {
  const SystemsView({
    super.key,
    required this.palette,
    required this.controller,
    required this.narrow,
  });

  final OverlayPalette palette;
  final DebugPanelController controller;

  /// Below [kDebugNarrowBreakpoint]: sections stay single-column (they are
  /// full-width already) but tile subtitles truncate tighter.
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(OverlayPalette.pad),
      children: [
        if (debugBlocs.isNotEmpty) _BlocsSection(palette: palette),
        if (debugStores.isNotEmpty) _ReduxSection(palette: palette),
        if (debugProviderContainers.isNotEmpty)
          _ProvidersSection(palette: palette),
        if (debugRouters.isNotEmpty) _RoutersSection(palette: palette),
        if (debugInjected.isNotEmpty || debugInjectedAsync.isNotEmpty)
          _InjectedSection(palette: palette),
        if (debugScopeBindings.isNotEmpty) _ScopesSection(palette: palette),
        if (debugBlocs.isEmpty &&
            debugStores.isEmpty &&
            debugProviderContainers.isEmpty &&
            debugRouters.isEmpty &&
            debugInjected.isEmpty &&
            debugInjectedAsync.isEmpty &&
            debugScopeBindings.isEmpty)
          DebugEmptyState(
            palette: palette,
            icon: Icons.grid_view,
            message: 'No subsystems registered',
            hint: 'Create a Cubit, ReduxStore, ProviderScope, SignalRouter, '
                'Injected or TreeScope and it will show up here.',
          ),
      ],
    );
  }
}

class _BlocsSection extends StatelessWidget {
  const _BlocsSection({required this.palette});

  final OverlayPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DebugSectionHeader(
          palette: palette,
          title: 'Blocs',
          count: debugBlocs.length,
          accent: palette.sectionColor('Blocs'),
        ),
        for (final cubit in debugBlocs.toList())
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Watch((context) {
              final state = truncate('${cubit.state}', 80);
              return DebugTile(
                palette: palette,
                icon: cubit is Bloc ? Icons.smart_button : Icons.circle_outlined,
                title: '${cubit.runtimeType}',
                subtitle: state,
                accent: palette.sectionColor('Blocs'),
                trailing: cubit.isClosed
                    ? DebugBadge(
                        palette: palette,
                        label: 'closed',
                        color: palette.secondaryText,
                      )
                    : null,
              );
            }),
          ),
      ],
    );
  }
}

class _ReduxSection extends StatelessWidget {
  const _ReduxSection({required this.palette});

  final OverlayPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DebugSectionHeader(
          palette: palette,
          title: 'Redux stores',
          count: debugStores.length,
          accent: palette.sectionColor('Redux stores'),
        ),
        for (final store in debugStores.toList())
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Watch((context) => DebugTile(
              palette: palette,
              icon: Icons.storefront,
              title: store.name ?? 'ReduxStore',
              subtitle: truncate('${store.value}', 80),
              accent: palette.sectionColor('Redux stores'),
            )),
          ),
      ],
    );
  }
}

class _ProvidersSection extends StatelessWidget {
  const _ProvidersSection({required this.palette});

  final OverlayPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DebugSectionHeader(
          palette: palette,
          title: 'Providers',
          count: debugProviderContainers.length,
          accent: palette.sectionColor('Providers'),
        ),
        for (var i = 0; i < debugProviderContainers.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: palette.cardDecoration,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Container #${i + 1} — '
                    '${debugProviderContainers[i].container.length} resolved',
                    style: palette.textStyle(size: 12, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  for (final entry
                      in debugProviderContainers[i].container.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.water_drop_outlined,
                            size: 13,
                            color: palette.sectionColor('Providers'),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${entry.key.name}',
                              style: palette.textStyle(size: 12),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              entry.value == null
                                  ? 'unresolved'
                                  : truncate('${entry.value}', 50),
                              style: palette.textStyle(
                                size: 11,
                                weight: FontWeight.w400,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _RoutersSection extends StatelessWidget {
  const _RoutersSection({required this.palette});

  final OverlayPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DebugSectionHeader(
          palette: palette,
          title: 'Routers',
          count: debugRouters.length,
          accent: palette.sectionColor('Routers'),
        ),
        for (final router in debugRouters.toList())
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Watch((context) {
              final current = router.current;
              final depth = router.stack.length;
              return DebugTile(
                palette: palette,
                icon: Icons.route,
                title: router.name,
                subtitle: truncate(
                  '$current · depth $depth'
                  '${router.canPop ? ' · can pop' : ' · root'}',
                  80,
                ),
                accent: palette.sectionColor('Routers'),
                trailing: router.canPop
                    ? DebugBadge(
                        palette: palette,
                        label: '$depth',
                        color: palette.sectionColor('Routers'),
                      )
                    : null,
              );
            }),
          ),
      ],
    );
  }
}

class _InjectedSection extends StatelessWidget {
  const _InjectedSection({required this.palette});

  final OverlayPalette palette;

  String _asyncBadge(InjectedAsync<dynamic> async) {
    if (async.isInitial) return 'Initial';
    if (async.isLoading) return 'Loading';
    if (async.hasError) return 'Error';
    return 'Data';
  }

  @override
  Widget build(BuildContext context) {
    final accent = palette.sectionColor('Injected');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DebugSectionHeader(
          palette: palette,
          title: 'Injected',
          count: debugInjected.length + debugInjectedAsync.length,
          accent: accent,
        ),
        for (final injected in debugInjected.toList())
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Watch((context) => DebugTile(
              palette: palette,
              icon: Icons.input,
              title: injected.name ?? 'Injected',
              subtitle: truncate('${injected.value}', 80),
              accent: accent,
              trailing: injected.isOverridden
                  ? DebugBadge(
                      palette: palette,
                      label: 'overridden',
                      color: accent,
                    )
                  : null,
            )),
          ),
        for (final async in debugInjectedAsync.toList())
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Watch((context) {
              final badge = _asyncBadge(async);
              final error = async.hasError ? ' — ${async.error}' : '';
              final data = async.hasData ? '${async.data}' : '—';
              return DebugTile(
                palette: palette,
                icon: Icons.sync,
                title: async.name ?? 'InjectedAsync',
                subtitle: truncate('$badge · $data$error', 80),
                accent: accent,
                trailing: DebugBadge(
                  palette: palette,
                  label: badge,
                  color: async.hasError
                      ? OverlayPalette.widgetConsumer
                      : accent,
                ),
              );
            }),
          ),
      ],
    );
  }
}

class _ScopesSection extends StatelessWidget {
  const _ScopesSection({required this.palette});

  final OverlayPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DebugSectionHeader(
          palette: palette,
          title: 'Tree scopes',
          count: debugScopeBindings.length,
          accent: palette.sectionColor('Tree scopes'),
        ),
        for (final binding in debugScopeBindings)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Watch((context) => DebugTile(
              palette: palette,
              icon: Icons.account_tree_outlined,
              title: binding.token.name ?? 'TreeScope',
              subtitle: truncate('${binding.signal.value}', 80),
              accent: palette.sectionColor('Tree scopes'),
            )),
          ),
      ],
    );
  }
}
