import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';

/// Hex color helper supporting `#RRGGBB` / `#AARRGGBB` strings and integer ARGB.
Color? parseTokenColor(Object? raw) {
  if (raw == null) return null;
  if (raw is int) return Color(raw);
  final s = raw.toString().trim();
  if (s.isEmpty) return null;
  final hex = s.startsWith('#') ? s.substring(1) : s;
  if (hex.length == 6) {
    final val = int.tryParse(hex, radix: 16);
    return val == null ? null : Color(0xFF000000 | val);
  }
  if (hex.length == 8) {
    final val = int.tryParse(hex, radix: 16);
    return val == null ? null : Color(val);
  }
  return null;
}

String formatTokenColor(Color color) {
  final a = (color.a * 255.0).round().toRadixString(16).padLeft(2, '0');
  final r = (color.r * 255.0).round().toRadixString(16).padLeft(2, '0');
  final g = (color.g * 255.0).round().toRadixString(16).padLeft(2, '0');
  final b = (color.b * 255.0).round().toRadixString(16).padLeft(2, '0');
  return '#${a == 'ff' ? '' : a}$r$g$b'.toUpperCase();
}

@immutable
class TokenPalette {
  const TokenPalette({
    this.ground,
    this.surface,
    this.band,
    this.accent,
    this.accentSoft,
    this.ink,
    this.inkMuted,
    this.hairline,
  });

  final Color? ground;
  final Color? surface;
  final Color? band;
  final Color? accent;
  final Color? accentSoft;
  final Color? ink;
  final Color? inkMuted;
  final Color? hairline;

  bool get isAllDefault =>
      ground == null &&
      surface == null &&
      band == null &&
      accent == null &&
      accentSoft == null &&
      ink == null &&
      inkMuted == null &&
      hairline == null;

  TokenPalette copyWith({
    Color? ground,
    Color? surface,
    Color? band,
    Color? accent,
    Color? accentSoft,
    Color? ink,
    Color? inkMuted,
    Color? hairline,
  }) => TokenPalette(
    ground: ground ?? this.ground,
    surface: surface ?? this.surface,
    band: band ?? this.band,
    accent: accent ?? this.accent,
    accentSoft: accentSoft ?? this.accentSoft,
    ink: ink ?? this.ink,
    inkMuted: inkMuted ?? this.inkMuted,
    hairline: hairline ?? this.hairline,
  );

  Map<String, Object?> toJson() => {
    if (ground != null) 'ground': formatTokenColor(ground!),
    if (surface != null) 'surface': formatTokenColor(surface!),
    if (band != null) 'band': formatTokenColor(band!),
    if (accent != null) 'accent': formatTokenColor(accent!),
    if (accentSoft != null) 'accentSoft': formatTokenColor(accentSoft!),
    if (ink != null) 'ink': formatTokenColor(ink!),
    if (inkMuted != null) 'inkMuted': formatTokenColor(inkMuted!),
    if (hairline != null) 'hairline': formatTokenColor(hairline!),
  };

  factory TokenPalette.fromJson(Map<String, Object?>? json) {
    if (json == null) return const TokenPalette();
    return TokenPalette(
      ground: parseTokenColor(json['ground']),
      surface: parseTokenColor(json['surface']),
      band: parseTokenColor(json['band']),
      accent: parseTokenColor(json['accent']),
      accentSoft: parseTokenColor(json['accentSoft']),
      ink: parseTokenColor(json['ink']),
      inkMuted: parseTokenColor(json['inkMuted']),
      hairline: parseTokenColor(json['hairline']),
    );
  }
}

@immutable
class TokenTypography {
  const TokenTypography({
    this.displayFont,
    this.bodyFont,
    this.eyebrowTracking,
    this.headingScale,
    this.bodyScale,
  });

  final String? displayFont;
  final String? bodyFont;
  final double? eyebrowTracking;
  final double? headingScale;
  final double? bodyScale;

  bool get isAllDefault =>
      displayFont == null &&
      bodyFont == null &&
      eyebrowTracking == null &&
      headingScale == null &&
      bodyScale == null;

