import 'package:flutter/material.dart';

class AppSpacing {
  const AppSpacing._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;
  static const double giant = 48;

  static const double screenH = 16;
  static const double screenV = 16;

  /// Section rhythm / grid gutters run tight — the storefront is image-first,
  /// so chrome spacing yields to photography (thin gutters, dense grids).
  /// §9.63: every helper below sits on the 4-point grid (most on 8).
  static const double sectionGap = 16;
  static const double headerToContent = 12;
  static const double gridCross = 4;
  static const double gridMain = 4;
  static const double cardPadding = 12;
  static const double listGap = 12;
  static const double chipGap = 8;

  // Section rhythm per device class (architecture §2.3, tightened).
  static const double sectionGapCompact = 16;
  static const double sectionGapMedium = 24;
  static const double sectionGapExpanded = 28;

  // Grid gutters per device class (architecture §3.1, tightened to thin gaps).
  static const double gutterCompact = 4;
  static const double gutterMedium = 8;
  static const double gutterExpanded = 12;

  static const EdgeInsets screen = EdgeInsets.symmetric(
    horizontal: 16,
    vertical: 16,
  );
  static const EdgeInsets card = EdgeInsets.all(12);
  static const EdgeInsets section = EdgeInsets.fromLTRB(16, 0, 16, 24);
}

class AppRadius {
  const AppRadius._();

  static const double xs = 2;
  static const double sm = 4;
  static const double md = 6;
  static const double lg = 8;
  static const double xl = 10;
  static const double xxl = 14;
  static const double pill = 999;

  static const BorderRadius allXs = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius allSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius allMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius allLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius allXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius allXxl = BorderRadius.all(Radius.circular(xxl));
  static const BorderRadius allPill = BorderRadius.all(Radius.circular(pill));

  static const double circle = 999;
}

class AppPalette {
  const AppPalette._();

  /// Soft ivory customer page background (`#FAF9F6`).
  static const Color background = Color(0xFFFAF9F6);
  /// Clean white for header, menus, cards, forms, dialogs, and tables.
  static const Color surface = Color(0xFFFFFFFF);
  /// Soft teal tint well (`#E8F6F5`) for subtle highlights & photography.
  static const Color surfaceMuted = Color(0xFFE8F6F5);
  /// Primary text — rich charcoal (`#1F2A2E`).
  static const Color textPrimary = Color(0xFF1F2A2E);
  /// Secondary text (`#5F6B70`).
  static const Color textSecondary = Color(0xFF5F6B70);
  /// Hint text cleared for AA contrast on white & ivory surfaces.
  static const Color textHint = Color(0xFF5F6B70);
  static const Color divider = Color(0xFFE5E7E4);
  static const Color border = Color(0xFFE5E7E4);
  static const Color skeleton = Color(0xFFE8ECEA);
  static const Color skeletonHighlight = Color(0xFFF6F7F5);
  static const Color success = Color(0xFF1E7F4F);
  static const Color warning = Color(0xFF9A6200);
  static const Color error = Color(0xFFB3261E);
  static const Color info = Color(0xFF0B6E6A);
  static const Color overlay = Color(0xCC08524F);

  /// Accent Deep Teal (`#0B6E6A`) — primary buttons, links, active items.
  static const Color gold = Color(0xFF0B6E6A);

  /// Soft teal tint (`#E8F6F5`) for selected chips & highlights.
  static const Color goldLight = Color(0xFFE8F6F5);

  /// Pressed / dark teal (`#08524F`) — AA+ contrast for small text.
  static const Color goldDark = Color(0xFF08524F);

  /// Ink used on teal fills.
  static const Color onGold = Color(0xFFFFFFFF);

  // --- Jewellery storefront brand (architecture §2.1) --------------------
  /// Monochrome primary retained under its legacy semantic name.
  static const Color copper = Color(0xFF1F2A2E);

  /// Secondary ink used for muted links and controls.
  static const Color copperDark = Color(0xFF08524F);

  /// Pressed state for primary controls.
  static const Color copperPressed = Color(0xFF08524F);

  /// Selected chips and subtle eligible-state surfaces.
  static const Color copperTint = Color(0xFFE8F6F5);

  /// Alternate ivory section band.
  static const Color warm = Color(0xFFFAF9F6);

  /// Hairline dividers / card borders on light surfaces.
  static const Color hairline = Color(0xFFE5E7E4);

