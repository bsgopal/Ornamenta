import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'design_tokens.dart';

class AppTheme {
  const AppTheme._();

  static ThemeMode _mode = ThemeMode.light;

  static ThemeMode get mode => _mode;

  static void setMode(ThemeMode mode) => _mode = mode;

  static ColorScheme buildColorScheme({
    required Color primary,
    required Color secondary,
    Color? accent,
  }) {
    final container = accent ?? primary.withValues(alpha: 0.08);
    return ColorScheme(
      brightness: Brightness.light,
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: container,
      onPrimaryContainer: AppPalette.textPrimary,
      secondary: secondary,
      onSecondary: Colors.white,
      secondaryContainer: container,
      onSecondaryContainer: AppPalette.textPrimary,
      tertiary: secondary,
      onTertiary: Colors.white,
      error: AppPalette.error,
      onError: Colors.white,
      surface: AppPalette.surface,
      onSurface: AppPalette.textPrimary,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: AppPalette.surfaceMuted,
      surfaceContainer: AppPalette.surfaceMuted,
      surfaceContainerHigh: AppPalette.surfaceMuted,
      surfaceContainerHighest: AppPalette.surfaceMuted,
      onSurfaceVariant: AppPalette.textSecondary,
      outline: AppPalette.border,
      outlineVariant: AppPalette.divider,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: AppPalette.textPrimary,
      onInverseSurface: Colors.white,
      inversePrimary: primary,
    );
  }

  static TextTheme _textTheme(
    Color primary, {
    String? headingFont,
    Brightness brightness = Brightness.light,
  }) {
    final isDark = brightness == Brightness.dark;
    // The premium serif replaces the sans on display/headline/title roles
    // only — body, labels and buttons keep Inter for legibility.
    TextStyle fix(TextStyle s, {bool serifRole = false}) {
      var t = serifRole && headingFont != null
          ? s.copyWith(fontFamily: headingFont)
          : s;
      if (isDark) t = t.copyWith(color: _darkInk(t.color));
      return t;
    }

    return TextTheme(
      displayLarge: fix(AppTypography.display, serifRole: true),
      displayMedium: fix(AppTypography.display, serifRole: true),
      displaySmall: fix(AppTypography.title, serifRole: true),
      headlineLarge: fix(AppTypography.display, serifRole: true),
      headlineMedium: fix(AppTypography.title, serifRole: true),
      headlineSmall: fix(AppTypography.sectionTitle, serifRole: true),
      titleLarge: fix(AppTypography.title, serifRole: true),
      titleMedium: fix(AppTypography.subtitle),
      titleSmall: fix(AppTypography.subtitle),
      bodyLarge: fix(AppTypography.body),
      bodyMedium: fix(AppTypography.body),
      bodySmall: fix(AppTypography.caption),
      labelLarge: fix(AppTypography.button),
      labelMedium: fix(AppTypography.label),
      labelSmall: fix(AppTypography.overline),
    );
  }

  /// Remaps the light-mode ink constants in [AppTypography] onto their dark
  /// counterparts so text stays readable on the near-black surfaces.
  static Color? _darkInk(Color? color) {
    if (color == null) return null;
    if (color == AppPalette.textPrimary || color == AppPalette.ink) {
      return AppPaletteDark.textPrimary;
    }
    if (color == AppPalette.textSecondary || color == AppPalette.textSupporting) {
      return AppPaletteDark.textSecondary;
    }
    if (color == AppPalette.textHint || color == AppPalette.textMuted) {
      return AppPaletteDark.textHint;
    }
    if (color == AppPalette.goldDark) return AppPaletteDark.goldDark;
    // Unknown/light ink on a dark surface → fall back to primary dark ink.
    if (color.computeLuminance() < 0.35) return AppPaletteDark.textPrimary;
    return color;
  }

  static ThemeData lightTheme({
    Color primary = const Color(0xFF171717),
    Color secondary = const Color(0xFF666666),
    Color? accent,
    String? headingFont,
  }) {
    final scheme = buildColorScheme(primary: primary, secondary: secondary, accent: accent);
    return _base(scheme, primary: primary, secondary: secondary, accent: accent, headingFont: headingFont);
  }