  TokenTypography copyWith({
    String? displayFont,
    String? bodyFont,
    double? eyebrowTracking,
    double? headingScale,
    double? bodyScale,
  }) => TokenTypography(
    displayFont: displayFont ?? this.displayFont,
    bodyFont: bodyFont ?? this.bodyFont,
    eyebrowTracking: eyebrowTracking ?? this.eyebrowTracking,
    headingScale: headingScale ?? this.headingScale,
    bodyScale: bodyScale ?? this.bodyScale,
  );

  Map<String, Object?> toJson() => {
    if (displayFont != null) 'displayFont': displayFont,
    if (bodyFont != null) 'bodyFont': bodyFont,
    if (eyebrowTracking != null) 'eyebrowTracking': eyebrowTracking,
    if (headingScale != null) 'headingScale': headingScale,
    if (bodyScale != null) 'bodyScale': bodyScale,
  };

  factory TokenTypography.fromJson(Map<String, Object?>? json) {
    if (json == null) return const TokenTypography();
    return TokenTypography(
      displayFont: json['displayFont'] as String?,
      bodyFont: json['bodyFont'] as String?,
      eyebrowTracking: (json['eyebrowTracking'] as num?)?.toDouble(),
      headingScale: (json['headingScale'] as num?)?.toDouble(),
      bodyScale: (json['bodyScale'] as num?)?.toDouble(),
    );
  }
}

@immutable
class TokenSpacing {
  const TokenSpacing({
    this.sectionPadY,
    this.sectionPadX,
    this.gutter,
    this.maxContentWidth,
    this.stackGap,
    this.itemGap,
    this.sectionGap,
    this.groupGap,
  });

  final double? sectionPadY;
  final double? sectionPadX;
  final double? gutter;
  final double? maxContentWidth;
  final double? stackGap;
  final double? itemGap;
  final double? sectionGap;
  final double? groupGap;

  bool get isAllDefault =>
      sectionPadY == null &&
      sectionPadX == null &&
      gutter == null &&
      maxContentWidth == null &&
      stackGap == null &&
      itemGap == null &&
      sectionGap == null &&
      groupGap == null;

  TokenSpacing copyWith({
    double? sectionPadY,
    double? sectionPadX,
    double? gutter,
    double? maxContentWidth,
    double? stackGap,
    double? itemGap,
    double? sectionGap,
    double? groupGap,
  }) => TokenSpacing(
    sectionPadY: sectionPadY ?? this.sectionPadY,
    sectionPadX: sectionPadX ?? this.sectionPadX,
    gutter: gutter ?? this.gutter,
    maxContentWidth: maxContentWidth ?? this.maxContentWidth,
    stackGap: stackGap ?? this.stackGap,
    itemGap: itemGap ?? this.itemGap,
    sectionGap: sectionGap ?? this.sectionGap,
    groupGap: groupGap ?? this.groupGap,
  );

  Map<String, Object?> toJson() => {
    if (sectionPadY != null) 'sectionPadY': sectionPadY,
    if (sectionPadX != null) 'sectionPadX': sectionPadX,
    if (gutter != null) 'gutter': gutter,
    if (maxContentWidth != null) 'maxContentWidth': maxContentWidth,
    if (stackGap != null) 'stackGap': stackGap,
    if (itemGap != null) 'itemGap': itemGap,
    if (sectionGap != null) 'sectionGap': sectionGap,
    if (groupGap != null) 'groupGap': groupGap,
  };

  factory TokenSpacing.fromJson(Map<String, Object?>? json) {
    if (json == null) return const TokenSpacing();
    return TokenSpacing(
      sectionPadY: (json['sectionPadY'] as num?)?.toDouble(),
      sectionPadX: (json['sectionPadX'] as num?)?.toDouble(),
      gutter: (json['gutter'] as num?)?.toDouble(),
      maxContentWidth: (json['maxContentWidth'] as num?)?.toDouble(),
      stackGap: (json['stackGap'] as num?)?.toDouble(),
      itemGap: (json['itemGap'] as num?)?.toDouble(),
      sectionGap: (json['sectionGap'] as num?)?.toDouble(),
      groupGap: (json['groupGap'] as num?)?.toDouble(),
    );
  }
}

@immutable
class TokenShape {
  const TokenShape({
    this.radiusSm,
    this.radiusMd,
    this.radiusLg,
    this.cardShadow,
    this.hairlineWidth,
  });

  final double? radiusSm;
  final double? radiusMd;
  final double? radiusLg;
  final double? cardShadow;
  final double? hairlineWidth;

