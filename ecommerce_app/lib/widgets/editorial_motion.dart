import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';

/// Slow, weighted luxury reveal (fade + gentle upward glide, never bouncy).
class EditorialFadeReveal extends StatefulWidget {
  const EditorialFadeReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 380),
    this.offsetY = 14,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;

  @override
  State<EditorialFadeReveal> createState() => _EditorialFadeRevealState();
}

class _EditorialFadeRevealState extends State<EditorialFadeReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: Offset(0, widget.offsetY / 100),
    end: Offset.zero,
  ).animate(_opacity);

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Login-page-style low-opacity vertical fade that blends photography softly
/// into the editorial bone/white canvas beneath compact card captions.
class EditorialFadeOverlay extends StatelessWidget {
  const EditorialFadeOverlay({
    super.key,
    this.fadeColor,
    this.startStop = 0.48,
    this.midStop = 0.80,
  });

  final Color? fadeColor;
  final double startStop;
  final double midStop;

  @override
  Widget build(BuildContext context) {
    final target = fadeColor ?? AppPalette.background;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [startStop, midStop, 1.0],
            colors: [
              Colors.transparent,
              target.withValues(alpha: 0.62),
              target,
            ],
          ),
        ),
      ),
    );
  }
}

/// Airborne-style split-box CTA button: `Action  |  ₹Price`.
class EditorialSplitButton extends StatelessWidget {
  const EditorialSplitButton({
    super.key,
    required this.label,
    required this.trailing,
    required this.onPressed,
    this.background = AppPalette.textPrimary,
    this.foreground = Colors.white,
    this.height = 42,
  });

  final String label;
  final String trailing;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: onPressed == null ? AppPalette.border : background,
      borderRadius: BorderRadius.circular(2),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(2),
        child: SizedBox(
          height: height,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  label,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              Container(
                width: 1,
                height: height * 0.56,
                color: foreground.withValues(alpha: 0.25),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  trailing,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Smooth animated numeric counter for KPI strips (Eglanto / Musemind feel).
class EditorialKpiCounter extends StatelessWidget {
  const EditorialKpiCounter({
    super.key,
    required this.value,
    this.prefix = '',
    this.suffix = '',
    this.style,
    this.duration = const Duration(milliseconds: 520),
  });

  final num value;
  final String prefix;
  final String suffix;
  final TextStyle? style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, animated, _) {
        final formatted = animated
            .round()
            .toString()
            .replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+\d$)'), (m) => '${m[1]},');
        return Text('$prefix$formatted$suffix', style: style);
      },
    );
  }
}

/// Subtle diagonal specular gold sheen inspired by Slow Gold Studio.
class EditorialShimmerSweep extends StatefulWidget {
  const EditorialShimmerSweep({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  @override
  State<EditorialShimmerSweep> createState() => _EditorialShimmerSweepState();
}

class _EditorialShimmerSweepState extends State<EditorialShimmerSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.enabled) _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final pos = _controller.value * 2.4 - 0.7;
        return Stack(
          fit: StackFit.passthrough,
          children: [
            child!,
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(pos - 0.35, -1),
                      end: Alignment(pos + 0.35, 1),
                      colors: [
                        Colors.transparent,
                        AppPalette.gold.withValues(alpha: 0.08),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Lightweight responsive breakpoint helper driven by live `MediaQuery`.
class EditorialLayout {
  const EditorialLayout._();

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 600;

  static bool isTablet(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return w >= 600 && w < 1024;
  }

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 1024;

  static int gridColumns(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    if (w >= 1180) return 4;
    if (w >= 760) return 3;
    return 2;
  }

  static int stockCardColumns(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    if (w >= 1180) return 3;
    if (w >= 700) return 2;
    return 1;
  }
}

/// Shows a damped right-side slide-over editorial drawer on desktop/tablet
/// and a smooth rounded bottom sheet on mobile (`< 600px`).
Future<T?> showEditorialDrawer<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double width = 460,
}) {
  final isMobile = EditorialLayout.isMobile(context);
  if (isMobile) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: builder(ctx),
      ),
    );
  }
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close drawer',
    barrierColor: AppPalette.textPrimary.withValues(alpha: 0.32),
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (ctx, _, _) => Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: Colors.white,
        child: Container(
          width: width,
          height: double.infinity,
          decoration: const BoxDecoration(
            border: Border(left: BorderSide(color: AppPalette.border)),
          ),
          child: SafeArea(child: builder(ctx)),
        ),
      ),
    ),
    transitionBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.18, 0),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(opacity: curved, child: child),
      );
    },
  );
}

/// Shows a damped editorial dialog (subtle `0.96 -> 1.0` scale + fade).
Future<T?> showEditorialDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close dialog',
    barrierColor: AppPalette.textPrimary.withValues(alpha: 0.34),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (ctx, _, _) => Center(child: builder(ctx)),
    transitionBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}
