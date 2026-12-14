import 'package:flutter/material.dart';
import 'package:signals/core/core.dart';
import 'package:signals/signal_consumer/signal_consumer.dart';
import 'package:signals/timers/timer_signals.dart';

import 'debug.dart';
import 'inspect.dart';
import 'shared.dart';
import 'theme.dart';

/// Tab 3 — searchable, filterable census of every live node. Each node is an
/// expansion card with a live subtitle (via [Watch]); timer nodes get working
/// Start/Stop/Reset controls.
class NodesView extends StatefulWidget {
  const NodesView({
    super.key,
    required this.palette,
    required this.controller,
    required this.narrow,
  });

  final OverlayPalette palette;
  final DebugPanelController controller;

  /// Below [kDebugNarrowBreakpoint]: filter chips wrap instead of scrolling.
  final bool narrow;

  @override
  State<NodesView> createState() => _NodesViewState();
}

class _NodesViewState extends State<NodesView> {
  String _query = '';
  final _queryController = TextEditingController();
  final _activeSections = <String>{};

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  bool _matches(NodeMixin node) {
    if (_query.isNotEmpty &&
        !debugLabelOf(node).toLowerCase().contains(_query)) {
      return false;
    }
    return _activeSections.isEmpty ||
        _activeSections.contains(debugSectionOf(node));
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    return Watch((context) {
      final nodes = globalNodes.where(_matches).toList()
        ..sort((a, b) => debugSectionOf(a).compareTo(debugSectionOf(b)) != 0
            ? debugSectionOf(a).compareTo(debugSectionOf(b))
            : debugLabelOf(a).compareTo(debugLabelOf(b)));
      final sections = <String, List<NodeMixin>>{};
      for (final node in nodes) {
        sections.putIfAbsent(debugSectionOf(node), () => []).add(node);
      }
      final allSections = globalNodes.map(debugSectionOf).toSet();

      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _queryController,
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              style: palette.textStyle(size: 13),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search nodes…',
                hintStyle: palette.textStyle(
                  size: 13,
                  weight: FontWeight.w400,
                ),
                prefixIcon: Icon(
                  Icons.search,
                  size: 18,
                  color: palette.secondaryText,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: Icon(
                          Icons.close,
                          size: 16,
                          color: palette.secondaryText,
                        ),
                        onPressed: () {
                          _queryController.clear();
                          setState(() => _query = '');
                        },
                      ),
                filled: true,
                fillColor: palette.chipBackground,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
            ),
          ),
          if (allSections.length > 1)
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final section in allSections)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        visualDensity: VisualDensity.compact,
                        showCheckmark: false,
                        selected: _activeSections.contains(section),
                        onSelected: (selected) => setState(() {
                          selected
                              ? _activeSections.add(section)
                              : _activeSections.remove(section);
                        }),
                        avatar: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: palette.sectionColor(section),
                            shape: BoxShape.circle,
                          ),
                        ),
                        label: Text(section),
                        labelStyle: palette.textStyle(size: 12),
                        selectedColor: palette.sectionColor(section)
                            .withValues(alpha: palette.dark ? 0.25 : 0.16),
                        backgroundColor: palette.chipBackground,
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: nodes.isEmpty
                ? DebugEmptyState(
                    palette: palette,
                    icon: Icons.search_off,
                    message: 'No nodes match',
                    hint: _query.isNotEmpty
                        ? 'Nothing labeled like "$_query".'
                        : 'Adjust the filters above.',
                  )
                : ListView(
                    padding: const EdgeInsets.all(OverlayPalette.pad),
                    children: [
                      for (final entry in sections.entries) ...[
                        DebugSectionHeader(
                          palette: palette,
                          title: entry.key,
                          count: entry.value.length,
                          accent: palette.sectionColor(entry.key),
                        ),
                        for (final node in entry.value)
                          _NodeCard(palette: palette, node: node),
                      ],
                    ],
                  ),
          ),
        ],
      );
    });
  }
}

class _NodeCard extends StatelessWidget {
  const _NodeCard({required this.palette, required this.node});

  final OverlayPalette palette;
  final NodeMixin node;

  @override
  Widget build(BuildContext context) {
    final kind = debugKindOf(node);
    final accent = palette.kindColor(kind);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        decoration: palette.cardDecoration,
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          collapsedShape: RoundedRectangleBorder(
            borderRadius: palette.cardBorderRadius,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: palette.cardBorderRadius,
          ),
          iconColor: palette.secondaryText,
          collapsedIconColor: palette.secondaryText,
          leading: Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          title: Text(
            debugLabelOf(node),
            style: palette.textStyle(weight: FontWeight.w600),
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Watch((context) => Text(
                truncate(debugSubtitleOf(node)),
                style: palette.textStyle(size: 11, weight: FontWeight.w400),
                overflow: TextOverflow.ellipsis,
              )),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Watch((context) {
                final value = debugValueOf(node);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kind: $kind',
                      style: palette.textStyle(size: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Edges: ${node.sinks.length} sinks → / '
                      '${node.sources.length} sources ←',
                      style: palette.textStyle(size: 12),
                    ),
                    if (value != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Value: $value',
                        style: palette.textStyle(
                          size: 12,
                          weight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ],
                );
              }),
            ),
            if (node is PeriodicTimerSignal) _TimerControls(
              palette: palette,
              timer: node as PeriodicTimerSignal,
            ),
          ],
        ),
      ),
    );
  }
}

class _TimerControls extends StatelessWidget {
  const _TimerControls({required this.palette, required this.timer});

  final OverlayPalette palette;
  final PeriodicTimerSignal timer;

  @override
  Widget build(BuildContext context) {
    return Watch((context) {
      final running = timer.isRunning;
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            _TimerButton(
              palette: palette,
              icon: running ? Icons.pause : Icons.play_arrow,
              label: running ? 'Stop' : 'Start',
              color: OverlayPalette.timer,
              onPressed: running ? timer.stop : timer.start,
            ),
            const SizedBox(width: 8),
            _TimerButton(
              palette: palette,
              icon: Icons.restart_alt,
              label: 'Reset',
              color: palette.secondaryText,
              onPressed: timer.reset,
            ),
            const Spacer(),
            Text(
              'period ${timer.period.inMilliseconds}ms',
              style: palette.textStyle(size: 11, weight: FontWeight.w400),
            ),
          ],
        ),
      );
    });
  }
}

class _TimerButton extends StatelessWidget {
  const _TimerButton({
    required this.palette,
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final OverlayPalette palette;
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: palette.dark ? 0.18 : 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