  bool get isAllDefault =>
      radiusSm == null &&
      radiusMd == null &&
      radiusLg == null &&
      cardShadow == null &&
      hairlineWidth == null;

  TokenShape copyWith({
    double? radiusSm,
    double? radiusMd,
    double? radiusLg,
    double? cardShadow,
    double? hairlineWidth,
  }) => TokenShape(
    radiusSm: radiusSm ?? this.radiusSm,
    radiusMd: radiusMd ?? this.radiusMd,
    radiusLg: radiusLg ?? this.radiusLg,
    cardShadow: cardShadow ?? this.cardShadow,
    hairlineWidth: hairlineWidth ?? this.hairlineWidth,
  );

  Map<String, Object?> toJson() => {
    if (radiusSm != null) 'radiusSm': radiusSm,
    if (radiusMd != null) 'radiusMd': radiusMd,
    if (radiusLg != null) 'radiusLg': radiusLg,
    if (cardShadow != null) 'cardShadow': cardShadow,
    if (hairlineWidth != null) 'hairlineWidth': hairlineWidth,
  };

  factory TokenShape.fromJson(Map<String, Object?>? json) {
    if (json == null) return const TokenShape();
    return TokenShape(
      radiusSm: (json['radiusSm'] as num?)?.toDouble(),
      radiusMd: (json['radiusMd'] as num?)?.toDouble(),
      radiusLg: (json['radiusLg'] as num?)?.toDouble(),
      cardShadow: (json['cardShadow'] as num?)?.toDouble(),
      hairlineWidth: (json['hairlineWidth'] as num?)?.toDouble(),
    );
  }
}

@immutable
class TokenMotion {
  const TokenMotion({
    this.revealDurationMs,
    this.staggerMs,
    this.hoverScale,
    this.carouselIntervalMs,
  });

  final int? revealDurationMs;
  final int? staggerMs;
  final double? hoverScale;
  final int? carouselIntervalMs;

  bool get isAllDefault =>
      revealDurationMs == null &&
      staggerMs == null &&
      hoverScale == null &&
      carouselIntervalMs == null;

  TokenMotion copyWith({
    int? revealDurationMs,
    int? staggerMs,
    double? hoverScale,
    int? carouselIntervalMs,
  }) => TokenMotion(
    revealDurationMs: revealDurationMs ?? this.revealDurationMs,
    staggerMs: staggerMs ?? this.staggerMs,
    hoverScale: hoverScale ?? this.hoverScale,
    carouselIntervalMs: carouselIntervalMs ?? this.carouselIntervalMs,
  );

  Map<String, Object?> toJson() => {
    if (revealDurationMs != null) 'revealDurationMs': revealDurationMs,
    if (staggerMs != null) 'staggerMs': staggerMs,
    if (hoverScale != null) 'hoverScale': hoverScale,
    if (carouselIntervalMs != null) 'carouselIntervalMs': carouselIntervalMs,
  };

  factory TokenMotion.fromJson(Map<String, Object?>? json) {
    if (json == null) return const TokenMotion();
    return TokenMotion(
      revealDurationMs: (json['revealDurationMs'] as num?)?.toInt(),
      staggerMs: (json['staggerMs'] as num?)?.toInt(),
      hoverScale: (json['hoverScale'] as num?)?.toDouble(),
      carouselIntervalMs: (json['carouselIntervalMs'] as num?)?.toInt(),
    );
  }
}

/// Complete CMS-driven token document with nullable overrides so unconfigured
/// properties resolve dynamically from [design_tokens.dart] (`R10`).
@immutable
class HomeThemeTokens {
  const HomeThemeTokens({
    this.presetId = '',
    this.palette = const TokenPalette(),
    this.type = const TokenTypography(),
    this.space = const TokenSpacing(),
    this.shape = const TokenShape(),
    this.motion = const TokenMotion(),
  });

  final String presetId;
  final TokenPalette palette;
  final TokenTypography type;
  final TokenSpacing space;
  final TokenShape shape;
  final TokenMotion motion;

  bool get isUsingDefault =>
      presetId.isEmpty &&
      palette.isAllDefault &&
      type.isAllDefault &&
      space.isAllDefault &&
      shape.isAllDefault &&
      motion.isAllDefault;

