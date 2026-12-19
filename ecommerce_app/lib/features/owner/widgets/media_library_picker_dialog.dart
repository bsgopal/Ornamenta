import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';

import '../../../core/models/cms.dart';
import '../../../core/services/binary_media_service.dart';
import '../../../core/services/universal_media_picker.dart';
import '../../../core/store/commerce_store.dart';

/// Owner Media Library & Art-Direction Focal-Point Dialog.
///
/// Supports browsing previously uploaded `/api/v1/owner/media-library` assets,
/// uploading new images/videos via `/api/images` (generating WebP variants),
/// editing alt text, deleting unused assets (warning when referenced), and
/// interactively picking normalized `focalX`/`focalY` (0..1) against the active
/// aspect ratio.
class MediaLibraryPickerDialog extends StatefulWidget {
  const MediaLibraryPickerDialog({
    super.key,
    this.store,
    this.initialPlacement,
    this.previewAspectRatio = 16 / 9,
    this.title = 'Media Library & Focal Point',
    this.allowVideo = true,
  });

  final CommerceStore? store;
  final MediaPlacement? initialPlacement;
  final double previewAspectRatio;
  final String title;
  final bool allowVideo;

  /// Opens the dialog and returns the selected [MediaPlacement], or `null` on cancel.
  static Future<MediaPlacement?> pick(
    BuildContext context, {
    CommerceStore? store,
    MediaPlacement? initialPlacement,
    double previewAspectRatio = 16 / 9,
    String title = 'Media Library & Focal Point',
    bool allowVideo = true,
  }) {
    return showDialog<MediaPlacement>(
      context: context,
      builder: (_) => MediaLibraryPickerDialog(
        store: store,
        initialPlacement: initialPlacement,
        previewAspectRatio: previewAspectRatio,
        title: title,
        allowVideo: allowVideo,
      ),
    );
  }

  @override
  State<MediaLibraryPickerDialog> createState() =>
      _MediaLibraryPickerDialogState();
}

