import 'package:flutter/material.dart';

import 'home_tokens.dart';

@immutable
class HomeThemePreset {
  const HomeThemePreset({
    required this.id,
    required this.name,
    required this.tagline,
    required this.tokens,
    this.sectionBackgroundCycle = const ['ground', 'band'],
  });

  final String id;
  final String name;
  final String tagline;
  final HomeThemeTokens tokens;
  final List<String> sectionBackgroundCycle;
}

/// Curated editorial presets (`Phase 6`) — applying a preset fills editable
/// [HomeThemeTokens] cleanly without locking or overwriting owner copy/media.
const List<HomeThemePreset> kHomeThemePresets = [
  HomeThemePreset(
    id: 'ivory_editorial',
    name: 'Ivory Atelier',
    tagline: 'Warm champagne ivory, charcoal serif typography & airy luxury margins.',
    tokens: HomeThemeTokens(
      presetId: 'ivory_editorial',
      palette: TokenPalette(
        ground: Color(0xFFFAF8F4),
        surface: Color(0xFFFFFFFF),
        band: Color(0xFFF5F1EA),
        accent: Color(0xFFB18A45),
        accentSoft: Color(0xFFF2E8D5),
        ink: Color(0xFF1C1B19),
        inkMuted: Color(0xFF6B6B6B),
        hairline: Color(0xFFEAE3DB),
      ),
      type: TokenTypography(
        displayFont: 'PlayfairDisplay',
        bodyFont: 'Inter',
        eyebrowTracking: 1.8,
        headingScale: 1.05,
        bodyScale: 1.0,
      ),
      space: TokenSpacing(
        sectionPadY: 64,
        sectionPadX: 24,
        gutter: 24,
        maxContentWidth: 1360,
        stackGap: 16,
      ),
      shape: TokenShape(
        radiusSm: 8,
        radiusMd: 14,
        radiusLg: 20,
        cardShadow: 1.0,
        hairlineWidth: 1.0,
      ),
      motion: TokenMotion(
        revealDurationMs: 420,
        staggerMs: 55,
        hoverScale: 1.03,
        carouselIntervalMs: 5500,
      ),
    ),
    sectionBackgroundCycle: ['ground', 'band', 'transparent'],
  ),
  HomeThemePreset(
    id: 'royal_bridal_maroon',
    name: 'Royal Bridal Maroon',
    tagline: 'Cream grounds with heirloom maroon accent bands & antique gold trims.',
    tokens: HomeThemeTokens(
      presetId: 'royal_bridal_maroon',
      palette: TokenPalette(
        ground: Color(0xFFFBF7F2),
        surface: Color(0xFFFFFFFF),
        band: Color(0xFFF4EAE6),
        accent: Color(0xFF5D1322),
        accentSoft: Color(0xFFF3E2C7),
        ink: Color(0xFF261216),
        inkMuted: Color(0xFF6E5358),
        hairline: Color(0xFFE5D2CA),
      ),
      type: TokenTypography(
        displayFont: 'PlayfairDisplay',
        bodyFont: 'Inter',
        eyebrowTracking: 2.0,
        headingScale: 1.08,
        bodyScale: 1.0,
      ),
      space: TokenSpacing(
        sectionPadY: 72,
        sectionPadX: 24,
        gutter: 24,
        maxContentWidth: 1360,
        stackGap: 16,
      ),
      shape: TokenShape(
        radiusSm: 10,
        radiusMd: 16,
        radiusLg: 22,
        cardShadow: 1.1,
        hairlineWidth: 1.0,
      ),
      motion: TokenMotion(
        revealDurationMs: 460,
        staggerMs: 60,
        hoverScale: 1.03,
        carouselIntervalMs: 6000,
      ),
    ),
    sectionBackgroundCycle: ['ground', 'band', 'accent', 'ground'],
  ),
  HomeThemePreset(
    id: 'emerald_silk_heritage',
    name: 'Emerald Silk Heritage',
    tagline: 'Alabaster canvas paired with deep emerald campaign bands & warm champagne.',
    tokens: HomeThemeTokens(
      presetId: 'emerald_silk_heritage',
      palette: TokenPalette(
        ground: Color(0xFFF8FAF8),
        surface: Color(0xFFFFFFFF),
        band: Color(0xFFEDF3EE),
        accent: Color(0xFF134436),
        accentSoft: Color(0xFFEBDDC0),
        ink: Color(0xFF12231D),
        inkMuted: Color(0xFF566B63),
        hairline: Color(0xFFD5E2DA),
      ),
      type: TokenTypography(
        displayFont: 'PlayfairDisplay',
        bodyFont: 'Inter',
        eyebrowTracking: 1.6,
        headingScale: 1.04,
        bodyScale: 1.0,
      ),
      space: TokenSpacing(
        sectionPadY: 68,
        sectionPadX: 24,
        gutter: 24,
        maxContentWidth: 1360,
        stackGap: 16,
      ),
      shape: TokenShape(
        radiusSm: 8,
        radiusMd: 14,
        radiusLg: 18,
        cardShadow: 1.0,
        hairlineWidth: 1.0,
      ),
      motion: TokenMotion(
        revealDurationMs: 400,
        staggerMs: 50,
        hoverScale: 1.03,
        carouselIntervalMs: 5500,
      ),
    ),
    sectionBackgroundCycle: ['ground', 'band', 'accent', 'transparent'],
  ),
  HomeThemePreset(
    id: 'midnight_solitaire',
    name: 'Midnight Solitaire',
    tagline: 'Crisp studio white, midnight navy feature ribbons & platinum-silver highlights.',
    tokens: HomeThemeTokens(
      presetId: 'midnight_solitaire',
      palette: TokenPalette(
        ground: Color(0xFFF9FAFC),
        surface: Color(0xFFFFFFFF),
        band: Color(0xFFEEF1F6),
        accent: Color(0xFF14213D),
        accentSoft: Color(0xFFE1E6EF),
        ink: Color(0xFF111827),
        inkMuted: Color(0xFF5B6475),
        hairline: Color(0xFFD8DEE9),
      ),
      type: TokenTypography(
        displayFont: 'PlayfairDisplay',
        bodyFont: 'Inter',
        eyebrowTracking: 2.0,
        headingScale: 1.02,
        bodyScale: 1.0,
      ),
      space: TokenSpacing(
        sectionPadY: 64,
        sectionPadX: 24,
        gutter: 24,
        maxContentWidth: 1360,
        stackGap: 14,
      ),
      shape: TokenShape(
        radiusSm: 6,
        radiusMd: 12,
        radiusLg: 16,
        cardShadow: 0.9,
        hairlineWidth: 1.0,
      ),
      motion: TokenMotion(
        revealDurationMs: 360,
        staggerMs: 45,
        hoverScale: 1.025,
        carouselIntervalMs: 5000,
      ),
    ),
    sectionBackgroundCycle: ['ground', 'band', 'accent'],
  ),
];

HomeThemePreset? findHomeThemePreset(String id) {
  for (final p in kHomeThemePresets) {
    if (p.id == id) return p;
  }
  return null;
}