  HomeThemeTokens copyWith({
    String? presetId,
    TokenPalette? palette,
    TokenTypography? type,
    TokenSpacing? space,
    TokenShape? shape,
    TokenMotion? motion,
  }) => HomeThemeTokens(
    presetId: presetId ?? this.presetId,
    palette: palette ?? this.palette,
    type: type ?? this.type,
    space: space ?? this.space,
    shape: shape ?? this.shape,
    motion: motion ?? this.motion,
  );

  Map<String, Object?> toJson() => {
    if (presetId.isNotEmpty) 'presetId': presetId,
    'palette': palette.toJson(),
    'type': type.toJson(),
    'space': space.toJson(),
    'shape': shape.toJson(),
    'motion': motion.toJson(),
  };

  factory HomeThemeTokens.fromJson(Map<String, Object?>? json) {
    if (json == null) return const HomeThemeTokens();
    Map<String, Object?>? sub(String key) {
      final raw = json[key];
      return raw is Map ? Map<String, Object?>.from(raw) : null;
    }

    return HomeThemeTokens(
      presetId: json['presetId'] as String? ?? '',
      palette: TokenPalette.fromJson(sub('palette')),
      type: TokenTypography.fromJson(sub('type')),
      space: TokenSpacing.fromJson(sub('space')),
      shape: TokenShape.fromJson(sub('shape')),
      motion: TokenMotion.fromJson(sub('motion')),
    );
  }
}

@immutable
class HomeBannerThemeColors {
  const HomeBannerThemeColors({
    required this.colors,
    required this.textColor,
    required this.buttonBg,
    required this.buttonFg,
    required this.isDark,
  });

  final List<Color> colors;
  final Color textColor;
  final Color buttonBg;
  final Color buttonFg;
  final bool isDark;
}

/// Concrete resolved token snapshot (`sectionOverride -> storeTokens -> AppPalette`).
@immutable
class ResolvedHomeTokens {
  const ResolvedHomeTokens({
    required this.ground,
    required this.surface,
    required this.band,
    required this.accent,
    required this.accentSoft,
    required this.ink,
    required this.inkMuted,
    required this.hairline,
    required this.displayFont,
    required this.bodyFont,
    required this.eyebrowTracking,
    required this.headingScale,
    required this.bodyScale,
    required this.sectionPadY,
    required this.sectionPadX,
    required this.gutter,
    required this.maxContentWidth,
    required this.stackGap,
    required this.itemGap,
    required this.sectionGap,
    required this.groupGap,
    required this.radiusSm,
    required this.radiusMd,
    required this.radiusLg,
    required this.cardShadow,
    required this.hairlineWidth,
    required this.revealDurationMs,
    required this.staggerMs,
    required this.hoverScale,
    required this.carouselIntervalMs,
  });

  final Color ground;
  final Color surface;
  final Color band;
  final Color accent;
  final Color accentSoft;
  final Color ink;
  final Color inkMuted;
  final Color hairline;

  final String displayFont;
  final String bodyFont;
  final double eyebrowTracking;
  final double headingScale;
  final double bodyScale;

  final double sectionPadY;
  final double sectionPadX;
  final double gutter;
  final double maxContentWidth;
  final double stackGap;
  final double itemGap;
  final double sectionGap;
  final double groupGap;

  final double radiusSm;
  final double radiusMd;
  final double radiusLg;
  final double cardShadow;
  final double hairlineWidth;

  final int revealDurationMs;
  final int staggerMs;
  final double hoverScale;
  final int carouselIntervalMs;

