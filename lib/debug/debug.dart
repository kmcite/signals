/// Debug tooling: [DebugOverlay] wraps an app and adds a floating hub button
/// that opens a glassmorphic devtools panel with five tabs — Overview, Graph,
/// Nodes, Events, Systems — inspecting the live reactive graph plus the
/// bloc/redux/riverpod/router/injected/scope subsystems.
library;

import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:signals/bloc/bloc.dart';

import 'events_view.dart';
import 'graph_view.dart';
import 'nodes_view.dart';
import 'overview.dart';
import 'shared.dart';
import 'systems_view.dart';
import 'theme.dart';

/// Ticks every [interval] while the panel is open so views that read global
/// registries (which have no change notifier) stay live.
class DebugPanelController extends ChangeNotifier {
  DebugPanelController({this.interval = const Duration(milliseconds: 500)});

  final Duration interval;
  Timer? _timer;
  int get tick => _tick;
  var _tick = 0;

  void start() {
    _timer ??= Timer.periodic(interval, (_) {
      _tick++;
      notifyListeners();
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

/// Wraps [child] and overlays a glassmorphic debug panel, toggled by a
/// floating hub button. Only the panel is restyled by the theme toggle;
/// [child] is never affected.
class const DebugOverlay({
  super.key,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<DebugOverlay> createState() => _DebugOverlayState();
}

enum _DebugTab { overview, graph, nodes, events, systems }

class _DebugOverlayState extends State<DebugOverlay> {
  bool _isOpen = false;
  bool _light = false;
  var _tab = _DebugTab.overview;

  void _toggle() => setState(() => _isOpen = !_isOpen);
  void _toggleTheme() => setState(() => _light = !_light);

  @override
  Widget build(BuildContext context) {
    final palette = OverlayPalette(light: _light);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            widget.child,
            Positioned(
              right: 16,
              bottom: 16,
              child: FloatingActionButton.small(
                backgroundColor: palette.fabBackground,
                elevation: 4,
                child: Icon(Icons.hub, color: palette.fabIcon),
                onPressed: _toggle,
              ),
            ),
            if (_isOpen)
              Positioned.fill(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    color: palette.backdrop,
                    child: SafeArea(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final narrow =
                              constraints.maxWidth < kDebugNarrowBreakpoint;
                          return Padding(
                            padding: EdgeInsets.all(narrow ? 8 : 16),
                            child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            OverlayPalette.panelRadius,
                          ),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                            child: Container(
                              decoration: BoxDecoration(
                                color: palette.panelBackground,
                                borderRadius: BorderRadius.circular(
                                  OverlayPalette.panelRadius,
                                ),
                                border: Border.all(
                                  color: palette.panelBorder,
                                  width: 1.5,
                                ),
                              ),
                              child: _DebugPanel(
                                palette: palette,
                                tab: _tab,
                                onTabChanged: (tab) =>
                                    setState(() => _tab = tab),
                                onClose: _toggle,
                                onToggleTheme: _toggleTheme,
                              ),
                            ),
                          ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DebugPanel extends StatefulWidget {
  const _DebugPanel({
    required this.palette,
    required this.tab,
    required this.onTabChanged,
    required this.onClose,
    required this.onToggleTheme,
  });

  final OverlayPalette palette;
  final _DebugTab tab;
  final ValueChanged<_DebugTab> onTabChanged;
  final VoidCallback onClose;
  final VoidCallback onToggleTheme;

  @override
  State<_DebugPanel> createState() => _DebugPanelState();
}

class _DebugPanelState extends State<_DebugPanel> {
  late final DebugPanelController _controller;

  @override
  void initState() {
    super.initState();
    _installInstrumentation();
    _controller = DebugPanelController()..start();
  }

  /// Wrap [BlocObserver.instance] with [DebugBlocObserver] once, chaining
  /// whatever observer was previously installed.
  void _installInstrumentation() {
    if (BlocObserver.instance is! DebugBlocObserver) {
      BlocObserver.instance = DebugBlocObserver(BlocObserver.instance);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < kDebugNarrowBreakpoint;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: narrow
                    ? Column(
                        children: [
                          Row(
                            children: [
                              const SizedBox(width: 8),
                              Icon(Icons.hub, size: 18, color: palette.accent),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'SIGNALS DEVTOOLS',
                                  style: palette.titleStyle,
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                              IconButton(
                                tooltip: palette.light
                                    ? 'Dark theme'
                                    : 'Light theme',
                                icon: Icon(
                                  palette.light
                                      ? Icons.dark_mode
                                      : Icons.light_mode,
                                  size: 20,
                                  color: palette.secondaryText,
                                ),
                                onPressed: widget.onToggleTheme,
                              ),
                              IconButton(
                                tooltip: 'Close',
                                icon: Icon(
                                  Icons.close,
                                  size: 20,
                                  color: palette.secondaryText,
                                ),
                                onPressed: widget.onClose,
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _TabSwitcher(
                                  palette: palette,
                                  tab: widget.tab,
                                  onChanged: widget.onTabChanged,
                                  spread: true,
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          const SizedBox(width: 8),
                          Icon(Icons.hub, size: 18, color: palette.accent),
                          const SizedBox(width: 8),
                          Text('SIGNALS DEVTOOLS', style: palette.titleStyle),
                          const Spacer(),
                          _TabSwitcher(
                            palette: palette,
                            tab: widget.tab,
                            onChanged: widget.onTabChanged,
                          ),
                          IconButton(
                            tooltip: palette.light
                                ? 'Dark theme'
                                : 'Light theme',
                            icon: Icon(
                              palette.light
                                  ? Icons.dark_mode
                                  : Icons.light_mode,
                              size: 20,
                              color: palette.secondaryText,
                            ),
                            onPressed: widget.onToggleTheme,
                          ),
                          IconButton(
                            tooltip: 'Close',
                            icon: Icon(
                              Icons.close,
                              size: 20,
                              color: palette.secondaryText,
                            ),
                            onPressed: widget.onClose,
                          ),
                        ],
                      ),
              ),
              Divider(height: 1, color: palette.divider),
              Expanded(
                // The switcher child must keep a stable identity across the
                // controller's 500 ms rebuilds, or AnimatedSwitcher treats every
                // tick as a tab change and the transition never settles. The
                // cached body is only rebuilt when the tab or palette changes.
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  child: _body(palette, narrow),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget? _cachedBody;
  _DebugTab? _cachedBodyTab;
  OverlayPalette? _cachedBodyPalette;
  bool? _cachedBodyNarrow;

  Widget _body(OverlayPalette palette, bool narrow) {
    if (_cachedBody == null ||
        _cachedBodyTab != widget.tab ||
        _cachedBodyPalette != palette ||
        _cachedBodyNarrow != narrow) {
      _cachedBodyTab = widget.tab;
      _cachedBodyPalette = palette;
      _cachedBodyNarrow = narrow;
      _cachedBody = _buildTab(palette, narrow);
    }
    return _cachedBody!;
  }

  Widget _buildTab(OverlayPalette palette, bool narrow) {
    switch (widget.tab) {
      case _DebugTab.overview:
        return OverviewView(key: const ValueKey('overview'), palette: palette, controller: _controller, narrow: narrow);
      case _DebugTab.graph:
        return GraphView(key: const ValueKey('graph'), palette: palette, controller: _controller, narrow: narrow);
      case _DebugTab.nodes:
        return NodesView(key: const ValueKey('nodes'), palette: palette, controller: _controller, narrow: narrow);
      case _DebugTab.events:
        return EventsView(key: const ValueKey('events'), palette: palette, controller: _controller, narrow: narrow);
      case _DebugTab.systems:
        return SystemsView(key: const ValueKey('systems'), palette: palette, controller: _controller, narrow: narrow);
    }
  }
}

class _TabSwitcher extends StatelessWidget {
  const _TabSwitcher({
    required this.palette,
    required this.tab,
    required this.onChanged,
    this.spread = false,
  });

  final OverlayPalette palette;
  final _DebugTab tab;
  final ValueChanged<_DebugTab> onChanged;

  /// When true (narrow layouts) the buttons fill the full width, evenly
  /// spaced, instead of hugging their content.
  final bool spread;

  static const _tabs = <(_DebugTab, String, IconData)>[
    (_DebugTab.overview, 'Overview', Icons.dashboard_outlined),
    (_DebugTab.graph, 'Graph', Icons.account_tree_outlined),
    (_DebugTab.nodes, 'Nodes', Icons.list_alt),
    (_DebugTab.events, 'Events', Icons.bolt),
    (_DebugTab.systems, 'Systems', Icons.grid_view),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.chipBackground,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: spread ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment:
            spread ? MainAxisAlignment.spaceEvenly : MainAxisAlignment.start,
        children: [
          for (final (t, label, icon) in _tabs)
            _TabButton(
              palette: palette,
              label: label,
              icon: icon,
              selected: tab == t,
              onTap: () => onChanged(t),
            ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.palette,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final OverlayPalette palette;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? palette.accent : palette.secondaryText;
    return Tooltip(
      message: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? palette.accent.withValues(alpha: palette.dark ? 0.22 : 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }
}
