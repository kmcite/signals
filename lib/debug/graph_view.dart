import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:signals/core/core.dart';
import 'package:signals/signal_consumer/signal_consumer.dart';

import 'debug.dart';
import 'inspect.dart';
import 'shared.dart';
import 'theme.dart';

const _kMaxGraphNodes = 250;
const _kCanvasSize = 1400.0;

/// Tab 2 — node-link diagram of the reactive graph. Force-directed
/// (Fruchterman–Reingold-ish) layout computed incrementally on a Ticker,
/// pan/zoom via [InteractiveViewer], tap to select, bottom detail sheet with
/// tappable neighbors.
class GraphView extends StatefulWidget {
  const GraphView({
    super.key,
    required this.palette,
    required this.controller,
    required this.narrow,
  });

  final OverlayPalette palette;
  final DebugPanelController controller;

  /// Below [kDebugNarrowBreakpoint]: the legend switches from horizontally
  /// scrolling to a wrapping grid.
  final bool narrow;

  @override
  State<GraphView> createState() => _GraphViewState();
}

class _GraphViewState extends State<GraphView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _layout = _GraphLayout();
  NodeMixin? _selected;

  /// Membership signature from the last controller tick — new/removed nodes
  /// restart the simulation.
  int _lastSignature = -1;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    final nodes = _visibleNodes();
    final signature = Object.hash(nodes.length, _edgesOf(nodes).length);
    if (signature != _lastSignature) {
      _lastSignature = signature;
      _layout.syncNodes(nodes);
    }
    if (_layout.stepAll(nodes, _edgesOf(nodes))) {
      setState(() {}); // still moving
    }
  }

  List<NodeMixin> _visibleNodes() {
    final all = globalNodes.toList()
      ..sort((a, b) => (b.sinks.length + b.sources.length)
          .compareTo(a.sinks.length + a.sources.length));
    return all.take(_kMaxGraphNodes).toList();
  }

  Set<(NodeMixin, NodeMixin)> _edgesOf(List<NodeMixin> nodes) {
    final set = nodes.toSet();
    final edges = <(NodeMixin, NodeMixin)>{};
    for (final node in nodes) {
      for (final sink in node.sinks) {
        if (set.contains(sink)) edges.add((node, sink));
      }
    }
    return edges;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTapUp(TapUpDetails details) {
    final local = details.localPosition;
    NodeMixin? hit;
    var best = 28.0 * 28.0;
    for (final entry in _layout.positions.entries) {
      final d = (entry.value - local).distanceSquared;
      if (d < best) {
        best = d;
        hit = entry.key;
      }
    }
    setState(() => _selected = hit);
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final nodes = _visibleNodes();
    final edges = _edgesOf(nodes);
    final capped = globalNodes.length > _kMaxGraphNodes;

    if (nodes.isEmpty) {
      return DebugEmptyState(
        palette: palette,
        icon: Icons.account_tree_outlined,
        message: 'The reactive graph is empty',
        hint: 'Create a signal, effect or Watch to see it here.',
      );
    }

    return Column(
      children: [
        if (capped)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            color: palette.chipBackground,
            child: Text(
              '${globalNodes.length} nodes — showing the $_kMaxGraphNodes most connected.',
              style: palette.textStyle(size: 11, weight: FontWeight.w500),
            ),
          ),
        Expanded(
          child: GestureDetector(
            onTapUp: _onTapUp,
            child: InteractiveViewer(
              maxScale: 6,
              minScale: 0.15,
              boundaryMargin: const EdgeInsets.all(400),
              child: SizedBox(
                width: _kCanvasSize,
                height: _kCanvasSize,
                child: CustomPaint(
                  painter: _GraphPainter(
                    palette: palette,
                    layout: _layout,
                    edges: edges,
                    selected: _selected,
                  ),
                ),
              ),
            ),
          ),
        ),
        _GraphLegend(palette: palette, narrow: widget.narrow),
        if (_selected != null && globalNodes.contains(_selected))
          _NodeDetailSheet(
            key: ValueKey(_selected),
            palette: palette,
            node: _selected!,
            onJump: (node) => setState(() => _selected = node),
            onClose: () => setState(() => _selected = null),
          )
        else if (_selected != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Selected node was disposed.',
                    style: palette.textStyle(size: 12),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _selected = null),
                  child: const Text('Dismiss'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Incremental Fruchterman–Reingold-ish layout. Positions persist across
/// frames; [stepAll] runs a batch of iterations and reports whether anything
/// is still moving.
class _GraphLayout {
  final positions = <NodeMixin, Offset>{};

  /// Per-run cooling temperature; re-heated when the node set changes.
  var _temperature = 0.0;

  static const _k = 70.0;
  static const _center = Offset(_kCanvasSize / 2, _kCanvasSize / 2);
  static const _iterationsPerTick = 14;

  void syncNodes(List<NodeMixin> nodes) {
    final live = nodes.toSet();
    positions.removeWhere((node, _) => !live.contains(node));
    final random = math.Random(42);
    for (final node in nodes) {
      positions.putIfAbsent(
        node,
        () => _center +
            Offset(
              (random.nextDouble() - 0.5) * 500,
              (random.nextDouble() - 0.5) * 500,
            ),
      );
    }
    _temperature = 24;
  }

  /// Runs [_iterationsPerTick] iterations. Returns true while kinetic energy
  /// remains (i.e. the caller should keep repainting).
  bool stepAll(List<NodeMixin> nodes, Set<(NodeMixin, NodeMixin)> edges) {
    if (_temperature < 0.4) return false;
    for (var i = 0; i < _iterationsPerTick; i++) {
      _iterate(nodes, edges);
    }
    _temperature *= 0.92;
    return _temperature >= 0.4;
  }

  void _iterate(List<NodeMixin> nodes, Set<(NodeMixin, NodeMixin)> edges) {
    final disp = <NodeMixin, Offset>{for (final n in nodes) n: Offset.zero};

    // Repulsion between all pairs.
    for (var i = 0; i < nodes.length; i++) {
      final a = nodes[i];
      final pa = positions[a]!;
      for (var j = i + 1; j < nodes.length; j++) {
        final b = nodes[j];
        final pb = positions[b]!;
        var delta = pa - pb;
        var dist = delta.distance;
        if (dist < 0.01) {
          delta = const Offset(0.3, 0.17);
          dist = 0.35;
        }
        final force = (_k * _k / dist).clamp(0.0, 400.0);
        final dir = delta / dist;
        disp[a] = disp[a]! + dir * force;
        disp[b] = disp[b]! - dir * force;
      }
    }

    // Springs along edges.
    for (final (a, b) in edges) {
      final pa = positions[a]!;
      final pb = positions[b]!;
      final delta = pa - pb;
      final dist = math.max(delta.distance, 0.01);
      final force = (dist * dist / _k).clamp(0.0, 300.0);
      final dir = delta / dist;
      disp[a] = disp[a]! - dir * force;
      disp[b] = disp[b]! + dir * force;
    }

    // Mild gravity toward the canvas center.
    for (final node in nodes) {
      final p = positions[node]!;
      final toward = _center - p;
      disp[node] = disp[node]! + toward * 0.02;
    }

    // Apply, capped by temperature.
    for (final node in nodes) {
      final d = disp[node]!;
      final len = d.distance;
      if (len < 0.01) continue;
      final step = math.min(len, _temperature);
      positions[node] = positions[node]! + d / len * step;
    }
  }
}

class _GraphPainter extends CustomPainter {
  _GraphPainter({
    required this.palette,
    required this.layout,
    required this.edges,
    required this.selected,
  });

  final OverlayPalette palette;
  final _GraphLayout layout;
  final Set<(NodeMixin, NodeMixin)> edges;
  final NodeMixin? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final nodePaint = Paint()..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    final related = <NodeMixin>{};
    if (selected != null) {
      related
        ..addAll(selected!.sinks)
        ..addAll(selected!.sources)
        ..add(selected!);
    }

    // Edges (source → sink), arrowhead at the sink end.
    for (final (a, b) in edges) {
      final pa = layout.positions[a];
      final pb = layout.positions[b];
      if (pa == null || pb == null) continue;
      final dimmed = selected != null && !(a == selected || b == selected);
      final color = dimmed
          ? palette.secondaryText.withValues(alpha: 0.15)
          : (a == selected || b == selected)
              ? palette.accent
              : palette.secondaryText.withValues(alpha: 0.35);
      edgePaint
        ..color = color
        ..strokeWidth = (a == selected || b == selected) ? 2.0 : 1.1;
      canvas.drawLine(pa, pb, edgePaint);

      final dir = (pb - pa);
      final len = dir.distance;
      if (len < 1) continue;
      final unit = dir / len;
      final tip = pb - unit * 11;
      final base = pb - unit * 19;
      final perp = Offset(-unit.dy, unit.dx) * 4.5;
      final path = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(base.dx + perp.dx, base.dy + perp.dy)
        ..lineTo(base.dx - perp.dx, base.dy - perp.dy)
        ..close();
      canvas.drawPath(path, nodePaint..color = color);
    }

    // Nodes.
    for (final entry in layout.positions.entries) {
      final node = entry.key;
      final center = entry.value;
      final kind = debugKindOf(node);
      final accent = palette.kindColor(kind);
      final dimmed = selected != null && !related.contains(node);
      final fill = dimmed
          ? accent.withValues(alpha: 0.10)
          : accent.withValues(alpha: palette.dark ? 0.30 : 0.18);
      final border = dimmed
          ? accent.withValues(alpha: 0.25)
          : accent;

      final isSelected = node == selected;
      final r = isSelected ? 12.0 : (node.sinks.length > 2 ? 10.0 : 8.0);
      final rect = RRect.fromRectAndRadius(
        Rect.fromCircle(center: center, radius: r),
        const Radius.circular(5),
      );
      nodePaint.color = fill;
      canvas.drawRRect(rect, nodePaint);
      borderPaint.color = border;
      borderPaint.strokeWidth = isSelected ? 2.4 : 1.4;
      canvas.drawRRect(rect, borderPaint);

      final tp = TextPainter(
        text: TextSpan(
          text: debugLabelOf(node),
          style: TextStyle(
            color: dimmed
                ? palette.secondaryText.withValues(alpha: 0.35)
                : palette.primaryText,
            fontSize: 9.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: 110);
      tp.paint(
        canvas,
        center + Offset(-tp.width / 2, r + 3),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) => true;
}

class _GraphLegend extends StatelessWidget {
  const _GraphLegend({required this.palette, required this.narrow});

  final OverlayPalette palette;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    const entries = <(String, Color)>[
      ('Signals', OverlayPalette.signal),
      ('Collections', OverlayPalette.collection),
      ('Timers', OverlayPalette.timer),
      ('Effects', OverlayPalette.effect),
      ('Nodes', OverlayPalette.node),
      ('Widgets', OverlayPalette.widgetConsumer),
    ];
    final legend = [
      for (final (label, color) in entries) ...[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.35),
            border: Border.all(color: color),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: palette.textStyle(size: 11, weight: FontWeight.w500),
        ),
        const SizedBox(width: 14),
      ],
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.divider)),
      ),
      child: narrow
          ? Wrap(
              spacing: 0,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: legend,
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: legend),
            ),
    );
  }
}

