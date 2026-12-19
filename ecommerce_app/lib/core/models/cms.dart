import 'package:flutter/material.dart';

import '../../constants/api_constants.dart';
import '../../features/home/home_tokens.dart';

/// Named layout template vocabulary (`R1`).
const List<({String id, String label, String description, IconData icon})>
kHomeTemplateCatalog = [
  (
    id: 'full_bleed_hero',
    label: 'Full-Bleed Hero',
    description: 'Edge-to-edge campaign frame, directional scrim, serif copy & CTA.',
    icon: Icons.panorama_outlined,
  ),
  (
    id: 'editorial_split',
    label: 'Editorial Split',
    description: '55/45 photography & storytelling copy block with alternating orientation.',
    icon: Icons.view_sidebar_outlined,
  ),
  (
    id: 'bento_asymmetric',
    label: 'Bento Asymmetric',
    description: 'Weighted 2/3 showcase tile beside stacked 1/3 accent tiles.',
    icon: Icons.dashboard_customize_outlined,
  ),
  (
    id: 'mosaic_staggered',
    label: 'Mosaic Staggered',
    description: 'Interlocking multi-span editorial gallery sharing crisp uniform gutters.',
    icon: Icons.auto_awesome_mosaic_outlined,
  ),
  (
    id: 'lookbook_story',
    label: 'Lookbook Story',
    description: 'Tall numbered portrait frames with smooth horizontal browsing.',
    icon: Icons.auto_stories_outlined,
  ),
  (
    id: 'category_circles',
    label: 'Category Circles',
    description: 'Soft-shadow circular crops with balanced editorial captions.',
    icon: Icons.blur_circular_outlined,
  ),
  (
    id: 'product_rail',
    label: 'Product Rail',
    description: 'Horizontal jewellery product scroller using resolved live catalogue.',
    icon: Icons.view_carousel_outlined,
  ),
  (
    id: 'product_grid',
    label: 'Product Grid',
    description: 'Responsive uniform product columns locked to one aspect ratio.',
    icon: Icons.grid_view_outlined,
  ),
  (
    id: 'campaign_band',
    label: 'Campaign Band',
    description: 'Full-width accent band framing an inset editorial showcase.',
    icon: Icons.campaign_outlined,
  ),
  (
    id: 'trio_showcase',
    label: 'Trio Showcase',
    description: 'Three balanced vertical feature tiles with eyebrow, title & CTA.',
    icon: Icons.view_column_outlined,
  ),
  (
    id: 'split_gallery',
    label: 'Split Gallery',
    description: '2-up twin photography gallery anchored by a shared caption.',
    icon: Icons.compare_outlined,
  ),
  (
    id: 'collage_hero',
    label: 'Collage Hero',
    description: 'Triptych composition pairing a lead hero with two detail frames.',
    icon: Icons.collections_outlined,
  ),
];

/// Valid locked aspect ratio presets enforced within a section (`R2`).
const List<({String id, String label, double? ratio})>
kHomeAspectRatioPresets = [
  (id: 'free', label: 'Flexible', ratio: null),
  (id: '16:5', label: 'Hero 16:5', ratio: 16 / 5),
  (id: '16:9', label: 'Cinema 16:9', ratio: 16 / 9),
  (id: '4:5', label: 'Portrait 4:5', ratio: 4 / 5),
  (id: '3:4', label: 'Editorial 3:4', ratio: 3 / 4),
  (id: '1:1', label: 'Square 1:1', ratio: 1.0),
];

double? aspectRatioValueFor(String? preset) => switch (preset) {
  '16:5' => 16 / 5,
  '16:9' => 16 / 9,
  '4:5' => 4 / 5,
  '3:4' => 3 / 4,
  '1:1' => 1.0,
  _ => null,
};

/// Single image asset placement with optional server-generated variants and
/// art-direction focal point (`0..1` normalized coordinates) (`R2`, `R6`).
@immutable
class MediaPlacement {
  const MediaPlacement({
    this.mediaId = '',
    this.url = '',
    this.thumbUrl = '',
    this.mediumUrl = '',
    this.largeUrl = '',
    this.width = 0,
    this.height = 0,
    this.focalX = 0.5,
    this.focalY = 0.5,
    this.alt = '',
  });

  final String mediaId;
  final String url;
  final String thumbUrl;
  final String mediumUrl;
  final String largeUrl;
  final int width;
  final int height;
  final double focalX;
  final double focalY;
  final String alt;

  bool get hasUrl => url.trim().isNotEmpty;

  Alignment get alignment =>
      Alignment((focalX.clamp(0.0, 1.0) * 2.0) - 1.0, (focalY.clamp(0.0, 1.0) * 2.0) - 1.0);

  String urlForWidth(double logicalWidth) {
    if (logicalWidth <= 320 && thumbUrl.trim().isNotEmpty) return thumbUrl;
    if (logicalWidth <= 900 && mediumUrl.trim().isNotEmpty) return mediumUrl;
    if (logicalWidth > 900 && largeUrl.trim().isNotEmpty) return largeUrl;
    return url;
  }

  MediaPlacement copyWith({
    String? mediaId,
    String? url,
    String? thumbUrl,
    String? mediumUrl,
    String? largeUrl,
    int? width,
    int? height,
    double? focalX,
    double? focalY,
    String? alt,
  }) => MediaPlacement(
    mediaId: mediaId ?? this.mediaId,
    url: url ?? this.url,
    thumbUrl: thumbUrl ?? this.thumbUrl,
    mediumUrl: mediumUrl ?? this.mediumUrl,
    largeUrl: largeUrl ?? this.largeUrl,
    width: width ?? this.width,
    height: height ?? this.height,
    focalX: (focalX ?? this.focalX).clamp(0.0, 1.0).toDouble(),
    focalY: (focalY ?? this.focalY).clamp(0.0, 1.0).toDouble(),
    alt: alt ?? this.alt,
  );

