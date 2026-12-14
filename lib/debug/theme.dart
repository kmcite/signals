import 'package:flutter/material.dart';

/// Central palette for the debug overlay. Every color/spacing decision in the
/// panel flows through here so dark and light themes stay cohesive.
class OverlayPalette {
  const OverlayPalette({required this.light});

  final bool light;

  bool get dark => !light;

  // ── Surfaces ────────────────────────────────────────────────────────────
  Color get panelBackground => light
      ? Colors.white.withValues(alpha: 0.82)
      : const Color(0xFF16181D).withValues(alpha: 0.86);

  Color get panelBorder => light
      ? Colors.white.withValues(alpha: 0.9)
      : Colors.white.withValues(alpha: 0.12);

  Color get backdrop => light
      ? Colors.black.withValues(alpha: 0.10)
      : Colors.black.withValues(alpha: 0.35);

  Color get cardBackground => light
      ? Colors.white.withValues(alpha: 0.75)
      : Colors.white.withValues(alpha: 0.06);

  Color get cardBorder => light
      ? const Color(0xFFE3E6EB)
      : Colors.white.withValues(alpha: 0.09);

  Color get chipBackground => light
      ? const Color(0xFFEFF1F5)
      : Colors.white.withValues(alpha: 0.08);

  // ── Text ────────────────────────────────────────────────────────────────
  Color get titleText => light ? const Color(0xFF171A20) : const Color(0xFFF2F4F8);

  Color get primaryText => light ? const Color(0xFF262A33) : const Color(0xFFE4E8EF);

  Color get secondaryText => light
      ? const Color(0xFF6B7280)
      : const Color(0xFF9AA3B2);

  Color get divider => light
      ? const Color(0xFFE3E6EB)
      : Colors.white.withValues(alpha: 0.08);

  // ── Chrome ──────────────────────────────────────────────────────────────
  Color get fabBackground => light
      ? const Color(0xFF171A20)
      : const Color(0xFFF2F4F8);

  Color get fabIcon => light ? Colors.white : const Color(0xFF171A20);

  Color get accent => const Color(0xFF5B8CFF);

  // ── Kind accents ────────────────────────────────────────────────────────
  static const signal = Color(0xFF5B8CFF);
  static const collection = Color(0xFF3ECF8E);
  static const timer = Color(0xFFFFB454);
  static const effect = Color(0xFFB28CFF);
  static const node = Color(0xFF4DD0E1);
  static const widgetConsumer = Color(0xFFFF7A90);
  static const bloc = Color(0xFF7AA7FF);
  static const redux = Color(0xFF9C6BFF);
  static const riverpod = Color(0xFF4FC3F7);
  static const router = Color(0xFF6ED0A8);
  static const injected = Color(0xFFF2C14E);
  static const scope = Color(0xFF8CE99A);
  static const other = Color(0xFF9AA3B2);

  /// Accent for a [debugKindOf] key (graph nodes, node list sections).
  Color kindColor(String kind) => switch (kind) {
    'Signal' => signal,
    'ListSignal' || 'SetSignal' || 'MapSignal' => collection,
    'Clock' ||
    'Countdown' ||
    'Stopwatch' ||
    'Heartbeat' ||
    'Periodic timer' => timer,
    'Effect' => effect,
    'Widget consumer' => widgetConsumer,
    _ when kind.startsWith('Node') => node,
    _ => other,
  };

  /// Accent for a [debugSectionOf] key (overview / systems subsystems).
  Color sectionColor(String section) => switch (section) {
    'Signals' => signal,
    'Collections' => collection,
    'Timers' => timer,
    'Effects' => effect,
    'Nodes' => node,
    'Widget consumers' => widgetConsumer,
    'Blocs' => bloc,
    'Redux stores' => redux,
    'Providers' => riverpod,
    'Routers' => router,
    'Injected' => injected,
    'Tree scopes' => scope,
    _ => other,
  };

  // ── Shape / spacing ─────────────────────────────────────────────────────
  static const panelRadius = 24.0;
  static const cardRadius = 14.0;
  static const gap = 12.0;
  static const pad = 16.0;

  BorderRadius get cardBorderRadius => BorderRadius.circular(cardRadius);

  BoxDecoration get cardDecoration => BoxDecoration(
    color: cardBackground,
    borderRadius: cardBorderRadius,
    border: Border.all(color: cardBorder),
  );

  TextStyle get titleStyle => TextStyle(
    color: titleText,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.4,
  );

  TextStyle get sectionHeaderStyle => TextStyle(
    color: secondaryText,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.8,
  );

  TextStyle textStyle({double size = 13, FontWeight weight = FontWeight.w500}) =>
      TextStyle(color: primaryText, fontSize: size, fontWeight: weight);
}