  static ResolvedHomeTokens resolve(
    HomeThemeTokens? storeTokens, {
    HomeThemeTokens? sectionOverride,
  }) {
    final g = storeTokens ?? const HomeThemeTokens();
    final s = sectionOverride;
    final ground =
        s?.palette.ground ?? g.palette.ground ?? AppPalette.background;
    final surface =
        s?.palette.surface ?? g.palette.surface ?? AppPalette.surface;
    final band = s?.palette.band ?? g.palette.band ?? AppPalette.warm;
    final accent = s?.palette.accent ?? g.palette.accent ?? AppPalette.gold;
    final accentSoft =
        s?.palette.accentSoft ?? g.palette.accentSoft ?? AppPalette.goldLight;
    final ink = s?.palette.ink ?? g.palette.ink ?? AppPalette.ink;
    final inkMuted =
        s?.palette.inkMuted ?? g.palette.inkMuted ?? AppPalette.textMuted;
    final hairline =
        s?.palette.hairline ?? g.palette.hairline ?? AppPalette.hairline;

    return ResolvedHomeTokens(
      ground: ground,
      surface: surface,
      band: band,
      accent: accent,
      accentSoft: accentSoft,
      ink: ink,
      inkMuted: inkMuted,
      hairline: hairline,
      displayFont: s?.type.displayFont ?? g.type.displayFont ?? AppFonts.heading,
      bodyFont: s?.type.bodyFont ?? g.type.bodyFont ?? AppFonts.body,
      eyebrowTracking: s?.type.eyebrowTracking ?? g.type.eyebrowTracking ?? 1.4,
      headingScale: (s?.type.headingScale ?? g.type.headingScale ?? 1.0)
          .clamp(0.8, 1.5),
      bodyScale: (s?.type.bodyScale ?? g.type.bodyScale ?? 1.0).clamp(0.85, 1.3),
      sectionPadY: s?.space.sectionPadY ?? g.space.sectionPadY ?? 64.0,
      sectionPadX:
          s?.space.sectionPadX ?? g.space.sectionPadX ?? AppSpacing.screenH,
      gutter: s?.space.gutter ?? g.space.gutter ?? AppSpacing.lg,
      maxContentWidth:
          s?.space.maxContentWidth ?? g.space.maxContentWidth ?? 1360.0,
      stackGap: s?.space.stackGap ?? g.space.stackGap ?? AppSpacing.md,
      itemGap: s?.space.itemGap ?? g.space.itemGap ?? 14.0,
      sectionGap: s?.space.sectionGap ?? g.space.sectionGap ?? 44.0,
      groupGap: s?.space.groupGap ?? g.space.groupGap ?? 88.0,
      radiusSm: s?.shape.radiusSm ?? g.shape.radiusSm ?? AppRadius.sm,
      radiusMd: s?.shape.radiusMd ?? g.shape.radiusMd ?? AppRadius.md,
      radiusLg: s?.shape.radiusLg ?? g.shape.radiusLg ?? AppRadius.lg,
      cardShadow: s?.shape.cardShadow ?? g.shape.cardShadow ?? 1.0,
      hairlineWidth: s?.shape.hairlineWidth ?? g.shape.hairlineWidth ?? 1.0,
      revealDurationMs:
          s?.motion.revealDurationMs ?? g.motion.revealDurationMs ?? 380,
      staggerMs: s?.motion.staggerMs ?? g.motion.staggerMs ?? 50,
      hoverScale: (s?.motion.hoverScale ?? g.motion.hoverScale ?? 1.03)
          .clamp(1.0, 1.08),
      carouselIntervalMs:
          s?.motion.carouselIntervalMs ?? g.motion.carouselIntervalMs ?? 5000,
    );
  }

  /// Narrative Act index (`1..5`) for hierarchical vertical spacing (`P1`, `P2`).
  static int actForSection(String id) => switch (id) {
    'hero' => 1,
    'categories' || 'collections' || 'occasion' || 'gifts' => 2,
    'newArrivals' ||
    'bestsellers' ||
    'trending' ||
    'metal' ||
    'price' ||
    'deals' => 3,
    'bridal' || 'completeLook' || 'details' || 'services' || 'about' || 'express' => 4,
    'recentlyViewed' || 'social' || 'footer' => 5,
    _ => 4,
  };

  /// Three-tier vertical rhythm (`P1`): tight inside same group, airy between Acts.
  double gapBetween(String? prevSectionId, String nextSectionId, {required bool isMobile}) {
    if (prevSectionId == null) return 0;
    final prevAct = actForSection(prevSectionId);
    final nextAct = actForSection(nextSectionId);
    final factor = isMobile ? 0.65 : 1.0;
    if (prevAct != nextAct) return (groupGap * factor).roundToDouble();
    return (sectionGap * factor).roundToDouble();
  }

  TextStyle displayStyle({
    double size = 26,
    FontWeight weight = FontWeight.w700,
    Color? color,
    double? height,
  }) => TextStyle(
    fontFamily: displayFont,
    fontSize: size * headingScale,
    fontWeight: weight,
    color: color ?? ink,
    height: height,
  );

