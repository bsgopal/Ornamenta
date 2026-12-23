import 'dart:convert';
import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';

/// Built-in 1:1 square crop preview dialog (zero native plugin dependency so
/// Android Gradle 9.3.1 CI stays green). Returns crop JSON string.
Future<String?> showSquareCropDialog(
  BuildContext context, {
  required String imageUrl,
  String? initialCropJson,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _SquareCropDialog(
      imageUrl: imageUrl,
      initialCropJson: initialCropJson,
    ),
  );
}

class _SquareCropDialog extends StatefulWidget {
  const _SquareCropDialog({
    required this.imageUrl,
    this.initialCropJson,
  });

  final String imageUrl;
  final String? initialCropJson;

  @override
  State<_SquareCropDialog> createState() => _SquareCropDialogState();
}

class _SquareCropDialogState extends State<_SquareCropDialog> {
  final TransformationController _tx = TransformationController();

  @override
  void dispose() {
    _tx.dispose();
    super.dispose();
  }

  String _serialize() {
    final m = _tx.value;
    final scale = m.getMaxScaleOnAxis();
    final t = m.getTranslation();
    return jsonEncode({
      'aspect': '1:1',
      'scale': double.parse(scale.toStringAsFixed(3)),
      'offsetX': double.parse(t.x.toStringAsFixed(1)),
      'offsetY': double.parse(t.y.toStringAsFixed(1)),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppPalette.surface,
      title: const Text(
        'Crop to Square (1:1)',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppPalette.textPrimary,
        ),
      ),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Pinch/scroll to zoom and drag to frame the jewellery piece inside the square.',
              style: TextStyle(
                fontSize: 12.5,
                color: AppPalette.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(color: AppPalette.tealWash),
                    InteractiveViewer(
                      transformationController: _tx,
                      minScale: 1.0,
                      maxScale: 4.0,
                      child: ProductImageTile(
                        url: widget.imageUrl,
                        fit: BoxFit.cover,
                      ),
                    ),
                    IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppPalette.tealPrimary,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_serialize()),
          style: FilledButton.styleFrom(
            backgroundColor: AppPalette.tealPrimary,
            foregroundColor: Colors.white,
          ),
          child: const Text('Apply 1:1 Crop'),
        ),
      ],
    );
  }
}