class _MediaLibraryPickerDialogState extends State<MediaLibraryPickerDialog> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _altController = TextEditingController();

  List<MediaLibraryItem> _items = const [];
  bool _loading = true;
  bool _uploading = false;
  String? _statusMessage;

  late String _selectedUrl;
  late String _thumbUrl;
  late String _mediumUrl;
  late String _largeUrl;
  late int _width;
  late int _height;
  late double _focalX;
  late double _focalY;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPlacement;
    _selectedUrl = initial?.url ?? '';
    _thumbUrl = initial?.thumbUrl ?? '';
    _mediumUrl = initial?.mediumUrl ?? '';
    _largeUrl = initial?.largeUrl ?? '';
    _width = initial?.width ?? 0;
    _height = initial?.height ?? 0;
    _focalX = (initial?.focalX ?? 0.5).clamp(0.0, 1.0);
    _focalY = (initial?.focalY ?? 0.5).clamp(0.0, 1.0);
    _urlController.text = _selectedUrl;
    _altController.text = initial?.alt ?? '';
    _loadLibrary();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _urlController.dispose();
    _altController.dispose();
    super.dispose();
  }

  Future<void> _loadLibrary() async {
    setState(() {
      _loading = true;
      _statusMessage = null;
    });
    final list = await BinaryMediaService.listMediaLibrary(
      search: _searchController.text,
    );
    if (!mounted) return;
    setState(() {
      _items = list;
      _loading = false;
    });
  }

  int _usageCount(String url) {
    final store = widget.store;
    if (store == null || url.trim().isEmpty) return 0;
    final clean = url.trim().split('?').first;
    var count = 0;
    for (final s in store.homeSectionContents) {
      if (s.imageUrl.split('?').first == clean) count++;
      if (s.imageUrls.any((u) => u.split('?').first == clean)) count++;
      if (s.media?.desktop.url.split('?').first == clean) count++;
      if (s.media?.mobile?.url.split('?').first == clean) count++;
      for (final item in s.customItems) {
        if (item.imageUrl.split('?').first == clean) count++;
        if (item.media?.desktop.url.split('?').first == clean) count++;
        if (item.media?.mobile?.url.split('?').first == clean) count++;
      }
    }
    for (final slide in store.heroSlides ?? const <HeroSlide>[]) {
      if (slide.imageUrl.split('?').first == clean) count++;
      if (slide.media?.desktop.url.split('?').first == clean) count++;
      if (slide.media?.mobile?.url.split('?').first == clean) count++;
    }
    for (final col in store.collections) {
      if (col.imageUrl.split('?').first == clean) count++;
    }
    return count;
  }

  void _selectLibraryItem(MediaLibraryItem item) {
    setState(() {
      _selectedUrl = item.url;
      _thumbUrl = item.thumbUrl;
      _mediumUrl = item.mediumUrl;
      _largeUrl = item.largeUrl;
      _width = item.width;
      _height = item.height;
      _urlController.text = item.url;
      if (_altController.text.trim().isEmpty || item.alt.isNotEmpty) {
        _altController.text = item.alt;
      }
    });
  }

  Future<void> _uploadNewMedia() async {
    if (_uploading) return;
    final picked = await UniversalMediaPicker.pick(
      allowMultiple: true,
      allowImages: true,
      allowVideos: widget.allowVideo,
    );
    if (picked.isEmpty || !mounted) return;
    setState(() {
      _uploading = true;
      _statusMessage = 'Uploading ${picked.length} asset(s)...';
    });
    MediaLibraryItem? lastUploaded;
    for (final p in picked) {
      final item = await BinaryMediaService.uploadBytesDetailed(
        p.bytes,
        p.name,
        contentType: p.contentType,
        isVideo: p.isVideo,
      );
      lastUploaded = item;
    }
    if (!mounted) return;
    setState(() {
      _uploading = false;
      _statusMessage = null;
    });
    await _loadLibrary();
    if (!mounted) return;
    if (lastUploaded != null && lastUploaded.url.isNotEmpty) {
      _selectLibraryItem(lastUploaded);
    }
  }

  Future<void> _editItemAlt(MediaLibraryItem item) async {
    final ctrl = TextEditingController(text: item.alt);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename / Alt Text'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Descriptive alt text',
            hintText: 'e.g. 22K bridal temple necklace',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved == null || !mounted) return;
    final ok = await BinaryMediaService.updateMediaAlt(item.id, alt: saved);
    if (!mounted) return;
    if (ok) {
      await _loadLibrary();
      if (!mounted) return;
      if (_selectedUrl == item.url) {
        setState(() => _altController.text = saved.trim());
      }
    } else {
      setState(() => _statusMessage = 'Could not update asset metadata.');
    }
  }

  Future<void> _deleteLibraryItem(MediaLibraryItem item) async {
    final uses = _usageCount(item.url);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete uploaded media?'),
        content: Text(
          uses > 0
              ? 'Warning: this image is currently referenced in $uses storefront slot(s). Deleting it will break those slots until replaced.'
              : 'Remove "${item.filename}" and its generated variants from the library?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await BinaryMediaService.deleteMedia(item.id);
    if (!mounted) return;
    if (ok) {
      if (_selectedUrl == item.url) {
        setState(() {
          _selectedUrl = '';
          _thumbUrl = '';
          _mediumUrl = '';
          _largeUrl = '';
          _urlController.clear();
        });
      }
      await _loadLibrary();
    } else {
      setState(() => _statusMessage = 'Could not delete asset.');
    }
  }

  void _updateFocalFromOffset(Offset localPos, Size boxSize) {
    if (boxSize.width <= 0 || boxSize.height <= 0) return;
    setState(() {
      _focalX = (localPos.dx / boxSize.width).clamp(0.0, 1.0);
      _focalY = (localPos.dy / boxSize.height).clamp(0.0, 1.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenW = MediaQuery.of(context).size.width;
    final dialogW = (screenW - 32).clamp(300.0, 980.0);
    final isWide = dialogW >= 720;

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.photo_library_outlined, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(widget.title)),
          FilledButton.icon(
            onPressed: _uploading ? null : _uploadNewMedia,
            icon: _uploading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_upload_outlined, size: 16),
            label: Text(_uploading ? 'Uploading...' : 'Upload Image'),
          ),
        ],
      ),
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      content: SizedBox(
        width: dialogW,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_statusMessage != null) ...[
              Text(
                _statusMessage!,
                style: AppTypography.caption.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: _buildLibraryPane(context)),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: _buildFocalInspector(context)),
                ],
              )
            else ...[
              _buildLibraryPane(context),
              const SizedBox(height: 16),
              _buildFocalInspector(context),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _urlController.text.trim().isEmpty
              ? null
              : () {
                  final finalUrl = _urlController.text.trim();
                  Navigator.of(context).pop(
                    MediaPlacement(
                      url: finalUrl,
                      thumbUrl: _selectedUrl == finalUrl ? _thumbUrl : '',
                      mediumUrl: _selectedUrl == finalUrl ? _mediumUrl : '',
                      largeUrl: _selectedUrl == finalUrl ? _largeUrl : '',
                      width: _selectedUrl == finalUrl ? _width : 0,
                      height: _selectedUrl == finalUrl ? _height : 0,
                      focalX: _focalX,
                      focalY: _focalY,
                      alt: _altController.text.trim(),
                    ),
                  );
                },
          icon: const Icon(Icons.check, size: 16),
          label: const Text('Use Image'),
        ),
      ],
    );
  }

  Widget _buildLibraryPane(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, size: 18),
                  hintText: 'Search filename or alt text',
                  isDense: true,
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchController.clear();
                            _loadLibrary();
                          },
                        )
                      : null,
                ),
                onSubmitted: (_) => _loadLibrary(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Refresh library',
              onPressed: _loadLibrary,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          height: 300,
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).dividerColor),
            borderRadius: BorderRadius.circular(10),
          ),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _items.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.image_outlined, size: 36),
                          const SizedBox(height: 8),
                          Text(
                            'No uploaded images found yet.',
                            style: AppTypography.caption,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Upload an image or paste an image URL on the right.',
                            style: AppTypography.caption,
                          ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.all(8),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 145,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 0.85,
                      ),
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        final selected =
                            item.url == _selectedUrl ||
                            item.url == _urlController.text.trim();
                        final uses = _usageCount(item.url);
                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _selectLibraryItem(item),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: selected
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).dividerColor,
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(7),
                                    ),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        ProductImageTile(
                                          url: item.bestThumbUrl,
                                          fit: BoxFit.cover,
                                          decodeWidth: 290,
                                        ),
                                        if (item.width > 0 && item.height > 0)
                                          Positioned(
                                            left: 4,
                                            bottom: 4,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 4,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.black54,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                '${item.width}x${item.height}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 9,
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (uses > 0)
                                          Positioned(
                                            right: 4,
                                            top: 4,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 5,
                                                vertical: 1,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .primary,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                '$uses',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.alt.isNotEmpty
                                              ? item.alt
                                              : item.filename,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 10),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () => _editItemAlt(item),
                                        child: const Icon(
                                          Icons.edit_outlined,
                                          size: 13,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      InkWell(
                                        onTap: () => _deleteLibraryItem(item),
                                        child: const Icon(
                                          Icons.delete_outline,
                                          size: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildFocalInspector(BuildContext context) {
    final activeUrl = _urlController.text.trim();
    final alignment = Alignment(_focalX * 2 - 1, _focalY * 2 - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Focal Point & Aspect Preview',
          style: AppTypography.label.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'Tap or drag anywhere on the image to keep the key jewellery detail centered when cropped.',
          style: AppTypography.caption,
        ),
        const SizedBox(height: 8),
        AspectRatio(
          aspectRatio: widget.previewAspectRatio.clamp(0.4, 3.6),
          // AlertDialog measures its content with IntrinsicWidth
          // (dialog.dart:925). An intrinsic query whose extent is infinite
          // passes through the AspectRatio (proxy_box.dart:519 forwards
          // unless the extent is finite) to this LayoutBuilder, which throws
          // "LayoutBuilder does not support returning intrinsic dimensions."
          // This tight SizedBox answers the query instead. Layout is
          // unchanged: AspectRatio lays out its child with tight constraints
          // (proxy_box.dart:596), which clamp both numbers away.
          child: SizedBox(
            width: 420,
            height: 420 / widget.previewAspectRatio.clamp(0.4, 3.6),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final boxSize = Size(constraints.maxWidth, constraints.maxHeight);
                return GestureDetector(
                  onTapDown: (d) =>
                      _updateFocalFromOffset(d.localPosition, boxSize),
                  onPanUpdate: (d) =>
                      _updateFocalFromOffset(d.localPosition, boxSize),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (activeUrl.isEmpty)
                          Container(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest,
                            child: const Center(
                              child: Icon(Icons.crop_free, size: 36),
                            ),
                          )
                        else
                          ProductImageTile(
                            url: activeUrl,
                            fit: BoxFit.cover,
                            alignment: alignment,
                          ),
                        Positioned(
                          left: (_focalX * boxSize.width) - 12,
                          top: (_focalY * boxSize.height) - 12,
                          child: IgnorePointer(
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                                color: Colors.black38,
                              ),
                              child: const Center(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white,
                                  ),
                                  child: SizedBox(width: 6, height: 6),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Expanded, not a bare Text: this pane is only ~385px wide, and
            // the label plus the button exceed it when text is wide - under
            // the test font (Ahem: one square of fontSize per glyph) and at
            // large system text scales. Wrapping keeps the row on one line
            // of layout at production widths (the label fits at 1.0x), so
            // the visual is unchanged there.
            Expanded(
              child: Text(
                'Focus: ${(_focalX * 100).round()}% X · ${(_focalY * 100).round()}% Y',
                style: AppTypography.caption,
              ),
            ),
            TextButton(
              onPressed: () => setState(() {
                _focalX = 0.5;
                _focalY = 0.5;
              }),
              child: const Text('Center (50/50)'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _urlController,
          decoration: const InputDecoration(
            labelText: 'Image URL',
            hintText: '/api/images/... or https://...',
            isDense: true,
          ),
          onChanged: (v) => setState(() => _selectedUrl = v.trim()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _altController,
          decoration: const InputDecoration(
            labelText: 'Alt text / Caption note',
            isDense: true,
          ),
        ),
      ],
    );
  }
}