  TextStyle bodyStyle({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
  }) => TextStyle(
    fontFamily: bodyFont,
    fontSize: size * bodyScale,
    fontWeight: weight,
    color: color ?? ink,
    height: height,
  );

  TextStyle eyebrowStyle({Color? color, double size = 11}) => TextStyle(
    fontFamily: bodyFont,
    fontSize: size * bodyScale,
    fontWeight: FontWeight.w700,
    letterSpacing: eyebrowTracking,
    color: color ?? AppPalette.goldDark,
  );

  List<List<Color>> editorialPalettes(String themeFormat) {
    final warmTint = Color.lerp(band, accentSoft, 0.35)!;
    final roseTint = AppPalette.copperTint;
    final mistTint = Color.lerp(surface, hairline, 0.45)!;
    return switch (themeFormat) {
      'rosePearl' => [
        [ground, roseTint],
        [surface, accentSoft],
        [band, warmTint],
        [surface, hairline],
      ],
      'emerald' => [
        [surface, AppPalette.success.withValues(alpha: 0.14)],
        [ground, accentSoft],
        [band, AppPalette.info.withValues(alpha: 0.12)],
        [surface, hairline],
      ],
      'sapphire' => [
        [surface, AppPalette.info.withValues(alpha: 0.14)],
        [ground, accentSoft],
        [band, mistTint],
        [surface, hairline],
      ],
      'maroon' => [
        [ground, AppPalette.copperTint],
        [surface, accentSoft],
        [band, AppPalette.error.withValues(alpha: 0.08)],
        [surface, hairline],
      ],
      'gold' => [
        [accentSoft, band],
        [ground, accentSoft],
        [surface, warmTint],
        [band, hairline],
      ],
      _ => [
        [ground, accentSoft],
        [band, warmTint],
        [surface, mistTint],
        [surface, hairline],
      ],
    };
  }

  HomeBannerThemeColors bannerPalette(
    String themeFormat, {
    required Color primaryColor,
  }) {
    switch (themeFormat) {
      case 'pearl':
      case 'default':
        return HomeBannerThemeColors(
          colors: [ground, accentSoft],
          textColor: ink,
          buttonBg: accent,
          buttonFg: AppPalette.surface,
          isDark: false,
        );
      case 'rosePearl':
        return HomeBannerThemeColors(
          colors: [ground, AppPalette.copperTint],
          textColor: ink,
          buttonBg: AppPalette.goldDark,
          buttonFg: AppPalette.surface,
          isDark: false,
        );
      case 'emerald':
        final darkEmerald = Color.lerp(AppPalette.ink, AppPalette.success, 0.35)!;
        return HomeBannerThemeColors(
          colors: [darkEmerald, AppPalette.success],
          textColor: AppPalette.surface,
          buttonBg: AppPalette.surface,
          buttonFg: darkEmerald,
          isDark: true,
        );
      case 'maroon':
        return HomeBannerThemeColors(
          colors: [primaryColor, AppPalette.ink],
          textColor: AppPalette.surface,
          buttonBg: accent,
          buttonFg: AppPalette.ink,
          isDark: true,
        );
      case 'sapphire':
        final deepSapphire = Color.lerp(AppPalette.ink, AppPalette.info, 0.5)!;
        return HomeBannerThemeColors(
          colors: [deepSapphire, AppPalette.info],
          textColor: AppPalette.surface,
          buttonBg: AppPalette.surface,
          buttonFg: deepSapphire,
          isDark: true,
        );
      case 'midnight':
        return HomeBannerThemeColors(
          colors: [AppPalette.drawerSurface, Color.lerp(AppPalette.drawerSurface, AppPalette.info, 0.35)!],
          textColor: AppPalette.surface,
          buttonBg: accentSoft,
          buttonFg: AppPalette.ink,
          isDark: true,
        );
      case 'gold':
        return HomeBannerThemeColors(
          colors: [AppPalette.goldDark, accent],
          textColor: AppPalette.surface,
          buttonBg: AppPalette.surface,
          buttonFg: AppPalette.ink,
          isDark: true,
        );
      case 'obsidian':
        return HomeBannerThemeColors(
          colors: [AppPalette.copperPressed, AppPalette.copperDark],
          textColor: AppPalette.surface,
          buttonBg: accent,
          buttonFg: AppPalette.ink,
          isDark: true,
        );
      default:
        return HomeBannerThemeColors(
          colors: [ground, accentSoft],
          textColor: ink,
          buttonBg: primaryColor,
          buttonFg: AppPalette.surface,
          isDark: false,
        );
    }
  }
}

