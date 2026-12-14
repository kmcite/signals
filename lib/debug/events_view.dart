import 'package:flutter/material.dart';
import 'package:signals/core/debug_events.dart';

import 'debug.dart';
import 'shared.dart';
import 'theme.dart';

/// Tab 4 — reverse-chronological event log fed by [debugEvents] /
/// [debugEventVersion], with pause, clear and category filtering.
class EventsView extends StatefulWidget {
  const EventsView({
    super.key,
    required this.palette,
    required this.controller,
    required this.narrow,
  });

  final OverlayPalette palette;
  final DebugPanelController controller;

  /// Below [kDebugNarrowBreakpoint]: the toolbar wraps instead of using a
  /// spacer-driven single row.
  final bool narrow;

  @override
  State<EventsView> createState() => _EventsViewState();
}

class _EventsViewState extends State<EventsView> {
  bool _paused = false;
  String? _categoryFilter;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Color _categoryColor(String category) => switch (category) {
    kDebugCategoryCore => OverlayPalette.signal,
    kDebugCategoryBloc => OverlayPalette.bloc,
    kDebugCategoryRedux => OverlayPalette.redux,
    kDebugCategoryRiverpod => OverlayPalette.riverpod,
    kDebugCategoryRouter => OverlayPalette.router,
    kDebugCategoryTimer => OverlayPalette.timer,
    kDebugCategoryInjected => OverlayPalette.injected,
    kDebugCategoryScope => OverlayPalette.scope,
    _ => OverlayPalette.other,
  };

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: widget.narrow
              ? Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    _ToolbarButton(
                      palette: palette,
                      icon: _paused ? Icons.play_arrow : Icons.pause,
                      label: _paused ? 'Resume' : 'Pause',
                      onPressed: () =>
                          setState(() => _paused = !_paused),
                    ),
                    _ToolbarButton(
                      palette: palette,
                      icon: Icons.delete_outline,
                      label: 'Clear',
                      onPressed: clearDebugEvents,
                    ),
                    _CategoryDropdown(
                      palette: palette,
                      value: _categoryFilter,
                      onChanged: (value) =>
                          setState(() => _categoryFilter = value),
                    ),
                  ],
                )
              : Row(
            children: [
              _ToolbarButton(
                palette: palette,
                icon: _paused ? Icons.play_arrow : Icons.pause,
                label: _paused ? 'Resume' : 'Pause',
                onPressed: () => setState(() => _paused = !_paused),
              ),
              const SizedBox(width: 8),
              _ToolbarButton(
                palette: palette,
                icon: Icons.delete_outline,
                label: 'Clear',
                onPressed: clearDebugEvents,
              ),
              const Spacer(),
              _CategoryDropdown(
                palette: palette,
                value: _categoryFilter,
                onChanged: (value) =>
                    setState(() => _categoryFilter = value),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: palette.divider),
        Expanded(
          child: ValueListenableBuilder<int>(
            valueListenable: debugEventVersion,
            builder: (context, _, __) {
              final events = debugEvents.toList().reversed.where(
                    (e) => _categoryFilter == null || e.category == _categoryFilter,
                  );
              if (debugEvents.isNotEmpty && !_paused) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scroll.hasClients) _scroll.jumpTo(0);
                });
              }
              if (events.isEmpty) {
                return DebugEmptyState(
                  palette: palette,
                  icon: Icons.bolt,
                  message: _categoryFilter == null
                      ? 'No events yet'
                      : 'No "$_categoryFilter" events',
                  hint: 'Events are emitted by effects, blocs, stores, '
                      'routers, timers, injected and scopes.',
                );
              }
              return ListView(
                controller: _scroll,
                reverse: false,
                padding: const EdgeInsets.all(OverlayPalette.pad),
                children: [
                  for (final event in events)
                    _EventRow(
                      palette: palette,
                      event: event,
                      color: _categoryColor(event.category),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Category filter dropdown shared by the events toolbar layouts.
class _CategoryDropdown extends StatelessWidget {
  const _CategoryDropdown({
    required this.palette,
    required this.value,
    required this.onChanged,
  });

  final OverlayPalette palette;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: palette.chipBackground,
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          hint: Text(
            'All categories',
            style: palette.textStyle(size: 12),
          ),
          icon: Icon(
            Icons.arrow_drop_down,
            size: 18,
            color: palette.secondaryText,
          ),
          dropdownColor: palette.dark
              ? const Color(0xFF1D2026)
              : Colors.white,
          style: palette.textStyle(size: 12),
          items: const [
            kDebugCategoryCore,
            kDebugCategoryBloc,
            kDebugCategoryRedux,
            kDebugCategoryRiverpod,
            kDebugCategoryRouter,
            kDebugCategoryTimer,
            kDebugCategoryInjected,
            kDebugCategoryScope,
          ].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.palette,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final OverlayPalette palette;
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: palette.chipBackground,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: palette.primaryText),
            const SizedBox(width: 4),
            Text(
              label,
              style: palette.textStyle(size: 12, weight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.palette,
    required this.event,
    required this.color,
  });

  final OverlayPalette palette;
  final DebugEvent event;
  final Color color;

  String _formatTime(DateTime time) {
    String two(int v) => v.toString().padLeft(2, '0');
    String three(int v) => v.toString().padLeft(3, '0');
    return '${two(time.hour)}:${two(time.minute)}:${two(time.second)}.'
        '${three(time.millisecond)}';
  }

  @override
  Widget build(BuildContext context) {
    final detail = event.detail;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        decoration: palette.cardDecoration,
        child: detail == null
            ? Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: _row(context),
              )
            : ExpansionTile(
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
                title: _row(context),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SelectableText(
                      detail,
                      style: palette.textStyle(
                        size: 11,
                        weight: FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _row(BuildContext context) {
    return Row(
      children: [
        Text(
          _formatTime(event.time),
          style: palette.textStyle(size: 11, weight: FontWeight.w400),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: palette.dark ? 0.18 : 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            event.category,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            event.title,
            style: palette.textStyle(size: 12.5, weight: FontWeight.w500),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