  /// Dark mode: same component themes as [lightTheme] on the warm near-black
  /// [AppPaletteDark] surfaces, with dark brand primaries lifted so filled
  /// controls stay visible.
  static ThemeData darkTheme({
    Color primary = const Color(0xFF171717),
    Color secondary = const Color(0xFFB8B3AA),
    Color? accent,
    String? headingFont,
  }) {
    final lifted = _liftForDark(primary);
    final scheme = _buildDarkColorScheme(
      primary: lifted,
      secondary: secondary,
      accent: accent,
    );
    return _base(
      scheme,
      primary: lifted,
      secondary: secondary,
      accent: accent,
      brightness: Brightness.dark,
      headingFont: headingFont,
    );
  }

  /// Blends a dark brand colour towards white until it clears a minimum
  /// luminance, so brand primaries stay recognisable but never invisible
  /// against the dark surfaces.
  static Color _liftForDark(Color color, {double minLuminance = 0.55}) {
    var result = color;
    var guard = 0;
    while (result.computeLuminance() < minLuminance && guard < 24) {
      result = Color.lerp(result, Colors.white, 0.06)!;
      guard++;
    }
    return result;
  }

  static ColorScheme _buildDarkColorScheme({
    required Color primary,
    required Color secondary,
    Color? accent,
  }) {
    final container = accent == null
        ? AppPaletteDark.goldLight
        : (Color.lerp(accent, AppPaletteDark.surfaceMuted, 0.7) ??
            AppPaletteDark.goldLight);
    return ColorScheme(
      brightness: Brightness.dark,
      primary: primary,
      onPrimary: _onFor(primary),
      primaryContainer: container,
      onPrimaryContainer: AppPaletteDark.textPrimary,
      secondary: secondary,
      onSecondary: _onFor(secondary),
      secondaryContainer: container,
      onSecondaryContainer: AppPaletteDark.textPrimary,
      tertiary: secondary,
      onTertiary: _onFor(secondary),
      error: AppPaletteDark.error,
      onError: Colors.black,
      surface: AppPaletteDark.surface,
      onSurface: AppPaletteDark.textPrimary,
      surfaceContainerLowest: AppPaletteDark.background,
      surfaceContainerLow: AppPaletteDark.surface,
      surfaceContainer: AppPaletteDark.surfaceMuted,
      surfaceContainerHigh: AppPaletteDark.surfaceMuted,
      surfaceContainerHighest: AppPaletteDark.surfaceMuted,
      onSurfaceVariant: AppPaletteDark.textSecondary,
      outline: AppPaletteDark.border,
      outlineVariant: AppPaletteDark.divider,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: AppPaletteDark.textPrimary,
      onInverseSurface: AppPaletteDark.background,
      inversePrimary: primary,
    );
  }

  /// Readable ink for a filled control: dark on light fills, light on dark.
  static Color _onFor(Color background) =>
      background.computeLuminance() > 0.5 ? Colors.black : Colors.white;

  static ThemeData buildTheme({
    required Color primary,
    required Color secondary,
    Color? accent,
    String? headingFont,
  }) {
    return lightTheme(primary: primary, secondary: secondary, accent: accent, headingFont: headingFont);
  }