/// Bottom detail card for the selected node: label, kind, live value,
/// edge counts and tappable neighbors.
class _NodeDetailSheet extends StatelessWidget {
  const _NodeDetailSheet({
    super.key,
    required this.palette,
    required this.node,
    required this.onJump,
    required this.onClose,
  });

  final OverlayPalette palette;
  final NodeMixin node;
  final ValueChanged<NodeMixin> onJump;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final accent = palette.kindColor(debugKindOf(node));
    final neighbors = <(NodeMixin, String)>[
      for (final sink in node.sinks) (sink, '→'),
      for (final source in node.sources) (source, '←'),
    ];
    return Container(
      constraints: const BoxConstraints(maxHeight: 230),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.divider)),
        color: palette.cardBackground,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              shrinkWrap: true,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        debugLabelOf(node),
                        style: palette.textStyle(
                          size: 14,
                          weight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, size: 18, color: palette.secondaryText),
                      onPressed: onClose,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                // Watch keeps value + neighbor subtitles live.
                Watch((context) {
                  final value = debugValueOf(node);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${debugKindOf(node)} · '
                        '${node.sinks.length} sinks / ${node.sources.length} sources',
                        style: palette.textStyle(size: 12),
                      ),
                      if (value != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          truncate(value, 120),
                          style: palette.textStyle(
                            size: 12,
                            weight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ],
                  );
                }),
                if (neighbors.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  for (final (other, arrow) in neighbors.take(20))
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => onJump(other),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 4,
                        ),
                        child: Row(
                          children: [
                            Text(
                              arrow,
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Watch((context) => Text(
                                '${debugLabelOf(other)} — '
                                '${truncate(debugSubtitleOf(other), 60)}',
                                style: palette.textStyle(
                                  size: 11,
                                  weight: FontWeight.w400,
                                ),
                                overflow: TextOverflow.ellipsis,
                              )),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (neighbors.length > 20)
                    Text(
                      '… and ${neighbors.length - 20} more',
                      style: palette.textStyle(size: 11),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