  /// Architectural ink (headings/body) per spec.
  static const Color ink = Color(0xFF1F2A2E);

  /// Supporting text per spec.
  static const Color textSupporting = Color(0xFF5F6B70);

  /// Captions / strikethrough MRP per spec — AA on white and ivory (§10.73).
  static const Color textMuted = Color(0xFF5F6B70);

  /// Mobile drawer / dark chrome surface (inferred from white icon set).
  static const Color drawerSurface = Color(0xFF1E1E1E);

  // Metal swatch colours (replace with brand swatch images when available).
  static const Color metalYellow = Color(0xFFE6C46A);
  static const Color metalWhite = Color(0xFFE5E5E8);
  static const Color metalRose = Color(0xFFE8B4A0);

  // --- Unified Deep Teal semantic aliases --------------------------------
  static const Color tealPrimary = Color(0xFF0B6E6A);
  static const Color tealDeep = Color(0xFF08524F);
  static const Color tealAqua = Color(0xFF0B6E6A);
  static const Color tealSoft = Color(0xFFE8F6F5);
  static const Color tealWash = Color(0xFFFAF9F6);
  static const Color mistBorder = Color(0xFFE5E7E4);
  static const Color obsidianFooter = Color(0xFF08524F);
  /// Thin dividers and premium badges only — never small text on white.
  static const Color champagneGold = Color(0xFFB08D57);
}

/// Shared layout bounds so customer & admin pages stay visually aligned.
class AppLayout {
  const AppLayout._();

  static const double customerMaxWidth = 1440;
  static const double dialogSmall = 440;
  static const double dialogMedium = 720;
  static const double dialogLarge = 1100;
  static const double sidePanel = 640;

  static EdgeInsets customerPadding(double width) {
    if (width >= 1024) return const EdgeInsets.symmetric(horizontal: 48);
    if (width >= 768) return const EdgeInsets.symmetric(horizontal: 24);
    return const EdgeInsets.symmetric(horizontal: 16);
  }
}

/// Dark-mode counterparts of [AppPalette].
///
/// Warm near-blacks rather than pure `#000` so the ivory/gold brand identity
/// survives the switch: every value is a few steps darker than the light-mode
/// surface it replaces, and the text values clear 4.5:1 AA on [background].
class AppPaletteDark {
  const AppPaletteDark._();

  /// Page background — warm near-black (light mode's `#FAF8F4` inverted).
  static const Color background = Color(0xFF141311);
  /// Cards, sheets and inputs.
  static const Color surface = Color(0xFF1C1B19);
  /// Muted fills (chips, inputs, skeleton tracks).
  static const Color surfaceMuted = Color(0xFF24221F);
  /// Primary text — warm ivory (light mode's ink inverted).
  static const Color textPrimary = Color(0xFFF5F2EC);
  /// Supporting text.
  static const Color textSecondary = Color(0xFFB8B3AA);
  /// Hint / caption text.
  static const Color textHint = Color(0xFF8C877D);
  /// Hairline dividers.
  static const Color divider = Color(0xFF33302B);
  /// Card / input borders.
  static const Color border = Color(0xFF3B3733);
  /// Skeleton shimmer base.
  static const Color skeleton = Color(0xFF26241F);

  /// Accent gold, lifted for contrast on dark surfaces.
  static const Color gold = Color(0xFFD4AF6A);
  /// Gold tint for selected chips (dark equivalent of `goldLight`).
  static const Color goldLight = Color(0xFF3A3123);
  /// Small gold text on dark — AA on [background].
  static const Color goldDark = Color(0xFFE4C98F);

  /// Status colours, lifted for dark backgrounds.
  static const Color success = Color(0xFF5BBF82);
  static const Color warning = Color(0xFFE0B34A);
  static const Color error = Color(0xFFE0756A);
  static const Color info = Color(0xFF6FB6CE);
}

/// Font families used across the storefront.
///
/// [heading] is the premium serif (Playfair Display, OFL) applied to display
/// and headline styles when premium typography is enabled in Settings; it is
/// only resolved at runtime when the consuming app bundles the asset, so apps
/// that do not declare it silently fall back to the platform default.
class AppFonts {
  const AppFonts._();

  /// Body / UI sans — declared by every consuming app.
  static const String body = 'Inter';

  /// Premium serif for display & headline styles.
  static const String heading = 'PlayfairDisplay';
}