  static ThemeData _base(
    ColorScheme scheme, {
    required Color primary,
    required Color secondary,
    Color? accent,
    Brightness brightness = Brightness.light,
    String? headingFont,
  }) {
    final isDark = brightness == Brightness.dark;
    // Dark-mode surfaces/inks — the light path keeps the legacy constants so
    // existing tests and hardcoded call sites behave identically.
    final bg = isDark ? AppPaletteDark.background : AppPalette.background;
    final surface = isDark ? AppPaletteDark.surface : AppPalette.surface;
    final surfaceMuted =
        isDark ? AppPaletteDark.surfaceMuted : AppPalette.surfaceMuted;
    final textPrimary = isDark ? AppPaletteDark.textPrimary : AppPalette.textPrimary;
    final textSecondary =
        isDark ? AppPaletteDark.textSecondary : AppPalette.textSecondary;
    final textHint = isDark ? AppPaletteDark.textHint : AppPalette.textHint;
    final dividerC = isDark ? AppPaletteDark.divider : AppPalette.divider;
    final borderC = isDark ? AppPaletteDark.border : AppPalette.border;
    final errorC = isDark ? AppPaletteDark.error : AppPalette.error;
    // The brand accents are pale tints (e.g. #F4EAD4) — on dark surfaces they
    // are blended towards the muted surface so ivory text stays readable.
    final container = isDark
        ? (accent == null
            ? AppPaletteDark.goldLight
            : (Color.lerp(accent, AppPaletteDark.surfaceMuted, 0.7) ??
                AppPaletteDark.goldLight))
        : (accent ?? primary.withValues(alpha: 0.08));
    final onPrimary = _onFor(primary);
    final onSecondary = _onFor(secondary);
    final snackBarInk = isDark ? AppPaletteDark.background : Colors.white;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      // UI spec §2: a modern sans (Inter) for every platform; falls back to
      // the platform default when the font asset is not bundled.
      fontFamily: AppFonts.body,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      textTheme: _textTheme(primary, headingFont: headingFont, brightness: brightness),
      primaryColor: primary,
      splashFactory: InkSparkle.splashFactory,
      // Translucent focus/hover overlays keep selected DropdownMenuItem and
      // InkWell labels legible while preserving the copper keyboard focus tint.
      focusColor: isDark
          ? AppPaletteDark.gold.withValues(alpha: 0.16)
          : AppPalette.copper.withValues(alpha: 0.10),
      hoverColor: primary.withValues(alpha: 0.06),
      visualDensity: VisualDensity.standard,
      // Smooth navigation on every platform: mobile-class targets slide in
      // like iOS (with edge-swipe back); desktop targets rise with a fade.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.fuchsia: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        // Tight flush-left cluster: the back icon sits 12px from the edge
        // and the title follows immediately, matching the 12px page inset.
        leadingWidth: 48,
        titleTextStyle: (headingFont != null
                ? AppTypography.title.copyWith(fontFamily: headingFont)
                : AppTypography.title)
            .copyWith(color: textPrimary),
        iconTheme: IconThemeData(color: textPrimary, size: 22),
        actionsIconTheme: IconThemeData(color: textPrimary, size: 22),
        shape: Border(bottom: BorderSide(color: dividerC, width: 1)),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.allMd,
          side: BorderSide(color: borderC.withValues(alpha: 0.9)),
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(surfaceMuted),
        headingTextStyle: AppTypography.label.copyWith(
          color: textSecondary,
          letterSpacing: 0.4,
        ),
        dataTextStyle: AppTypography.body.copyWith(
          color: textPrimary,
          fontSize: 13,
        ),
        dividerThickness: 1,
        horizontalMargin: 16,
        columnSpacing: 20,
      ),
      dividerTheme: DividerThemeData(
        color: dividerC,
        thickness: 1,
        space: 1,
      ),
      iconTheme: IconThemeData(color: textPrimary, size: 22),
      listTileTheme: ListTileThemeData(
        iconColor: textPrimary,
        textColor: textPrimary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceMuted,
        selectedColor: container,
        side: BorderSide(color: borderC),
        labelStyle: AppTypography.label.copyWith(color: textPrimary),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.allPill),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceMuted,
        hintStyle: AppTypography.body.copyWith(color: textHint),
        labelStyle: AppTypography.caption.copyWith(color: textSecondary),
        floatingLabelStyle: AppTypography.caption.copyWith(color: primary),
        prefixIconColor: textSecondary,
        suffixIconColor: textSecondary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: AppRadius.allMd,
          borderSide: BorderSide(color: borderC),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.allMd,
          borderSide: BorderSide(color: borderC),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.allMd,
          borderSide: BorderSide(color: primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadius.allMd,
          borderSide: BorderSide(color: errorC),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadius.allMd,
          borderSide: BorderSide(color: errorC, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          disabledBackgroundColor: dividerC,
          disabledForegroundColor: textHint,
          elevation: 0,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: AppTypography.button,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.allMd),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: AppTypography.button,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.allMd),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: BorderSide(color: primary),
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: AppTypography.button,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.allMd),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: AppTypography.button,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.allSm),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: primary,
        unselectedItemColor: textSecondary,
        selectedLabelStyle: AppTypography.label,
        unselectedLabelStyle: AppTypography.caption,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        showUnselectedLabels: true,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: container,
        elevation: 0,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppTypography.label.copyWith(color: primary)
              : AppTypography.caption.copyWith(color: textSecondary),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: states.contains(WidgetState.selected) ? primary : textSecondary,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.allMd,
          side: BorderSide(color: borderC, width: 1),
        ),
        titleTextStyle: (headingFont != null
                ? AppTypography.title.copyWith(fontFamily: headingFont)
                : AppTypography.title)
            .copyWith(color: textPrimary),
        contentTextStyle: AppTypography.bodyMuted.copyWith(color: textSecondary),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
        ),
        showDragHandle: true,
        dragHandleColor: dividerC,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: textPrimary,
        contentTextStyle: AppTypography.body.copyWith(color: snackBarInk),
        actionTextColor: isDark ? AppPaletteDark.gold : secondary,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.allMd),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: surfaceMuted,
        circularTrackColor: surfaceMuted,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? onPrimary
              : surface,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? primary : dividerC,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? primary : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(onPrimary),
        side: BorderSide(color: borderC, width: 1.5),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.allXs),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? primary : textHint,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: primary,
        inactiveTrackColor: dividerC,
        thumbColor: primary,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: textPrimary,
          borderRadius: AppRadius.allSm,
        ),
        textStyle: AppTypography.caption.copyWith(
          color: isDark ? AppPaletteDark.background : Colors.white,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: textPrimary,
        unselectedLabelColor: textSecondary,
        indicatorColor: textPrimary,
        dividerColor: dividerC,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: AppTypography.label.copyWith(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
        unselectedLabelStyle: AppTypography.label.copyWith(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.2,
        ),
        overlayColor: WidgetStatePropertyAll(textPrimary.withValues(alpha: 0.05)),
      ),
      menuButtonTheme: MenuButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(textPrimary),
          iconColor: WidgetStatePropertyAll(textPrimary),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return container;
            }
            if (states.contains(WidgetState.focused) ||
                states.contains(WidgetState.hovered)) {
              return isDark
                  ? AppPaletteDark.gold.withValues(alpha: 0.14)
                  : AppPalette.copper.withValues(alpha: 0.10);
            }
            return Colors.transparent;
          }),
          overlayColor: WidgetStatePropertyAll(primary.withValues(alpha: 0.08)),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: AppTypography.body.copyWith(color: textPrimary),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          side: WidgetStatePropertyAll(BorderSide(color: borderC)),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: AppRadius.allMd),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        textStyle: AppTypography.body.copyWith(color: textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.allMd,
          side: BorderSide(color: borderC),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          side: WidgetStatePropertyAll(BorderSide(color: borderC)),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: AppRadius.allMd),
          ),
        ),
      ),
      splashColor: primary.withValues(alpha: 0.06),
      highlightColor: primary.withValues(alpha: 0.04),
    );
  }

  static TextStyle headingStyle(BuildContext context, {double? size, FontWeight? weight, Color? color}) {
    return AppTypography.display.copyWith(
      fontSize: size,
      fontWeight: weight,
      color: color ?? AppPalette.textPrimary,
    );
  }

  static TextStyle subheadingStyle(BuildContext context, {double? size, FontWeight? weight, Color? color}) {
    return AppTypography.sectionTitle.copyWith(
      fontSize: size,
      fontWeight: weight,
      color: color ?? AppPalette.textPrimary,
    );
  }

  static TextStyle bodyStyle(BuildContext context, {double? size, FontWeight? weight, Color? color}) {
    return AppTypography.body.copyWith(
      fontSize: size,
      fontWeight: weight,
      color: color ?? AppPalette.textPrimary,
    );
  }

  static TextStyle captionStyle(BuildContext context, {double? size, FontWeight? weight, Color? color}) {
    return AppTypography.caption.copyWith(
      fontSize: size,
      fontWeight: weight,
      color: color ?? AppPalette.textSecondary,
    );
  }

  static BoxDecoration cardDecoration(BuildContext context, {double radius = AppRadius.md, List<BoxShadow>? shadow}) {
    return BoxDecoration(
      color: AppPalette.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppPalette.border),
      boxShadow: shadow ?? AppShadows.none,
    );
  }

  static InputDecoration inputDecoration(BuildContext context, {
    String? hintText,
    String? labelText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    bool filled = true,
  }) {
    return InputDecoration(
      hintText: hintText,
      labelText: labelText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: filled,
      fillColor: AppPalette.surfaceMuted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: const OutlineInputBorder(
        borderRadius: AppRadius.allMd,
        borderSide: BorderSide(color: AppPalette.border),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: AppRadius.allMd,
        borderSide: BorderSide(color: AppPalette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadius.allMd,
        borderSide: BorderSide(color: Theme.of(context).primaryColor, width: 1.6),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: AppRadius.allMd,
        borderSide: BorderSide(color: AppPalette.error),
      ),
    );
  }
}
