import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/responsive.dart';

class AppBarWidget extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool showBack;
  final VoidCallback? onBackPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool centerTitle;
  final double? elevation;
  final Widget? bottom;
  final double? bottomHeight;
  final double? titleSpacing;

  const AppBarWidget({
    super.key,
    required this.title,
    this.actions,
    this.leading,
    this.showBack = true,
    this.onBackPressed,
    this.backgroundColor,
    this.foregroundColor,
    this.centerTitle = true,
    this.elevation = 0,
    this.bottom,
    this.bottomHeight,
    this.titleSpacing,
  });

  @override
  Size get preferredSize => Size.fromHeight(
    kToolbarHeight + (bottom != null ? (bottomHeight ?? 56) : 0),
  );

  ThemeData _barTheme(BuildContext context, Color bg, Color fg) {
    final theme = Theme.of(context);
    if (bg.computeLuminance() > 0.5) return theme;
    // Keep popup menus/dropdowns opened from dark headers light-surfaced, while
    // giving TabBar labels and action buttons crisp contrast on #4A0E17/black.
    const champagnePill = Color(0xFFF4EAD4);
    const goldIndicator = Color(0xFFF3DFA2);
    return theme.copyWith(
      tabBarTheme: theme.tabBarTheme.copyWith(
        labelColor: fg,
        unselectedLabelColor: fg.withValues(alpha: 0.78),
        indicatorColor: goldIndicator,
        dividerColor: Colors.transparent,
        overlayColor: WidgetStatePropertyAll(fg.withValues(alpha: 0.12)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: fg,
          iconColor: fg,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          iconColor: fg,
          side: BorderSide(color: fg.withValues(alpha: 0.55)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: champagnePill,
          foregroundColor: bg,
          iconColor: bg,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: fg),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveBg = backgroundColor ?? theme.primaryColor;
    final effectiveFg = foregroundColor ??
        (effectiveBg.computeLuminance() > 0.5 ? Colors.black : Colors.white);

    return Theme(
      data: _barTheme(context, effectiveBg, effectiveFg),
      child: AppBar(
        title: Text(
          title,
          style: TextStyle(
            fontSize: Responsive.fontSize(context, mobile: 18, tablet: 20, desktop: 22),
            fontWeight: FontWeight.w600,
            color: effectiveFg,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        leading: leading ?? (showBack ? _buildBackButton(context, effectiveFg) : null),
        actions: actions,
        backgroundColor: effectiveBg,
        foregroundColor: effectiveFg,
        iconTheme: IconThemeData(color: effectiveFg, size: 22),
        actionsIconTheme: IconThemeData(color: effectiveFg, size: 22),
        centerTitle: centerTitle,
        elevation: elevation,
        titleSpacing: titleSpacing,
        bottom: bottom != null
            ? PreferredSize(
                preferredSize: Size.fromHeight(bottomHeight ?? 56),
                child: bottom!,
              )
            : null,
      ),
    );
  }

  Widget? _buildBackButton(BuildContext context, Color foreground) {
    if (!showBack) return null;

    return IconButton(
      icon: Icon(Icons.arrow_back_ios_new, size: 20, color: foreground),
      tooltip: 'Back',
      onPressed: onBackPressed ??
          () {
            final router = GoRouter.maybeOf(context);
            if (router != null) {
              if (router.canPop()) {
                router.pop();
                return;
              }
              final path = router.routeInformationProvider.value.uri.path;
              if (path.startsWith('/owner')) {
                router.go('/owner');
              } else if (path.startsWith('/kaarigar')) {
                router.go('/kaarigar');
              } else {
                router.go('/app');
              }
              return;
            }
            Navigator.of(context).maybePop();
          },
    );
  }
}

class SearchAppBar extends StatefulWidget implements PreferredSizeWidget {
  final String title;
  final String hintText;
  final ValueChanged<String>? onSearchChanged;
  final VoidCallback? onFilterPressed;
  final List<Widget>? actions;

  const SearchAppBar({
    super.key,
    required this.title,
    this.hintText = 'Search...',
    this.onSearchChanged,
    this.onFilterPressed,
    this.actions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 60);

  @override
  State<SearchAppBar> createState() => _SearchAppBarState();
}

class _SearchAppBarState extends State<SearchAppBar> {
  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: widget.actions,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Padding(
          padding: Responsive.horizontalPadding(context, mobile: 16),
          child: TextField(
            onChanged: widget.onSearchChanged,
            decoration: InputDecoration(
              hintText: widget.hintText,
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: widget.onFilterPressed != null
                  ? IconButton(
                      icon: const Icon(Icons.filter_list, size: 20),
                      onPressed: widget.onFilterPressed,
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: EdgeInsets.symmetric(
                horizontal: Responsive.spacing(context, mobile: 16),
                vertical: Responsive.spacing(context, mobile: 10),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SliverAppBarWidget extends StatelessWidget {
  final String title;
  final List<Widget>? actions;
  final Widget? flexibleSpace;
  final double expandedHeight;
  final bool pinned;
  final bool floating;

  const SliverAppBarWidget({
    super.key,
    required this.title,
    this.actions,
    this.flexibleSpace,
    this.expandedHeight = 200,
    this.pinned = true,
    this.floating = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveBg = theme.primaryColor;
    final effectiveFg =
        effectiveBg.computeLuminance() > 0.5 ? Colors.black : Colors.white;
    return Theme(
      data: effectiveBg.computeLuminance() > 0.5
          ? theme
          : theme.copyWith(
              textButtonTheme: TextButtonThemeData(
                style: TextButton.styleFrom(
                  foregroundColor: effectiveFg,
                  iconColor: effectiveFg,
                ),
              ),
              iconButtonTheme: IconButtonThemeData(
                style: IconButton.styleFrom(foregroundColor: effectiveFg),
              ),
            ),
      child: SliverAppBar(
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: effectiveFg),
        ),
        actions: actions,
        flexibleSpace: flexibleSpace,
        expandedHeight: expandedHeight,
        pinned: pinned,
        floating: floating,
        backgroundColor: effectiveBg,
        foregroundColor: effectiveFg,
        iconTheme: IconThemeData(color: effectiveFg, size: 22),
        actionsIconTheme: IconThemeData(color: effectiveFg, size: 22),
      ),
    );
  }
}

