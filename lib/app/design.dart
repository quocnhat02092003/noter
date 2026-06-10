import 'package:flutter/material.dart';

/// Central design tokens for Noter's "calm & refined" system.
///
/// Everything visual references these so spacing, radius and motion stay
/// consistent across every screen. Colors live in [AppTheme] and on the
/// per-context enums; this file owns rhythm (space), shape (radius) and
/// motion (duration/curve).
class Insets {
  Insets._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Standard horizontal page gutter.
  static const double gutter = 20;

  /// Bottom padding so the last list item clears the FAB + nav bar.
  static const double scrollBottom = 120;
}

/// Corner radii. Calm UIs lean on generous, consistent rounding.
class Radii {
  Radii._();

  static const Radius xs = Radius.circular(8);
  static const Radius sm = Radius.circular(12);
  static const Radius md = Radius.circular(16);
  static const Radius lg = Radius.circular(20);
  static const Radius xl = Radius.circular(28);
  static const Radius pill = Radius.circular(999);

  static const BorderRadius brXs = BorderRadius.all(xs);
  static const BorderRadius brSm = BorderRadius.all(sm);
  static const BorderRadius brMd = BorderRadius.all(md);
  static const BorderRadius brLg = BorderRadius.all(lg);
  static const BorderRadius brXl = BorderRadius.all(xl);
  static const BorderRadius brPill = BorderRadius.all(pill);
}

/// Motion tokens. One language for every transition and micro-interaction.
class Motion {
  Motion._();

  static const Duration fast = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 280);
  static const Duration slow = Duration(milliseconds: 420);

  /// Emphasized easing (Material 3 spec feel) for entrances/exits.
  static const Curve emphasized = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve standard = Curves.easeOutCubic;
  static const Curve gentle = Curves.easeInOutCubic;
}

/// Soft, layered shadows for cards lifted off calm surfaces.
class Shadows {
  Shadows._();

  static List<BoxShadow> card(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
      ];
    }
    return const [
      BoxShadow(
        color: Color(0x0F1A1A1A),
        blurRadius: 18,
        offset: Offset(0, 8),
      ),
      BoxShadow(
        color: Color(0x0A1A1A1A),
        blurRadius: 2,
        offset: Offset(0, 1),
      ),
    ];
  }
}

/// A fixed-size empty box, used as a typed gap between widgets.
///
/// `const Gap(Insets.md)` reads cleaner than scattered `SizedBox`es and keeps
/// spacing on the token scale.
class Gap extends StatelessWidget {
  const Gap(this.size, {super.key});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size);
}