/// Inherited theme token scope read cleanly by home widgets (`R3`).
class HomeThemeScope extends InheritedWidget {
  const HomeThemeScope({
    super.key,
    required this.tokens,
    required super.child,
  });

  final ResolvedHomeTokens tokens;

  static ResolvedHomeTokens of(BuildContext context, {HomeThemeTokens? override}) {
    final inherited =
        context.dependOnInheritedWidgetOfExactType<HomeThemeScope>()?.tokens;
    if (override != null) {
      return ResolvedHomeTokens.resolve(
        HomeThemeTokens(
          palette: TokenPalette(
            ground: inherited?.ground,
            surface: inherited?.surface,
            band: inherited?.band,
            accent: inherited?.accent,
            accentSoft: inherited?.accentSoft,
            ink: inherited?.ink,
            inkMuted: inherited?.inkMuted,
            hairline: inherited?.hairline,
          ),
        ),
        sectionOverride: override,
      );
    }
    return inherited ?? ResolvedHomeTokens.resolve(null);
  }

  @override
  bool updateShouldNotify(HomeThemeScope oldWidget) =>
      oldWidget.tokens != tokens;
}

/// Centralized fallback labels and demo routes used ONLY when [CommerceStore.seedDemoData]
/// is active or when resolving built-in legacy section headers without literal
/// copy embedded in rendering widgets (`R7`, `R10`).
class HomeSectionDefaults {
  const HomeSectionDefaults._();

  static const String shopNow = 'Shop Now';
  static const String viewAll = 'View All';
  static const String viewAllProducts = 'View All Products';
  static const String catalogueRoute = '/catalogue';

  static const Map<String, ({String heading, String title, String body, String cta, String route})>
  sections = {
    'express': (
      heading: 'EXPRESS DELIVERY',
      title: 'Shop Ready-Stock Express Items',
      body: 'Get your insured order dispatched within 24 hours.',
      cta: 'Explore Fast Dispatch',
      route: '/catalogue?sort=Newest',
    ),
    'newArrivals': (
      heading: 'New Arrivals',
      title: 'Latest Atelier Additions',
      body: 'Discover fresh arrivals added from our live catalogue.',
      cta: 'Explore',
      route: '/catalogue?sort=Newest',
    ),
    'trending': (
      heading: 'Trending Now',
      title: 'Most Coveted Pieces',
      body: '',
      cta: 'View All',
      route: '/catalogue?sort=Rating',
    ),
    'recentlyViewed': (
      heading: 'Recently Viewed',
      title: '',
      body: '',
      cta: 'View All',
      route: '/catalogue',
    ),
    'price': (
      heading: 'Jewellery at Your Budget',
      title: '',
      body: '',
      cta: 'View All',
      route: '/catalogue',
    ),
    'deals': (
      heading: 'Wholesale Offers',
      title: '',
      body: '',
      cta: 'Shop All Deals',
      route: '/catalogue?badge=deal',
    ),
    'categories': (
      heading: 'Shop by Category',
      title: '',
      body: '',
      cta: 'View All',
      route: '/catalogue',
    ),
    'metal': (
      heading: 'Shop by Metal',
      title: '',
      body: '',
      cta: '',
      route: '/catalogue',
    ),
    'collections': (
      heading: 'Our Trending Collections',
      title: '',
      body: '',
      cta: 'Shop Now',
      route: '/catalogue',
    ),
    'completeLook': (
      heading: 'Complete the Look',
      title: 'Curated pairings across rings, bangles & chains',
      body: '',
      cta: 'View Catalogue',
      route: '/catalogue',
    ),
    'bestsellers': (
      heading: 'Top Bestsellers',
      title: '',
      body: '',
      cta: 'View All',
      route: '/catalogue?sort=Rating',
    ),
    'occasion': (
      heading: 'Shop by Occasion',
      title: '',
      body: '',
      cta: '',
      route: '/catalogue',
    ),
    'bridal': (
      heading: 'BANDHAN',
      title: 'Bridal & Muhurat Couture',
      body: 'Heirloom bridal sets and ceremonial pieces handcrafted for grand celebrations.',
      cta: 'Explore Bridal Edit',
      route: '/realbrides',
    ),
    'gifts': (
      heading: 'For Everyone, For Every Style',
      title: '',
      body: '',
      cta: 'Shop Now',
      route: '/catalogue',
    ),
    'services': (
      heading: 'Concierge & Atelier Services',
      title: '',
      body: '',
      cta: '',
      route: '/catalogue',
    ),
    'social': (
      heading: 'In the spotlight',
      title: 'Tag us for a chance to be featured.',
      body: '',
      cta: '',
      route: '/catalogue',
    ),
    'about': (
      heading: 'Online Diamond Jewellery Store',
      title: '',
      body: 'Explore hallmarked gold, natural diamond & custom bridal jewellery.',
      cta: 'View Catalogue',
      route: '/catalogue',
    ),
  };

