import 'dart:async';

import 'package:flutter/material.dart';

/// Restrained single-fire scroll/mount reveal driven by [ResolvedHomeTokens]
/// (`R9`, `Phase 7`). Never leaves active tickers running when idle.
class EditorialReveal extends StatefulWidget {
  const EditorialReveal({
    super.key,
    required this.child,
    this.mode = 'none',
    this.durationMs = 380,
    this.delayMs = 0,
  });

  final Widget child;
  final String mode; // none | fade_rise | fade_scale
  final int durationMs;
  final int delayMs;

  @override
  State<EditorialReveal> createState() => _EditorialRevealState();
}

class _EditorialRevealState extends State<EditorialReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  late final Animation<double> _scale;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.durationMs.clamp(120, 1200)),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = curved;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(curved);
    _scale = Tween<double>(begin: 0.96, end: 1.0).animate(curved);

    if (widget.mode == 'none') {
      _controller.value = 1.0;
    } else if (widget.delayMs > 0) {
      _delayTimer = Timer(Duration(milliseconds: widget.delayMs), () {
        if (mounted) _controller.forward();
      });
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mode == 'none') return widget.child;
    return FadeTransition(
      opacity: _opacity,
      child: widget.mode == 'fade_scale'
          ? ScaleTransition(scale: _scale, child: widget.child)
          : SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Optional gentle Ken Burns zoom motion for hero frames, paused whenever
/// `!TickerMode.of(context)` so off-screen tabs incur zero GPU work.
class EditorialKenBurns extends StatefulWidget {
  const EditorialKenBurns({
    super.key,
    required this.enabled,
    required this.child,
    this.duration = const Duration(seconds: 12),
    this.maxScale = 1.06,
  });

  final bool enabled;
  final Widget child;
  final Duration duration;
  final double maxScale;

  @override
  State<EditorialKenBurns> createState() => _EditorialKenBurnsState();
}

class _EditorialKenBurnsState extends State<EditorialKenBurns>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _scale = Tween<double>(begin: 1.0, end: widget.maxScale).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    if (widget.enabled) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant EditorialKenBurns oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled != oldWidget.enabled) {
      if (widget.enabled) {
        _controller.repeat(reverse: true);
      } else {
        _controller.stop();
        _controller.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || !TickerMode.of(context)) return widget.child;
    return ClipRect(
      child: ScaleTransition(scale: _scale, child: widget.child),
    );
  }
}
