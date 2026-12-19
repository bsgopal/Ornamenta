import 'dart:math' as math;

import 'package:flutter/material.dart';

class StorefrontImageClip extends StatelessWidget {
  const StorefrontImageClip({
    super.key,
    required this.shape,
    required this.child,
    this.borderRadius = 16,
  });

  final String shape;
  final Widget child;
  final double borderRadius;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _StorefrontImageClipper(shape, borderRadius),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _StorefrontImageClipper extends CustomClipper<Path> {
  const _StorefrontImageClipper(this.shape, this.borderRadius);

  final String shape;
  final double borderRadius;

  @override
  Path getClip(Size size) {
    if (shape == 'circle' || shape == 'square') {
      final side = math.min(size.width, size.height);
      final left = (size.width - side) / 2;
      final top = (size.height - side) / 2;
      final bounds = Rect.fromLTWH(left, top, side, side);
      if (shape == 'circle') return Path()..addOval(bounds);
      return Path()..addRRect(
        RRect.fromRectAndRadius(
          bounds,
          Radius.circular(math.min(borderRadius, side * 0.14)),
        ),
      );
    }

    if (shape == 'pill') {
      return Path()..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(math.min(size.width, size.height) / 2),
        ),
      );
    }

    if (shape == 'arch') {
      final topRadius = Radius.circular(size.width / 2);
      final bottomRadius = Radius.circular(
        math.min(borderRadius, size.height * 0.12),
      );
      return Path()..addRRect(
        RRect.fromRectAndCorners(
          Offset.zero & size,
          topLeft: topRadius,
          topRight: topRadius,
          bottomLeft: bottomRadius,
          bottomRight: bottomRadius,
        ),
      );
    }

    if (shape == 'pentagon') {
      final path = Path();
      return path
        ..moveTo(size.width / 2, 0)
        ..lineTo(size.width, size.height * 0.38)
        ..lineTo(size.width * 0.81, size.height)
        ..lineTo(size.width * 0.19, size.height)
        ..lineTo(0, size.height * 0.38)
        ..close();
    }

    return Path()..addRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(borderRadius)),
    );
  }

  @override
  bool shouldReclip(_StorefrontImageClipper oldClipper) =>
      oldClipper.shape != shape || oldClipper.borderRadius != borderRadius;
}