  static const List<({String label, String subtitle, String cta, String route, IconData icon})>
  trustPromises = [
    (label: 'Zero Making Fee', subtitle: 'On select stock', cta: 'View Deals', route: '/catalogue?badge=deal', icon: Icons.local_offer_outlined),
    (label: 'BIS 916 Certified', subtitle: 'HUID Hallmarked', cta: 'Explore', route: '/catalogue', icon: Icons.verified_outlined),
    (label: 'Zero Exchange Loss', subtitle: '100% Gold Value', cta: 'Read Policy', route: '/exchange', icon: Icons.swap_horiz_rounded),
    (label: 'Custom Orders', subtitle: 'Bespoke Kaarigari', cta: 'Request Now', route: '/custom-orders', icon: Icons.handyman_outlined),
    (label: 'Insured Logistics', subtitle: 'Doorstep Vault', cta: 'Track Orders', route: '/orders', icon: Icons.security_outlined),
  ];

  static const List<(String, String, IconData)> heroTrustBadges = [
    ('BIS Hallmarked', 'HUID traced purity', Icons.verified_outlined),
    ('Insured Dispatch', 'Sealed vault transit', Icons.local_shipping_outlined),
    ('Lifetime Buyback', 'Transparent gold exchange', Icons.workspace_premium_outlined),
  ];

  static const List<String> forHerCategories = [
    'Earrings',
    'Pendants',
    'Necklaces',
    'Rings',
  ];

  static const List<String> forHimCategories = [
    'Signet Ring',
    'Bangles & Bracelets',
    'Gold Coins & Bars',
    'Solitaire',
  ];

  static const List<(String, String)> metalDefaults = [
    ('Yellow Gold', 'yellow'),
    ('White Gold', 'white'),
    ('Rose Gold', 'rose'),
  ];

  static Color metalColor(String key, ResolvedHomeTokens tokens) => switch (key) {
    'yellow' => AppPalette.metalYellow,
    'white' => AppPalette.metalWhite,
    'rose' => AppPalette.metalRose,
    _ => tokens.accent,
  };

  static const List<({String title, String subtitle, String cta, String route, IconData icon})>
  serviceCards = [
    (
      title: 'Bespoke Orders',
      subtitle: 'Commission custom weights, stones & hallmark purity directly with master kaarigars.',
      cta: 'Start Custom Order',
      route: '/custom-orders',
      icon: Icons.design_services_outlined,
    ),
    (
      title: '100% Gold Exchange',
      subtitle: 'Transparent live bullion melting rates and zero-deduction upgrade credit.',
      cta: 'View Exchange Policy',
      route: '/exchange',
      icon: Icons.currency_exchange_rounded,
    ),
    (
      title: 'Book Private Viewing',
      subtitle: 'Inspect bridal trousseaus and high-value solitaires over video or in-showroom.',
      cta: 'Schedule Visit',
      route: '/try-at-home',
      icon: Icons.calendar_today_outlined,
    ),
  ];

  static const List<(String, String)> aboutLinks = [
    ('Diamond Pendants', '/diamond-pendant'),
    ('Diamond Rings', '/diamond-ring'),
    ('Diamond Necklaces', '/diamond-necklace'),
    ('Diamond Earrings', '/diamond-earrings'),
    ('Diamond Bracelets', '/diamond-bracelet'),
  ];
}
