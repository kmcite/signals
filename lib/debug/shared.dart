import 'package:flutter/material.dart';

import 'theme.dart';

/// Small shared building blocks for the debug panel.

/// Single shared breakpoint for the panel: below this width the views switch
/// to portrait-friendly layouts (two-line header, 2×2 stat grid, wrapping
/// toolbars).
const kDebugNarrowBreakpoint = 640.0;

/// Section header: uppercase label + count badge, with kind-colored accent.
class DebugSectionHeader extends StatelessWidget {
  const DebugSectionHeader({
    super.key,
    required this.palette,
    required this.title,
    this.count,
    this.accent,
  });

  final OverlayPalette palette;
  final String title;
  final int? count;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final color = accent ?? palette.accent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: palette.sectionHeaderStyle,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: 6),
            _CountBadge(palette: palette, count: count!, color: color),
          ],
        ],
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({
    required this.palette,
    required this.count,
    required this.color,
  });

  final OverlayPalette palette;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: palette.dark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Icon + label + trailing row used by overview breakdowns and systems rows.
class DebugTile extends StatelessWidget {
  const DebugTile({
    super.key,
    required this.palette,
    required this.icon,
    required this.title,
    this.subtitle,
    this.accent,
    this.trailing,
    this.onTap,
    this.dense = false,
  });

  final OverlayPalette palette;
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? accent;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final color = accent ?? palette.secondaryText;
    return InkWell(
      borderRadius: palette.cardBorderRadius,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: dense ? 7 : 10,
        ),
        decoration: palette.cardDecoration,
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: palette.textStyle(weight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: palette.textStyle(
                        size: 12,
                        weight: FontWeight.w400,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Friendly empty state with an icon and message.
class DebugEmptyState extends StatelessWidget {
  const DebugEmptyState({
    super.key,
    required this.palette,
    required this.icon,
    required this.message,
    this.hint,
  });

  final OverlayPalette palette;
  final IconData icon;
  final String message;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: palette.secondaryText),
            const SizedBox(height: 12),
            Text(
              message,
              style: palette.textStyle(size: 14, weight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(
                hint!,
                style: palette.textStyle(size: 12, weight: FontWeight.w400),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small rounded status badge (e.g. "closed", "error").
class DebugBadge extends StatelessWidget {
  const DebugBadge({
    super.key,
    required this.palette,
    required this.label,
    required this.color,
  });

  final OverlayPalette palette;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: palette.dark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
