import 'package:flutter/material.dart';
import 'package:signals/core/core.dart';
import 'package:signals/core/debug_events.dart';
import 'package:signals/signal_consumer/signal_consumer.dart';

import 'debug.dart';
import 'inspect.dart';
import 'shared.dart';
import 'theme.dart';

/// Tab 1 — census of the reactive graph: stat cards, a per-subsystem
/// breakdown, and the most-connected "hot" nodes. Live via the panel's
/// refresh timer.
class OverviewView extends StatelessWidget {
  const OverviewView({
    super.key,
    required this.palette,
    required this.controller,
    required this.narrow,
  });

  final OverlayPalette palette;
  final DebugPanelController controller;

  /// Below [kDebugNarrowBreakpoint]: stat cards lay out 2 per row.
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    // Watch + tracked reads keep value-bearing nodes live between ticks.
    return Watch((context) {
      final nodes = globalNodes.toList();
      final consumers = nodes.where((n) => n.sources.isNotEmpty).length;
      final edges = nodes.fold<int>(0, (sum, n) => sum + n.sinks.length);
      final sections = <String, List<NodeMixin>>{};
      for (final node in nodes) {
        sections.putIfAbsent(debugSectionOf(node), () => []).add(node);
      }
      final sortedSections = sections.entries.toList()
        ..sort((a, b) => b.value.length.compareTo(a.value.length));

      final hot = nodes.toList()
        ..sort((a, b) => b.sinks.length.compareTo(a.sinks.length));
      final hotNodes = hot.take(5).where((n) => n.sinks.isNotEmpty).toList();

      return LayoutBuilder(
        builder: (context, constraints) {
          final cardWidth = narrow
              ? (constraints.maxWidth - OverlayPalette.gap) / 2
              : 150.0;
          return ListView(
        padding: const EdgeInsets.all(OverlayPalette.pad),
        children: [
          Wrap(
            spacing: OverlayPalette.gap,
            runSpacing: OverlayPalette.gap,
            children: [
              _StatCard(
                palette: palette,
                width: cardWidth,
                icon: Icons.device_hub,
                label: 'Nodes',
                value: '${nodes.length}',
                color: palette.accent,
              ),
              _StatCard(
                palette: palette,
                width: cardWidth,
                icon: Icons.arrow_circle_down,
                label: 'Consumers',
                value: '$consumers',
                color: palette.sectionColor('Widget consumers'),
              ),
              _StatCard(
                palette: palette,
                width: cardWidth,
                icon: Icons.alt_route,
                label: 'Edges',
                value: '$edges',
                color: palette.sectionColor('Collections'),
              ),
              _StatCard(
                palette: palette,
                width: cardWidth,
                icon: Icons.bolt,
                label: 'Events',
                value: '${debugEvents.length}',
                color: palette.sectionColor('Timers'),
              ),
            ],
          ),
          DebugSectionHeader(
            palette: palette,
            title: 'Subsystems',
            count: sections.length,
          ),
          for (final entry in sortedSections)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: DebugTile(
                palette: palette,
                icon: _sectionIcon(entry.key),
                title: entry.key,
                accent: palette.sectionColor(entry.key),
                subtitle: _sectionSummary(entry.key, entry.value),
                trailing: Text(
                  '${entry.value.length}',
                  style: palette.textStyle(size: 13, weight: FontWeight.w700),
                ),
                dense: true,
              ),
            ),
          DebugSectionHeader(
            palette: palette,
            title: 'Hot nodes',
            count: hotNodes.length,
            accent: palette.sectionColor('Widget consumers'),
          ),
          if (hotNodes.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'No edges yet — nodes appear here once something reads them.',
                style: palette.textStyle(size: 12, weight: FontWeight.w400),
              ),
            )
          else
            for (final node in hotNodes)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: DebugTile(
                  palette: palette,
                  icon: _kindIcon(debugKindOf(node)),
                  title: debugLabelOf(node),
                  subtitle: truncate(debugSubtitleOf(node)),
                  accent: palette.kindColor(debugKindOf(node)),
                  dense: true,
                ),
              ),
        ],
          );
        },
      );
    });
  }

  String _sectionSummary(String key, List<NodeMixin> nodes) {
    final values = nodes
        .map(debugValueOf)
        .whereType<String>()
        .take(1)
        .map((v) => truncate(v, 40));
    final sinks = nodes.fold<int>(0, (sum, n) => sum + n.sinks.length);
    final base = '${nodes.length} node${nodes.length == 1 ? '' : 's'}'
        ' · $sinks edges';
    if (values.isEmpty) return base;
    return '$base · e.g. ${values.first}';
  }

  IconData _sectionIcon(String section) => switch (section) {
    'Signals' => Icons.waves,
    'Collections' => Icons.data_array,
    'Timers' => Icons.timer_outlined,
    'Effects' => Icons.bolt,
    'Nodes' => Icons.settings_input_component,
    'Widget consumers' => Icons.widgets_outlined,
    _ => Icons.circle_outlined,
  };

  IconData _kindIcon(String kind) => switch (kind) {
    'Clock' || 'Countdown' || 'Stopwatch' || 'Heartbeat' || 'Periodic timer' =>
      Icons.timer_outlined,
    'ListSignal' || 'SetSignal' || 'MapSignal' => Icons.data_array,
    'Effect' => Icons.bolt,
    'Widget consumer' => Icons.widgets_outlined,
    _ => Icons.waves,
  };
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.palette,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.width = 150,
  });

  final OverlayPalette palette;
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: palette.cardDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 10),
            Text(
              value,
              style: TextStyle(
                color: palette.titleText,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: palette.textStyle(size: 12, weight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}
