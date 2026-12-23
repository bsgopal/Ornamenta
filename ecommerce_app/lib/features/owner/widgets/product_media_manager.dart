import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';

import '../../../widgets/square_crop_dialog.dart';

/// Represents an editable media item inside the Admin product media manager.
class ManagedProductMedia {
  ManagedProductMedia({
    required this.id,
    required this.url,
    this.mediaType = 'image',
    this.isCover = false,
    this.cropJson,
    this.uploading = false,
    this.error,
    this.progress = 1.0,
  });

  final String id;
  final String url;
  final String mediaType; // 'image' | 'video'
  bool isCover;
  String? cropJson;
  bool uploading;
  String? error;
  double progress;

  bool get isVideo => mediaType == 'video';
}

/// Admin multi-media manager supporting up to 8 items, drag-to-reorder,
/// Set Cover, 1:1 Square Crop preview, Carousel/Collage layout selection,
/// Wide Featured Tile toggle, progress/retry, and confirmed delete.
class ProductMediaManager extends StatelessWidget {
  const ProductMediaManager({
    super.key,
    required this.items,
    required this.cardLayout,
    required this.isFeaturedWide,
    required this.onCardLayoutChanged,
    required this.onFeaturedWideChanged,
    required this.onReorder,
    required this.onSetCover,
    required this.onCropChanged,
    required this.onDeleteConfirmed,
    this.onAddMedia,
    this.onRetry,
    this.maxItems = 8,
  });

  final List<ManagedProductMedia> items;
  final String cardLayout; // 'carousel' | 'collage'
  final bool isFeaturedWide;
  final ValueChanged<String> onCardLayoutChanged;
  final ValueChanged<bool> onFeaturedWideChanged;
  final void Function(int oldIndex, int newIndex) onReorder;
  final ValueChanged<String> onSetCover;
  final void Function(String id, String cropJson) onCropChanged;
  final ValueChanged<String> onDeleteConfirmed;
  final VoidCallback? onAddMedia;
  final ValueChanged<String>? onRetry;
  final int maxItems;

  Future<void> _confirmDelete(
    BuildContext context,
    ManagedProductMedia item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove media item?'),
        content: Text(
          'Remove this ${item.isVideo ? 'video' : 'image'} from the product card gallery?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) onDeleteConfirmed(item.id);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppPalette.tealWash,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.mistBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Product Card Media (1:1)',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.textPrimary,
                    ),
                  ),
                  Text(
                    '${items.length}/$maxItems · JPG, PNG, WebP, HEIC, GIF (≤10 MB) · MP4/MOV (≤50 MB, ≤30s)',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppPalette.textSecondary,
                    ),
                  ),
                ],
              ),
              if (onAddMedia != null)
                FilledButton.icon(
                  onPressed: items.length >= maxItems ? null : onAddMedia,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppPalette.tealPrimary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  icon: const Icon(Icons.add_photo_alternate_outlined, size: 17),
                  label: const Text('Add Media'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'carousel',
                    icon: Icon(Icons.view_carousel_outlined, size: 16),
                    label: Text('Carousel'),
                  ),
                  ButtonSegment(
                    value: 'collage',
                    icon: Icon(Icons.dashboard_outlined, size: 16),
                    label: Text('Collage'),
                  ),
                ],
                selected: {cardLayout == 'collage' ? 'collage' : 'carousel'},
                onSelectionChanged: (s) => onCardLayoutChanged(s.first),
              ),
              FilterChip(
                selected: isFeaturedWide,
                label: const Text('Wide 2-col featured tile'),
                selectedColor: AppPalette.tealSoft,
                checkmarkColor: AppPalette.tealDeep,
                onSelected: onFeaturedWideChanged,
              ),
            ],
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 12),
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              onReorder: onReorder,
              itemBuilder: (context, index) {
                final item = items[index];
                return Container(
                  key: ValueKey(item.id),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppPalette.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: item.isCover
                          ? AppPalette.tealPrimary
                          : AppPalette.mistBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.drag_indicator_rounded,
                        size: 20,
                        color: AppPalette.textHint,
                      ),
                      const SizedBox(width: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: item.isVideo
                              ? const ColoredBox(
                                  color: AppPalette.obsidianFooter,
                                  child: Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                  ),
                                )
                              : ProductImageTile(
                                  url: item.url,
                                  fit: BoxFit.cover,
                                ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.isCover
                                  ? 'Cover · ${item.isVideo ? 'Video' : 'Image'}'
                                  : '#${index + 1} · ${item.isVideo ? 'Video' : 'Image'}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppPalette.textPrimary,
                              ),
                            ),
                            if (item.uploading) ...[
                              const SizedBox(height: 4),
                              LinearProgressIndicator(
                                value: item.progress,
                                color: AppPalette.tealPrimary,
                                backgroundColor: AppPalette.tealSoft,
                                minHeight: 3,
                              ),
                            ] else if (item.error != null)
                              Text(
                                item.error!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppPalette.error,
                                ),
                              )
                            else if (item.cropJson != null)
                              const Text(
                                '1:1 crop saved',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppPalette.tealDeep,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (item.error != null && onRetry != null)
                        IconButton(
                          tooltip: 'Retry upload',
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          onPressed: () => onRetry!(item.id),
                        ),
                      if (!item.isCover)
                        IconButton(
                          tooltip: 'Set as cover',
                          icon: const Icon(
                            Icons.star_outline_rounded,
                            size: 18,
                            color: AppPalette.tealDeep,
                          ),
                          onPressed: () => onSetCover(item.id),
                        ),
                      if (!item.isVideo)
                        IconButton(
                          tooltip: 'Crop 1:1',
                          icon: const Icon(Icons.crop_square_rounded, size: 18),
                          onPressed: () async {
                            final crop = await showSquareCropDialog(
                              context,
                              imageUrl: item.url,
                              initialCropJson: item.cropJson,
                            );
                            if (crop != null) onCropChanged(item.id, crop);
                          },
                        ),
                      IconButton(
                        tooltip: 'Delete media',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: AppPalette.error,
                        ),
                        onPressed: () => _confirmDelete(context, item),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