  Map<String, Object?> toJson() => {
    if (mediaId.isNotEmpty) 'mediaId': mediaId,
    if (url.isNotEmpty) 'url': url,
    if (thumbUrl.isNotEmpty) 'thumbUrl': thumbUrl,
    if (mediumUrl.isNotEmpty) 'mediumUrl': mediumUrl,
    if (largeUrl.isNotEmpty) 'largeUrl': largeUrl,
    if (width > 0) 'width': width,
    if (height > 0) 'height': height,
    if (focalX != 0.5) 'focalX': focalX,
    if (focalY != 0.5) 'focalY': focalY,
    if (alt.isNotEmpty) 'alt': alt,
  };

  factory MediaPlacement.fromJson(Object? raw) {
    if (raw is String) {
      return MediaPlacement(url: ApiConstants.resolveMediaUrl(raw));
    }
    if (raw is! Map) return const MediaPlacement();
    final json = Map<String, Object?>.from(raw);
    return MediaPlacement(
      mediaId: json['mediaId'] as String? ?? '',
      url: ApiConstants.resolveMediaUrl(json['url'] as String? ?? ''),
      thumbUrl: ApiConstants.resolveMediaUrl(json['thumbUrl'] as String? ?? ''),
      mediumUrl: ApiConstants.resolveMediaUrl(
        json['mediumUrl'] as String? ?? '',
      ),
      largeUrl: ApiConstants.resolveMediaUrl(json['largeUrl'] as String? ?? ''),
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      focalX: ((json['focalX'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0),
      focalY: ((json['focalY'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0),
      alt: json['alt'] as String? ?? '',
    );
  }
}

/// Breakpoint art-direction pair (`desktop` + optional `mobile` override) (`R2`).
@immutable
class BreakpointMediaPair {
  const BreakpointMediaPair({
    this.desktop = const MediaPlacement(),
    this.mobile,
  });

  final MediaPlacement desktop;
  final MediaPlacement? mobile;

  bool get isEmpty => !desktop.hasUrl && !(mobile?.hasUrl ?? false);

  MediaPlacement resolve({
    required bool isMobile,
    String fallbackUrl = '',
  }) {
    if (isMobile && mobile != null && mobile!.hasUrl) return mobile!;
    if (desktop.hasUrl) return desktop;
    if (mobile != null && mobile!.hasUrl) return mobile!;
    return MediaPlacement(url: fallbackUrl);
  }

  BreakpointMediaPair copyWith({
    MediaPlacement? desktop,
    MediaPlacement? mobile,
    bool clearMobile = false,
  }) => BreakpointMediaPair(
    desktop: desktop ?? this.desktop,
    mobile: clearMobile ? null : (mobile ?? this.mobile),
  );

  Map<String, Object?> toJson() => {
    if (desktop.hasUrl || desktop.focalX != 0.5 || desktop.focalY != 0.5)
      'desktop': desktop.toJson(),
    if (mobile != null && mobile!.hasUrl) 'mobile': mobile!.toJson(),
  };

  factory BreakpointMediaPair.fromJson(Map<String, Object?>? json) {
    if (json == null) return const BreakpointMediaPair();
    final mob = json['mobile'];
    return BreakpointMediaPair(
      desktop: MediaPlacement.fromJson(json['desktop']),
      mobile: mob != null ? MediaPlacement.fromJson(mob) : null,
    );
  }
}

/// Shared generic property bag exposed by every Home Builder layout template (`R1`).
@immutable
class HomeLayoutSpec {
  const HomeLayoutSpec({
    this.spanWeights = const [],
    this.aspectRatio = 'free',
    this.gapPx,
    this.radiusPx,
    this.textPosition = 'overlay',
    this.textAlign = 'left',
    this.scrimStrength = 45,
    this.scrimDirection = 'bottom',
    this.focalPointX = 0.5,
    this.focalPointY = 0.5,
    this.showCta = true,
    this.showBadge = true,
    this.kenBurns = false,
    this.smartCrop = true,
  });

  final List<double> spanWeights;
  final String aspectRatio;
  final double? gapPx;
  final double? radiusPx;
  final String textPosition; // overlay | below | side
  final String textAlign; // left | center | right
  final int scrimStrength; // 0..100
  final String scrimDirection; // bottom | top | left | radial
  final double focalPointX;
  final double focalPointY;
  final bool showCta;
  final bool showBadge;
  final bool kenBurns;
  final bool smartCrop;

  Alignment get focalAlignment => Alignment(
    (focalPointX.clamp(0.0, 1.0) * 2.0) - 1.0,
    (focalPointY.clamp(0.0, 1.0) * 2.0) - 1.0,
  );

  HomeLayoutSpec copyWith({
    List<double>? spanWeights,
    String? aspectRatio,
    double? gapPx,
    double? radiusPx,
    String? textPosition,
    String? textAlign,
    int? scrimStrength,
    String? scrimDirection,
    double? focalPointX,
    double? focalPointY,
    bool? showCta,
    bool? showBadge,
    bool? kenBurns,
    bool? smartCrop,
  }) => HomeLayoutSpec(
    spanWeights: spanWeights ?? this.spanWeights,
    aspectRatio: aspectRatio ?? this.aspectRatio,
    gapPx: gapPx ?? this.gapPx,
    radiusPx: radiusPx ?? this.radiusPx,
    textPosition: textPosition ?? this.textPosition,
    textAlign: textAlign ?? this.textAlign,
    scrimStrength: (scrimStrength ?? this.scrimStrength).clamp(0, 100),
    scrimDirection: scrimDirection ?? this.scrimDirection,
    focalPointX: (focalPointX ?? this.focalPointX).clamp(0.0, 1.0).toDouble(),
    focalPointY: (focalPointY ?? this.focalPointY).clamp(0.0, 1.0).toDouble(),
    showCta: showCta ?? this.showCta,
    showBadge: showBadge ?? this.showBadge,
    kenBurns: kenBurns ?? this.kenBurns,
    smartCrop: smartCrop ?? this.smartCrop,
  );

  Map<String, Object?> toJson() => {
    if (spanWeights.isNotEmpty) 'spanWeights': spanWeights,
    if (aspectRatio != 'free') 'aspectRatio': aspectRatio,
    if (gapPx != null) 'gapPx': gapPx,
    if (radiusPx != null) 'radiusPx': radiusPx,
    if (textPosition != 'overlay') 'textPosition': textPosition,
    if (textAlign != 'left') 'textAlign': textAlign,
    if (scrimStrength != 45) 'scrimStrength': scrimStrength,
    if (scrimDirection != 'bottom') 'scrimDirection': scrimDirection,
    if (focalPointX != 0.5) 'focalPointX': focalPointX,
    if (focalPointY != 0.5) 'focalPointY': focalPointY,
    if (!showCta) 'showCta': showCta,
    if (!showBadge) 'showBadge': showBadge,
    if (kenBurns) 'kenBurns': kenBurns,
    if (!smartCrop) 'smartCrop': smartCrop,
  };

  factory HomeLayoutSpec.fromJson(Map<String, Object?>? json) {
    if (json == null) return const HomeLayoutSpec();
    return HomeLayoutSpec(
      spanWeights: (json['spanWeights'] as List? ?? const [])
          .whereType<num>()
          .map((n) => n.toDouble().clamp(0.5, 4.0))
          .toList(),
      aspectRatio: switch (json['aspectRatio'] as String?) {
        '16:5' || '16:9' || '4:5' || '3:4' || '1:1' || 'free' =>
          json['aspectRatio'] as String,
        _ => 'free',
      },
      gapPx: (json['gapPx'] as num?)?.toDouble(),
      radiusPx: (json['radiusPx'] as num?)?.toDouble(),
      textPosition: switch (json['textPosition'] as String?) {
        'below' || 'side' || 'overlay' => json['textPosition'] as String,
        _ => 'overlay',
      },
      textAlign: switch (json['textAlign'] as String?) {
        'center' || 'right' || 'left' => json['textAlign'] as String,
        _ => 'left',
      },
      scrimStrength: ((json['scrimStrength'] as num?)?.toInt() ?? 45).clamp(
        0,
        100,
      ),
      scrimDirection: switch (json['scrimDirection'] as String?) {
        'top' || 'left' || 'radial' || 'bottom' =>
          json['scrimDirection'] as String,
        _ => 'bottom',
      },
      focalPointX: ((json['focalPointX'] as num?)?.toDouble() ?? 0.5).clamp(
        0.0,
        1.0,
      ),
      focalPointY: ((json['focalPointY'] as num?)?.toDouble() ?? 0.5).clamp(
        0.0,
        1.0,
      ),
      showCta: json['showCta'] as bool? ?? true,
      showBadge: json['showBadge'] as bool? ?? true,
      kenBurns: json['kenBurns'] as bool? ?? false,
      smartCrop: json['smartCrop'] as bool? ?? true,
    );
  }
}

/// Owner-editable overlay on a static `NavMenu` (SPEC-18). Null fields mean
/// "keep the built-in value"; [visible] false hides the entry everywhere the
/// menu renders (header, drawer, search chips).
@immutable
class NavMenuState {
  const NavMenuState({this.label, this.iconCode, this.visible = true});

  final String? label;
  final int? iconCode;
  final bool visible;

  NavMenuState copyWith({String? label, int? iconCode, bool? visible}) =>
      NavMenuState(
        label: label ?? this.label,
        iconCode: iconCode ?? this.iconCode,
        visible: visible ?? this.visible,
      );

  Map<String, Object?> toJson() => {
    if (label != null) 'label': label,
    if (iconCode != null) 'iconCode': iconCode,
    'visible': visible,
  };

  factory NavMenuState.fromJson(Map<String, Object?> json) => NavMenuState(
    label: json['label'] as String?,
    iconCode: (json['iconCode'] as num?)?.toInt(),
    visible: json['visible'] as bool? ?? true,
  );
}

/// The owner icon-picker whitelist (SPEC-18). [navIconFor] resolves a stored
/// code point against this table so every [IconData] stays a compile-time
/// constant â€” release builds reject runtime `IconData(...)` construction
/// because the icon tree-shaker cannot see which glyphs it needs.
const List<IconData> navIconChoices = [
  Icons.diamond_outlined,
  Icons.diamond,
  Icons.auto_awesome_outlined,
  Icons.favorite_border,
  Icons.workspace_premium_outlined,
  Icons.grid_view,
  Icons.card_giftcard,
  Icons.local_fire_department_outlined,
  Icons.style_outlined,
  Icons.star_border,
];

/// The whitelisted icon for [code], or [fallback] when no patch is set or
/// the stored code is not in [navIconChoices] (older/foreign payload).
IconData navIconFor(int? code, IconData fallback) {
  if (code == null) return fallback;
  for (final icon in navIconChoices) {
    if (icon.codePoint == code) return icon;
  }
  return fallback;
}

/// Theme formats available for storefront hero banners and luxury sections.
enum BannerThemeFormat {
  pearl('Champagne Pearl Silk (Light)'),
  rosePearl('Rose Blush Pearl (Light)'),
  ivory('Soft Ivory Light'),
  gold('Champagne Gold Atelier'),
  emerald('Emerald Silk & Diamond'),
  maroon('Royal Maroon & Gold'),
  sapphire('Sapphire Teal & Pearl'),
  midnight('Midnight Indigo Velvet'),
  obsidian('Obsidian Luxury Dark');

  const BannerThemeFormat(this.label);
  final String label;

  static BannerThemeFormat fromName(String? value) =>
      BannerThemeFormat.values.firstWhere(
        (format) => format.name == value,
        orElse: () => BannerThemeFormat.pearl,
      );
}

/// Valid storefront frame shapes for single banners, hero slides, and
/// multi-image designer box slots.
const List<String> storefrontShapeValues = [
  'rectangle',
  'square',
  'circle',
  'arch',
  'pill',
  'pentagon',
];

String normalizeStorefrontShape(String? value) => switch (value) {
  'square' ||
  'circle' ||
  'arch' ||
  'pill' ||
  'pentagon' ||
  'rectangle' => value!,
  _ => 'rectangle',
};

/// Custom item / box slot entry attached to a Home Builder section (for
/// editorial cards, multi-shape image boxes, "For Her / For Him" cards,
/// announcement highlights, promise pills, or signature service cards).
@immutable
class HomeCustomItem {
  const HomeCustomItem({
    required this.label,
    this.subtitle = '',
    this.route = '/catalogue',
    this.imageUrl = '',
    this.group = '',
    this.badge = '',
    this.shape = 'rectangle',
    this.imageFit = 'cover',
    this.widthWeight = 1.0,
    this.heightPx = 0,
    this.cta = '',
    this.media,
  });

  final String label;
  final String subtitle;
  final String route;
  final String imageUrl;
  final String group;
  final String badge;
  final String shape;
  final String imageFit;
  final double widthWeight;
  final int heightPx;
  final String cta;
  final BreakpointMediaPair? media;

  MediaPlacement resolvedMedia({required bool isMobile}) =>
      (media ?? BreakpointMediaPair(desktop: MediaPlacement(url: imageUrl)))
          .resolve(isMobile: isMobile, fallbackUrl: imageUrl);

  HomeCustomItem copyWith({
    String? label,
    String? subtitle,
    String? route,
    String? imageUrl,
    String? group,
    String? badge,
    String? shape,
    String? imageFit,
    double? widthWeight,
    int? heightPx,
    String? cta,
    BreakpointMediaPair? media,
  }) => HomeCustomItem(
    label: label ?? this.label,
    subtitle: subtitle ?? this.subtitle,
    route: route ?? this.route,
    imageUrl: imageUrl ?? this.imageUrl,
    group: group ?? this.group,
    badge: badge ?? this.badge,
    shape: shape != null ? normalizeStorefrontShape(shape) : this.shape,
    imageFit: switch (imageFit) {
      'contain' || 'smart_crop' || 'cover' => imageFit!,
      _ => this.imageFit,
    },
    widthWeight: (widthWeight ?? this.widthWeight).clamp(0.5, 4.0).toDouble(),
    heightPx: (heightPx ?? this.heightPx).clamp(0, 1200).toInt(),
    cta: cta ?? this.cta,
    media: media ?? this.media,
  );

  Map<String, Object?> toJson() => {
    'label': label,
    'subtitle': subtitle,
    'route': route,
    'imageUrl': imageUrl,
    'group': group,
    'badge': badge,
    if (shape != 'rectangle') 'shape': shape,
    if (imageFit != 'cover') 'imageFit': imageFit,
    if (widthWeight != 1.0) 'widthWeight': widthWeight,
    if (heightPx > 0) 'heightPx': heightPx,
    if (cta.isNotEmpty) 'cta': cta,
    if (media != null && !media!.isEmpty) 'media': media!.toJson(),
  };

  factory HomeCustomItem.fromJson(Map<String, Object?> json) => HomeCustomItem(
    label: json['label'] as String? ?? '',
    subtitle: json['subtitle'] as String? ?? '',
    route: json['route'] as String? ?? '/catalogue',
    imageUrl: ApiConstants.resolveMediaUrl(json['imageUrl'] as String? ?? ''),
    group: json['group'] as String? ?? '',
    badge: json['badge'] as String? ?? '',
    shape: normalizeStorefrontShape(json['shape'] as String?),
    imageFit: switch (json['imageFit'] as String?) {
      'contain' || 'smart_crop' => json['imageFit'] as String,
      _ => 'cover',
    },
    widthWeight: ((json['widthWeight'] as num?)?.toDouble() ?? 1.0)
        .clamp(0.5, 4.0)
        .toDouble(),
    heightPx: ((json['heightPx'] as num?)?.toInt() ?? 0)
        .clamp(0, 1200)
        .toInt(),
    cta: json['cta'] as String? ?? '',
    media: json['media'] is Map
        ? BreakpointMediaPair.fromJson(
            Map<String, Object?>.from(json['media'] as Map),
          )
        : null,
  );
}

/// One hero-carousel slide, owner-editable in the Home Builder (SPEC-18).
/// Empty [imageUrl] falls back only to an explicitly linked collection or
/// product image; it never rotates unrelated catalogue photos into a banner.
@immutable
class HeroSlide {
  const HeroSlide({
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.location,
    this.productId = '',
    this.collectionId = '',
    this.imageUrl = '',
    this.imageShape = 'rectangle',
    this.imageFit = 'cover',
    this.themeFormat = 'emerald',
    this.maxWidth = 1920,
    this.desktopHeight = 360,
    this.mobileHeight = 280,
    this.enabled = true,
    this.media,
    this.aspectRatio = 'free',
    this.scrimStrength = 45,
    this.scrimDirection = 'bottom',
    this.kenBurns = false,
  });

  final String title;
  final String subtitle;
  final String cta;
  final String location;
  final String productId;
  final String collectionId;
  final String imageUrl;
  final String imageShape;
  final String imageFit;
  final String themeFormat;
  final int maxWidth;
  final int desktopHeight;
  final int mobileHeight;
  final bool enabled;
  final BreakpointMediaPair? media;
  final String aspectRatio;
  final int scrimStrength;
  final String scrimDirection;
  final bool kenBurns;

  MediaPlacement resolvedMedia({required bool isMobile}) =>
      (media ?? BreakpointMediaPair(desktop: MediaPlacement(url: imageUrl)))
          .resolve(isMobile: isMobile, fallbackUrl: imageUrl);

  HeroSlide copyWith({
    String? title,
    String? subtitle,
    String? cta,
    String? location,
    String? productId,
    String? collectionId,
    String? imageUrl,
    String? imageShape,
    String? imageFit,
    String? themeFormat,
    int? maxWidth,
    int? desktopHeight,
    int? mobileHeight,
    bool? enabled,
    BreakpointMediaPair? media,
    String? aspectRatio,
    int? scrimStrength,
    String? scrimDirection,
    bool? kenBurns,
  }) => HeroSlide(
    title: title ?? this.title,
    subtitle: subtitle ?? this.subtitle,
    cta: cta ?? this.cta,
    location: location ?? this.location,
    productId: productId ?? this.productId,
    collectionId: collectionId ?? this.collectionId,
    imageUrl: imageUrl ?? this.imageUrl,
    imageShape: imageShape ?? this.imageShape,
    imageFit: imageFit ?? this.imageFit,
    themeFormat: themeFormat ?? this.themeFormat,
    maxWidth: maxWidth ?? this.maxWidth,
    desktopHeight: desktopHeight ?? this.desktopHeight,
    mobileHeight: mobileHeight ?? this.mobileHeight,
    enabled: enabled ?? this.enabled,
    media: media ?? this.media,
    aspectRatio: aspectRatio ?? this.aspectRatio,
    scrimStrength: (scrimStrength ?? this.scrimStrength).clamp(0, 100),
    scrimDirection: scrimDirection ?? this.scrimDirection,
    kenBurns: kenBurns ?? this.kenBurns,
  );

  Map<String, Object?> toJson() => {
    'title': title,
    'subtitle': subtitle,
    'cta': cta,
    'location': location,
    'productId': productId,
    'collectionId': collectionId,
    'imageUrl': imageUrl,
    'imageShape': imageShape,
    'imageFit': imageFit,
    'themeFormat': themeFormat,
    'maxWidth': maxWidth,
    'desktopHeight': desktopHeight,
    'mobileHeight': mobileHeight,
    'enabled': enabled,
    if (media != null && !media!.isEmpty) 'media': media!.toJson(),
    if (aspectRatio != 'free') 'aspectRatio': aspectRatio,
    if (scrimStrength != 45) 'scrimStrength': scrimStrength,
    if (scrimDirection != 'bottom') 'scrimDirection': scrimDirection,
    if (kenBurns) 'kenBurns': kenBurns,
  };

  factory HeroSlide.fromJson(Map<String, Object?> json) => HeroSlide(
    title: json['title'] as String? ?? '',
    subtitle: json['subtitle'] as String? ?? '',
    cta: json['cta'] as String? ?? '',
    location: json['location'] as String? ?? '',
    productId: json['productId'] as String? ?? '',
    collectionId: json['collectionId'] as String? ?? '',
    imageUrl: ApiConstants.resolveMediaUrl(json['imageUrl'] as String? ?? ''),
    imageShape: normalizeStorefrontShape(json['imageShape'] as String?),
    imageFit: switch (json['imageFit'] as String?) {
      'contain' || 'smart_crop' => json['imageFit'] as String,
      _ => 'cover',
    },
    themeFormat: json['themeFormat'] as String? ?? 'maroon',
    maxWidth: (json['maxWidth'] as num?)?.toInt() ?? 1920,
    desktopHeight: (json['desktopHeight'] as num?)?.toInt() ?? 360,
    mobileHeight: (json['mobileHeight'] as num?)?.toInt() ?? 280,
    enabled: json['enabled'] as bool? ?? true,
    media: json['media'] is Map
        ? BreakpointMediaPair.fromJson(
            Map<String, Object?>.from(json['media'] as Map),
          )
        : null,
    aspectRatio: json['aspectRatio'] as String? ?? 'free',
    scrimStrength: ((json['scrimStrength'] as num?)?.toInt() ?? 45).clamp(
      0,
      100,
    ),
    scrimDirection: json['scrimDirection'] as String? ?? 'bottom',
    kenBurns: json['kenBurns'] as bool? ?? false,
  );
}

/// Owner configuration attached to one built-in storefront section.
///
/// `default` keeps the standard section, `banner` replaces it with a custom
/// promotion, and `products` shows only the selected catalogue products.
@immutable
class HomeSectionContent {
  const HomeSectionContent({
    required this.sectionId,
    this.sectionName = '',
    this.displayMode = 'default',
    this.title = '',
    this.body = '',
    this.productIds = const [],
    this.imageUrl = '',
    this.imageUrls = const [],
    this.imageShape = 'rectangle',
    this.imageFit = 'cover',
    this.themeFormat = 'default',
    this.imageWidth = 1200,
    this.imageHeight = 500,
    this.productFrameFormat = 'square',
    this.productFrameSize = 'standard',
    this.productFrameEffect = 'none',
    this.cta = '',
    this.route = '',
    this.customItems = const [],
    this.cardStyle = 'default',
    this.boxArrangement = 'equal_row',
    this.desktopColumns = 4,
    this.mobileColumns = 2,
    this.showPriceOnEditorial = true,
    this.templateId = '',
    this.layout = const HomeLayoutSpec(),
    this.media,
    this.background = 'transparent',
    this.padY,
    this.gutter,
    this.maxWidth,
    this.alignment = 'left',
    this.reveal = 'none',
    this.visibleOn = 'both',
    this.tokensOverride,
    this.eyebrow = '',
    this.headerAlign = '',
    this.hideWhenEmpty = true,
  });

  final String sectionId;
  final String sectionName;
  final String displayMode;
  final String title;
  final String body;
  final List<String> productIds;
  final String imageUrl;
  final List<String> imageUrls;
  final String imageShape;
  final String imageFit;
  final String themeFormat;
  final int imageWidth;
  final int imageHeight;
  final String productFrameFormat;
  final String productFrameSize;
  final String productFrameEffect;
  final String cta;
  final String route;
  final List<HomeCustomItem> customItems;
  final String cardStyle;
  final String boxArrangement;
  final int desktopColumns;
  final int mobileColumns;
  final bool showPriceOnEditorial;

  /// Explicit layout template key (`R1`). Empty preserves legacy section layout (`R10`).
  final String templateId;
  final HomeLayoutSpec layout;
  final BreakpointMediaPair? media;

  /// Section-level surface settings (`R4`).
  final String background; // transparent | ground | band | accent | image_blur
  final double? padY;
  final double? gutter;
  final double? maxWidth;
  final String alignment; // left | center | justify
  final String reveal; // none | fade_rise | fade_scale
  final String visibleOn; // both | desktop | mobile
  final HomeThemeTokens? tokensOverride;

  /// Tracked uppercase eyebrow label rendered above the heading (`P3`, `R10`).
  /// Empty renders nothing so owners stay in control.
  final String eyebrow;

  /// Heading alignment (`''` = auto unified left / centered editorial, `'left'`, `'center'`) (`P7`).
  final String headerAlign;

  /// Hides empty product rails / editorial blocks instead of showing bare headers (`P10`).
  final bool hideWhenEmpty;

  /// Every image this section should show, oldest single-image rows first.
  List<String> get allImageUrls {
    final multi = imageUrls.where((u) => u.trim().isNotEmpty).toList();
    final single = (media?.desktop.url.trim().isNotEmpty == true)
        ? media!.desktop.url.trim()
        : imageUrl.trim();
    if (single.isEmpty) return multi;
    return multi.contains(single) ? multi : [single, ...multi];
  }

  MediaPlacement resolvedPrimaryMedia({required bool isMobile}) =>
      (media ?? BreakpointMediaPair(desktop: MediaPlacement(url: imageUrl)))
          .resolve(isMobile: isMobile, fallbackUrl: allImageUrls.firstOrNull ?? '');

  bool isVisibleForDevice({required bool isMobile}) => switch (visibleOn) {
    'desktop' => !isMobile,
    'mobile' => isMobile,
    _ => true,
  };

  HomeSectionContent copyWith({
    String? sectionId,
    String? sectionName,
    String? displayMode,
    String? title,
    String? body,
    List<String>? productIds,
    String? imageUrl,
    List<String>? imageUrls,
    String? imageShape,
    String? imageFit,
    String? themeFormat,
    int? imageWidth,
    int? imageHeight,
    String? productFrameFormat,
    String? productFrameSize,
    String? productFrameEffect,
    String? cta,
    String? route,
    List<HomeCustomItem>? customItems,
    String? cardStyle,
    String? boxArrangement,
    int? desktopColumns,
    int? mobileColumns,
    bool? showPriceOnEditorial,
    String? templateId,
    HomeLayoutSpec? layout,
    BreakpointMediaPair? media,
    String? background,
    double? padY,
    double? gutter,
    double? maxWidth,
    String? alignment,
    String? reveal,
    String? visibleOn,
    HomeThemeTokens? tokensOverride,
    bool clearTokensOverride = false,
    String? eyebrow,
    String? headerAlign,
    bool? hideWhenEmpty,
  }) => HomeSectionContent(
    sectionId: sectionId ?? this.sectionId,
    sectionName: sectionName ?? this.sectionName,
    displayMode: displayMode ?? this.displayMode,
    title: title ?? this.title,
    body: body ?? this.body,
    productIds: productIds ?? this.productIds,
    imageUrl: imageUrl ?? this.imageUrl,
    imageUrls: imageUrls ?? this.imageUrls,
    imageShape: imageShape ?? this.imageShape,
    imageFit: imageFit ?? this.imageFit,
    themeFormat: themeFormat ?? this.themeFormat,
    imageWidth: imageWidth ?? this.imageWidth,
    imageHeight: imageHeight ?? this.imageHeight,
    productFrameFormat: productFrameFormat ?? this.productFrameFormat,
    productFrameSize: productFrameSize ?? this.productFrameSize,
    productFrameEffect: productFrameEffect ?? this.productFrameEffect,
    cta: cta ?? this.cta,
    route: route ?? this.route,
    customItems: customItems ?? this.customItems,
    cardStyle: cardStyle ?? this.cardStyle,
    boxArrangement: boxArrangement ?? this.boxArrangement,
    desktopColumns: desktopColumns ?? this.desktopColumns,
    mobileColumns: mobileColumns ?? this.mobileColumns,
    showPriceOnEditorial: showPriceOnEditorial ?? this.showPriceOnEditorial,
    templateId: templateId ?? this.templateId,
    layout: layout ?? this.layout,
    media: media ?? this.media,
    background: background ?? this.background,
    padY: padY ?? this.padY,
    gutter: gutter ?? this.gutter,
    maxWidth: maxWidth ?? this.maxWidth,
    alignment: alignment ?? this.alignment,
    reveal: reveal ?? this.reveal,
    visibleOn: visibleOn ?? this.visibleOn,
    tokensOverride: clearTokensOverride
        ? null
        : (tokensOverride ?? this.tokensOverride),
    eyebrow: eyebrow ?? this.eyebrow,
    headerAlign: headerAlign ?? this.headerAlign,
    hideWhenEmpty: hideWhenEmpty ?? this.hideWhenEmpty,
  );

  factory HomeSectionContent.fromJson(Map<String, Object?> json) {
    final imageShape = normalizeStorefrontShape(json['imageShape'] as String?);
    final cardStyle = switch (json['cardStyle'] as String?) {
      'editorial_trending' ||
      'product_detail' ||
      'box_collage' ||
      'default' => json['cardStyle'] as String,
      _ => 'default',
    };
    final boxArrangement = switch (json['boxArrangement'] as String?) {
      'equal_row' ||
      'square_bento_4' ||
      'square_bento_5' ||
      'staggered_collage' => json['boxArrangement'] as String,
      _ => 'equal_row',
    };
    final defaultWidth = imageShape == 'square' || imageShape == 'circle'
        ? 600
        : 1200;
    final defaultHeight = switch (imageShape) {
      'square' || 'circle' => 600,
      'pentagon' => 500,
      _ => 500,
    };
    final displayMode = switch (json['displayMode'] as String?) {
      'default' ||
      'banner' ||
      'promotion' ||
      'products' => json['displayMode'] as String,
      _ => 'default',
    };
    final productFrameSize = switch (json['productFrameSize'] as String?) {
      'compact' || 'standard' || 'large' => json['productFrameSize'] as String,
      _ => 'standard',
    };
    final productFrameEffect = switch (json['productFrameEffect'] as String?) {
      'none' || 'border' || 'shadow' => json['productFrameEffect'] as String,
      _ => 'none',
    };
    return HomeSectionContent(
      sectionId: json['sectionId'] as String? ?? '',
      sectionName: json['sectionName'] as String? ?? '',
      displayMode: displayMode,
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      productIds: (json['productIds'] as List? ?? const [])
          .map((value) => value.toString())
          .toList(),
      imageUrl: ApiConstants.resolveMediaUrl(json['imageUrl'] as String? ?? ''),
      imageUrls: (json['imageUrls'] as List? ?? const [])
          .map((value) => ApiConstants.resolveMediaUrl(value.toString()))
          .toList(),
      imageShape: imageShape,
      imageFit: switch (json['imageFit'] as String?) {
        'contain' || 'smart_crop' => json['imageFit'] as String,
        _ => 'cover',
      },
      themeFormat: json['themeFormat'] as String? ?? 'default',
      imageWidth: (json['imageWidth'] as num?)?.toInt() ?? defaultWidth,
      imageHeight: (json['imageHeight'] as num?)?.toInt() ?? defaultHeight,
      productFrameFormat: 'square',
      productFrameSize: productFrameSize,
      productFrameEffect: productFrameEffect,
      cta: json['cta'] as String? ?? '',
      route: json['route'] as String? ?? '',
      cardStyle: cardStyle,
      boxArrangement: boxArrangement,
      desktopColumns: ((json['desktopColumns'] as num?)?.toInt() ?? 4).clamp(
        1,
        5,
      ),
      mobileColumns: ((json['mobileColumns'] as num?)?.toInt() ?? 2).clamp(1, 2),
      showPriceOnEditorial: json['showPriceOnEditorial'] as bool? ?? true,
      templateId: json['templateId'] as String? ?? '',
      layout: json['layout'] is Map
          ? HomeLayoutSpec.fromJson(
              Map<String, Object?>.from(json['layout'] as Map),
            )
          : const HomeLayoutSpec(),
      media: json['media'] is Map
          ? BreakpointMediaPair.fromJson(
              Map<String, Object?>.from(json['media'] as Map),
            )
          : null,
      background: switch (json['background'] as String?) {
        'ground' || 'band' || 'accent' || 'image_blur' || 'transparent' =>
          json['background'] as String,
        _ => 'transparent',
      },
      padY: (json['padY'] as num?)?.toDouble(),
      gutter: (json['gutter'] as num?)?.toDouble(),
      maxWidth: (json['maxWidth'] as num?)?.toDouble(),
      alignment: switch (json['alignment'] as String?) {
        'center' || 'justify' || 'left' => json['alignment'] as String,
        _ => 'left',
      },
      reveal: switch (json['reveal'] as String?) {
        'fade_rise' || 'fade_scale' || 'none' => json['reveal'] as String,
        _ => 'none',
      },
      visibleOn: switch (json['visibleOn'] as String?) {
        'desktop' || 'mobile' || 'both' => json['visibleOn'] as String,
        _ => 'both',
      },
      tokensOverride: json['tokensOverride'] is Map
          ? HomeThemeTokens.fromJson(
              Map<String, Object?>.from(json['tokensOverride'] as Map),
            )
          : null,
      eyebrow: json['eyebrow'] as String? ?? '',
      headerAlign: switch (json['headerAlign'] as String?) {
        'left' || 'center' => json['headerAlign'] as String,
        _ => '',
      },
      hideWhenEmpty: json['hideWhenEmpty'] as bool? ?? true,
      customItems: (json['customItems'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => HomeCustomItem.fromJson(Map<String, Object?>.from(e)))
          .where(
            (item) =>
                item.label.trim().isNotEmpty ||
                item.imageUrl.trim().isNotEmpty ||
                (item.media != null && !item.media!.isEmpty),
          )
          .toList(),
    );
  }

  Map<String, Object?> toJson() => {
    'sectionId': sectionId,
    'sectionName': sectionName,
    'displayMode': displayMode,
    'title': title,
    'body': body,
    'productIds': productIds,
    'imageUrl': imageUrl,
    'imageUrls': imageUrls,
    'imageShape': imageShape,
    'imageFit': imageFit,
    'themeFormat': themeFormat,
    'imageWidth': imageWidth,
    'imageHeight': imageHeight,
    'productFrameFormat': productFrameFormat,
    'productFrameSize': productFrameSize,
    'productFrameEffect': productFrameEffect,
    'cta': cta,
    'route': route,
    if (cardStyle != 'default') 'cardStyle': cardStyle,
    if (boxArrangement != 'equal_row') 'boxArrangement': boxArrangement,
    if (desktopColumns != 4) 'desktopColumns': desktopColumns,
    if (mobileColumns != 2) 'mobileColumns': mobileColumns,
    if (!showPriceOnEditorial) 'showPriceOnEditorial': showPriceOnEditorial,
    if (templateId.isNotEmpty) 'templateId': templateId,
    if (layout.toJson().isNotEmpty) 'layout': layout.toJson(),
    if (media != null && !media!.isEmpty) 'media': media!.toJson(),
    if (background != 'transparent') 'background': background,
    if (padY != null) 'padY': padY,
    if (gutter != null) 'gutter': gutter,
    if (maxWidth != null) 'maxWidth': maxWidth,
    if (alignment != 'left') 'alignment': alignment,
    if (eyebrow.isNotEmpty) 'eyebrow': eyebrow,
    if (headerAlign.isNotEmpty) 'headerAlign': headerAlign,
    if (!hideWhenEmpty) 'hideWhenEmpty': hideWhenEmpty,
    if (reveal != 'none') 'reveal': reveal,
    if (visibleOn != 'both') 'visibleOn': visibleOn,
    if (tokensOverride != null && !tokensOverride!.isUsingDefault)
      'tokensOverride': tokensOverride!.toJson(),
    if (customItems.isNotEmpty)
      'customItems': [for (final item in customItems) item.toJson()],
  };
}

/// A curated collection tile (SPEC-18): name, the section route it opens,
/// an optional hero image and the assigned product ids.
@immutable
class ShopCollection {
  const ShopCollection({
    required this.id,
    required this.name,
    required this.route,
    this.imageUrl = '',
    this.productIds = const [],
    this.visible = true,
  });

  final String id;
  final String name;
  final String route;
  final String imageUrl;
  final List<String> productIds;
  final bool visible;

  ShopCollection copyWith({
    String? name,
    String? route,
    String? imageUrl,
    List<String>? productIds,
    bool? visible,
  }) => ShopCollection(
    id: id,
    name: name ?? this.name,
    route: route ?? this.route,
    imageUrl: imageUrl ?? this.imageUrl,
    productIds: productIds ?? this.productIds,
    visible: visible ?? this.visible,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'route': route,
    'imageUrl': imageUrl,
    'productIds': productIds,
    'visible': visible,
  };

  factory ShopCollection.fromJson(Map<String, Object?> json) => ShopCollection(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    route: json['route'] as String? ?? '',
    imageUrl: ApiConstants.resolveMediaUrl(json['imageUrl'] as String? ?? ''),
    productIds: (json['productIds'] as List? ?? const [])
        .map((e) => e as String)
        .toList(),
    visible: json['visible'] as bool? ?? true,
  );
}

/// A customer record for the owner's Customers screen (SPEC-18). Seeded rows
/// carry contact details; rows derived from orders are created on demand.
@immutable
class ShopCustomer {
  const ShopCustomer({
    required this.id,
    required this.name,
    this.phone = '',
    this.email = '',
    this.firmName = '',
    this.gstin = '',
    this.pan = '',
    this.tier = 'Tier 1 Wholesaler',
    this.creditLimit = 1000000,
    this.creditTerms = 'Net 15 Days',
    this.makingDiscountPercent = 0,
    this.status = 'Active',
    this.address = '',
    this.points = 0,
    required this.joinedAt,
  });

  final String id;
  final String name;
  final String phone;
  final String email;
  final String firmName;
  final String gstin;
  final String pan;
  final String tier;
  final int creditLimit;
  final String creditTerms;
  final double makingDiscountPercent;
  final String status;
  final String address;
  final int points;
  final DateTime joinedAt;

  ShopCustomer copyWith({
    String? name,
    String? phone,
    String? email,
    String? firmName,
    String? gstin,
    String? pan,
    String? tier,
    int? creditLimit,
    String? creditTerms,
    double? makingDiscountPercent,
    String? status,
    String? address,
    int? points,
  }) => ShopCustomer(
    id: id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    firmName: firmName ?? this.firmName,
    gstin: gstin ?? this.gstin,
    pan: pan ?? this.pan,
    tier: tier ?? this.tier,
    creditLimit: creditLimit ?? this.creditLimit,
    creditTerms: creditTerms ?? this.creditTerms,
    makingDiscountPercent: makingDiscountPercent ?? this.makingDiscountPercent,
    status: status ?? this.status,
    address: address ?? this.address,
    points: points ?? this.points,
    joinedAt: joinedAt,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'email': email,
    'firmName': firmName,
    'gstin': gstin,
    'pan': pan,
    'tier': tier,
    'creditLimit': creditLimit,
    'creditTerms': creditTerms,
    'makingDiscountPercent': makingDiscountPercent,
    'status': status,
    'address': address,
    'points': points,
    'joinedAt': joinedAt.toIso8601String(),
  };

  factory ShopCustomer.fromJson(Map<String, Object?> json) => ShopCustomer(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    email: json['email'] as String? ?? '',
    firmName: json['firmName'] as String? ?? '',
    gstin: json['gstin'] as String? ?? '',
    pan: json['pan'] as String? ?? '',
    tier: json['tier'] as String? ?? 'Tier 1 Wholesaler',
    creditLimit: (json['creditLimit'] as num?)?.toInt() ?? 1000000,
    creditTerms: json['creditTerms'] as String? ?? 'Net 15 Days',
    makingDiscountPercent:
        (json['makingDiscountPercent'] as num?)?.toDouble() ?? 0,
    status: json['status'] as String? ?? 'Active',
    address: json['address'] as String? ?? '',
    points: (json['points'] as num?)?.toInt() ?? 0,
    joinedAt:
        DateTime.tryParse(json['joinedAt'] as String? ?? '') ?? DateTime(2026),
  );
}

/// One loyalty-point adjustment, shown in the customer's ledger (SPEC-18).
@immutable
class LoyaltyAdjustment {
  const LoyaltyAdjustment({
    required this.customerId,
    required this.delta,
    required this.reason,
    required this.at,
  });

  final String customerId;
  final int delta;
  final String reason;
  final DateTime at;

  Map<String, Object?> toJson() => {
    'customerId': customerId,
    'delta': delta,
    'reason': reason,
    'at': at.toIso8601String(),
  };

  factory LoyaltyAdjustment.fromJson(Map<String, Object?> json) =>
      LoyaltyAdjustment(
        customerId: json['customerId'] as String? ?? '',
        delta: (json['delta'] as num?)?.toInt() ?? 0,
        reason: json['reason'] as String? ?? '',
        at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime(2026),
      );
}