class AppShadows {
  const AppShadows._();

  static const List<BoxShadow> none = [];

  static const List<BoxShadow> subtle = [
    BoxShadow(color: Color(0x0A000000), blurRadius: 8, offset: Offset(0, 2)),
  ];

  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 4)),
  ];

  static const List<BoxShadow> raised = [
    BoxShadow(color: Color(0x14000000), blurRadius: 20, offset: Offset(0, 8)),
  ];

  /// Hover-lifted card / mega-menu panel elevation (architecture §2.3).
  static const List<BoxShadow> lift = [
    BoxShadow(color: Color(0x14000000), blurRadius: 24, offset: Offset(0, 6)),
  ];

  static List<BoxShadow> primary(Color color) => [
    BoxShadow(
      color: color.withValues(alpha: 0.28),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
  ];
}

class AppTypography {
  const AppTypography._();

  static const TextStyle display = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w300,
    letterSpacing: -1.0,
    height: 1.15,
    color: AppPalette.textPrimary,
  );

  static const TextStyle headline = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.5,
    height: 1.2,
    color: AppPalette.textPrimary,
  );

  static const TextStyle title = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.3,
    height: 1.25,
    color: AppPalette.textPrimary,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.3,
    color: AppPalette.textPrimary,
  );

  static const TextStyle subtitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    height: 1.4,
    color: AppPalette.textPrimary,
  );

  static const TextStyle body = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.55,
    color: AppPalette.textPrimary,
  );

  static const TextStyle bodyMuted = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.55,
    color: AppPalette.textSecondary,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: AppPalette.textSecondary,
  );

  static const TextStyle label = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.3,
    height: 1.2,
    color: AppPalette.textPrimary,
  );

  static const TextStyle overline = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    // UI spec §2.10: keep tracking tight on small text.
    letterSpacing: 0.4,
    height: 1.2,
    color: AppPalette.textSecondary,
  );

  static const TextStyle price = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    height: 1.2,
    color: AppPalette.textPrimary,
  );

  static const TextStyle priceLarge = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.15,
    color: AppPalette.textPrimary,
  );

  static const TextStyle priceStrike = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.2,
    color: AppPalette.textHint,
    decoration: TextDecoration.lineThrough,
  );

  static const TextStyle button = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.3,
    height: 1.2,
  );

  static const TextStyle buttonSmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.3,
    height: 1.2,
  );

  // --- Jewellery storefront additions (architecture §2.2) ----------------

  /// Top-nav label: UI sans, uppercase, tracked out. Uppercase the string
  /// at the call site (`label.toUpperCase()`).
  static const TextStyle navLabel = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    // UI spec §2.10: keep tracking tight on small text.
    letterSpacing: 0.4,
    height: 1.2,
    color: AppPalette.textPrimary,
  );

  /// Primary button label: uppercase, tracked (§2.2).
  static const TextStyle buttonUppercase = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.4,
    height: 1.2,
    color: Colors.white,
  );

  /// Hero / display headline for the expanded shell (§2.2: 48/56).
  static const TextStyle heroLarge = TextStyle(
    fontSize: 48,
    fontWeight: FontWeight.w500,
    letterSpacing: -1.2,
    height: 1.1,
    color: AppPalette.textPrimary,
  );

  /// Small muted eyebrow above section titles.
  static const TextStyle eyebrow = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    // UI spec §2.10: mild tracking, legible at 12 px.
    letterSpacing: 0.6,
    height: 1.3,
    color: AppPalette.goldDark,
  );

  /// Footer column heading (§5.8).
  static const TextStyle footerHeading = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.4,
    height: 1.3,
    color: AppPalette.textPrimary,
  );
}

class AppGrid {
  const AppGrid._();

  static SliverGridDelegateWithFixedCrossAxisCount product({
    required int crossAxisCount,
    double crossAxisSpacing = AppSpacing.gridCross,
    double mainAxisSpacing = AppSpacing.gridMain,
    double childAspectRatio = 0.68,
  }) {
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: crossAxisCount,
      crossAxisSpacing: crossAxisSpacing,
      mainAxisSpacing: mainAxisSpacing,
      childAspectRatio: childAspectRatio,
    );
  }
}

class AppDurations {
  const AppDurations._();

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);
  static const Duration carousel = Duration(milliseconds: 3000);
}
