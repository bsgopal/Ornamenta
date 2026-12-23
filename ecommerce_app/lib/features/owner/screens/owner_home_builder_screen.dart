import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:common_widgets/common_widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/business_config.dart';
import '../../../core/models/cms.dart';
import '../../../core/services/binary_media_service.dart';
import '../../../core/services/universal_media_picker.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../../widgets/editorial_showcase_box.dart';
import '../../../widgets/storefront_image_clip.dart';
import '../../config/providers/business_config_provider.dart';
import '../../home/home_layout.dart';
import '../../home/home_sections.dart';
import '../widgets/erp_data_table.dart';
import '../widgets/home_live_preview_dialog.dart';
import '../widgets/home_stock_picker_screen.dart';
import '../widgets/home_theme_studio_card.dart';
import '../widgets/media_library_picker_dialog.dart';

/// SPEC-18 "Home Builder": manage storefront sections and hero banners.
class OwnerHomeBuilderScreen extends StatefulWidget {
  const OwnerHomeBuilderScreen({super.key});

  /// Exposed for unit/widget tests asserting lazy stock-list build count.
  @visibleForTesting
  static int debugLastStockBuildCount = 0;

  @override
  State<OwnerHomeBuilderScreen> createState() => _OwnerHomeBuilderScreenState();
}

class _OwnerHomeBuilderScreenState extends State<OwnerHomeBuilderScreen> {
  final HomeStockLoader _stockLoader = HomeStockLoader();

  @override
  void initState() {
    super.initState();
    OwnerHomeBuilderScreen.debugLastStockBuildCount = 0;
  }

  /// The §6.1 standard ids — what the storefront is showing right now while
  /// the owner has not saved an order of their own.
  ///
  /// This is only a *display* fallback so the builder lists the sections a
  /// shopper currently sees. It is deliberately never written to the store on
  /// open: nothing is decided until the owner reorders or hides something.
  List<String> get _defaultIds => [
    for (final section in HomeLayout.standard().sections) section.id,
  ];

  List<String> _effectiveSectionIds(CommerceStore store) {
    final base = store.homeSectionOrder.isEmpty
        ? List<String>.of(_defaultIds)
        : List<String>.of(store.homeSectionOrder);
    for (final content in store.homeSectionContents) {
      if (!base.contains(content.sectionId)) {
        final footerIdx = base.indexOf('footer');
        if (footerIdx >= 0) {
          base.insert(footerIdx, content.sectionId);
        } else {
          base.add(content.sectionId);
        }
      }
    }
    return base;
  }

  /// Reordering is the first decision the owner makes, so the order is only
  /// persisted at that moment — merely opening the builder never saves a
  /// layout the owner did not choose.
  void _moveSection(
    CommerceStore store,
    List<String> ids,
    int index,
    int delta,
  ) {
    store.ensureHomeOrder(ids);
    store.moveHomeSection(index, delta);
  }

  void _reorderSection(CommerceStore store, List<String> ids, int oldIdx, int newIdx) {
    store.ensureHomeOrder(ids);
    store.reorderHomeSection(oldIdx, newIdx);
  }

  Future<void> _createSectionDialog() async {
    final store = context.read<CommerceStore>();
    final nameCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    var selectedTemplate = kHomeTemplateCatalog.first.id;
    var selectedBackground = 'ground';
    var selectedAspect = '16:9';
    var selectedVisibleOn = 'both';

    final confirmed = await _showDialogAndWaitForDismissal<bool>(
      (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final w = math.min(780.0, MediaQuery.of(dialogCtx).size.width - 32);
          return AlertDialog(
            title: const Text('Create New Storefront Section'),
            scrollable: true,
            content: SizedBox(
              width: w,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Section Name (for builder & eyebrow)',
                      hintText: 'e.g. Festive Kundan Editorial',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Display Heading (shown on storefront)',
                      hintText: 'e.g. Crafted for Royal Celebrations',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Choose Editorial Layout Template',
                    style: AppTypography.label.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final tpl in kHomeTemplateCatalog)
                        InkWell(
                          key: ValueKey('create-tpl-${tpl.id}'),
                          onTap: () => setDialogState(() => selectedTemplate = tpl.id),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 235,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selectedTemplate == tpl.id
                                    ? Theme.of(dialogCtx).colorScheme.primary
                                    : Theme.of(dialogCtx).dividerColor,
                                width: selectedTemplate == tpl.id ? 2 : 1,
                              ),
                              color: selectedTemplate == tpl.id
                                  ? Theme.of(dialogCtx).colorScheme.primaryContainer.withValues(alpha: 0.25)
                                  : null,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(tpl.icon, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tpl.label,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        tpl.description,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedAspect,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Aspect Ratio Lock',
                            isDense: true,
                          ),
                          items: [
                            for (final preset in kHomeAspectRatioPresets)
                              DropdownMenuItem(
                                value: preset.id,
                                child: Text(preset.label),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setDialogState(() => selectedAspect = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedBackground,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Section Background',
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(value: 'transparent', child: Text('Transparent')),
                            DropdownMenuItem(value: 'ground', child: Text('Page Ground')),
                            DropdownMenuItem(value: 'band', child: Text('Editorial Band')),
                            DropdownMenuItem(value: 'accent', child: Text('Accent Soft')),
                            DropdownMenuItem(value: 'image_blur', child: Text('Soft Image Tint')),
                          ],
                          onChanged: (v) {
                            if (v != null) setDialogState(() => selectedBackground = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedVisibleOn,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Visible On',
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(value: 'both', child: Text('Desktop & Mobile')),
                            DropdownMenuItem(value: 'desktop', child: Text('Desktop Only')),
                            DropdownMenuItem(value: 'mobile', child: Text('Mobile Only')),
                          ],
                          onChanged: (v) {
                            if (v != null) setDialogState(() => selectedVisibleOn = v);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                key: const ValueKey('create-section-confirm-btn'),
                onPressed: () => Navigator.of(dialogCtx).pop(true),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Create & Edit Content'),
              ),
            ],
          );
        },
      ),
    );

    final rawName = nameCtrl.text.trim();
    final rawTitle = titleCtrl.text.trim();
    nameCtrl.dispose();
    titleCtrl.dispose();
    if (confirmed != true || !mounted) return;

    final slugBase = (rawName.isNotEmpty ? rawName : selectedTemplate)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final createdId = store.createHomeSection(
      HomeSectionContent(
        sectionId: slugBase.isEmpty ? 'custom_section' : slugBase,
        sectionName: rawName.isNotEmpty
            ? rawName
            : kHomeTemplateCatalog
                  .where((t) => t.id == selectedTemplate)
                  .first
                  .label,
        title: rawTitle,
        templateId: selectedTemplate,
        background: selectedBackground,
        visibleOn: selectedVisibleOn,
        reveal: 'fade_rise',
        layout: HomeLayoutSpec(aspectRatio: selectedAspect),
      ),
      standardFallbackOrder: _defaultIds,
    );
    await _editSectionContent(
      createdId,
      existing: store.homeSectionContentFor(createdId),
    );
  }

  Future<void> _confirmDeleteCustomSection(String sectionId) async {
    final store = context.read<CommerceStore>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete custom section "${_titleFor(sectionId)}"?'),
        content: const Text(
          'This custom section and all of its configuration will be permanently removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete Section'),
          ),
        ],
      ),
    );
    if ((confirmed ?? false) && mounted) {
      final ok = await store.deleteHomeSection(sectionId, isBuiltIn: false);
      if (!mounted) return;
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade800,
            content: Text(
              store.lastPersistError ??
                  'Could not save section deletion. Please try again.',
            ),
          ),
        );
      }
    }
  }

  /// True while a multi-image banner upload is in flight — keeps the button
  /// from starting a second picker over the first.
  bool _uploadingBanners = false;

  /// Bulk-add promotional banners: one slide per picture, so an owner can drop
  /// a whole campaign in one go instead of building slides one at a time.
  Future<void> _uploadBannersMulti() async {
    if (_uploadingBanners) return;
    final store = context.read<CommerceStore>();
    setState(() => _uploadingBanners = true);
    try {
      final picked = await UniversalMediaPicker.pick(
        allowMultiple: true,
        allowImages: true,
        allowVideos: true,
      );
      if (picked.isEmpty) return;
      final uploaded = <HeroSlide>[];
      for (final media in picked) {
        final url = await BinaryMediaService.uploadBytes(
          media.bytes,
          media.name,
          contentType: media.contentType,
          isVideo: media.isVideo,
        );
        uploaded.add(
          HeroSlide(
            title: 'New slide',
            subtitle: 'Describe the offer',
            cta: 'Shop now',
            location: '/catalogue',
            imageUrl: url,
          ),
        );
      }
      final current = List<HeroSlide>.from(
        store.heroSlides ?? const <HeroSlide>[],
      );
      store.setHeroSlides([...current, ...uploaded]);
    } catch (error) {
      debugPrint('Bulk banner upload failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not upload the banners — nothing was added. '
              'Check the API is running, then try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingBanners = false);
    }
  }

  String _titleFor(String id) {
    switch (id) {
      case 'hero':
        return 'Hero Carousel Banners';
      case 'express':
        return 'Express Delivery Highlight Strip';
      case 'collections':
        return 'Trending Collections Showcase';
      case 'newArrivals':
        return 'Latest Arrivals Rail';
      case 'gifts':
        return 'For Everyone / Style & Gift Showcase';
      case 'services':
        return 'Signature Services & Concierge';
      case 'announcement':
        return 'Top Announcement Ribbon';
      case 'heroPromises':
        return 'Hero Trust Promises Pill';
    }
    final spaced = id
        .replaceAllMapped(
          RegExp(r'([a-z0-9])([A-Z])'),
          (m) => '${m[1]} ${m[2]}',
        )
        .replaceFirst('new Arrivals', 'New arrivals');
    return spaced[0].toUpperCase() + spaced.substring(1);
  }

  static const _formatPresets =
      <({String label, int width, int height, String shape})>[
        (label: 'Hero 16:5', width: 1600, height: 500, shape: 'rectangle'),
        (label: 'Banner 16:9', width: 1280, height: 720, shape: 'rectangle'),
        (label: 'Wide Box 1120', width: 1120, height: 520, shape: 'rectangle'),
        (label: 'Square Box 1:1', width: 720, height: 720, shape: 'square'),
        (label: 'Arch 3:4', width: 600, height: 800, shape: 'arch'),
        (label: 'Portrait 3:4', width: 600, height: 800, shape: 'rectangle'),
        (label: 'Card 4:5', width: 600, height: 750, shape: 'rectangle'),
        (label: 'Pill', width: 420, height: 720, shape: 'pill'),
        (label: 'Circle 1:1', width: 600, height: 600, shape: 'circle'),
      ];

  String _shapeLabel(String shape) => switch (shape) {
    'square' => 'Square (1:1)',
    'circle' => 'Circle',
    'arch' => 'Arch / Dome',
    'pill' => 'Pill / Capsule',
    'pentagon' => 'Pentagon Seal',
    _ => 'Rounded Rectangle',
  };

  List<HomeCustomItem> _seedCustomItemsForSection(
    String sectionId,
    CommerceStore store,
    BusinessConfig config,
  ) {
    if (sectionId == 'categories') {
      final cats = store.seedDemoData
          ? config.categories
          : store.liveCategoryNames;
      return [
        for (final cat in cats)
          HomeCustomItem(
            label: cat,
            cta: 'Shop Now',
            route: '/catalogue?category=${Uri.encodeQueryComponent(cat)}',
            imageUrl:
                store.dynamicCategories
                    .where(
                      (c) =>
                          c.name.trim().toLowerCase() ==
                              cat.trim().toLowerCase() &&
                          (c.imageUrl?.trim().isNotEmpty ?? false),
                    )
                    .map((c) => c.imageUrl!)
                    .firstOrNull ??
                '',
          ),
      ];
    }
    if (sectionId == 'collections') {
      return [
        for (final c in store.collections.where((c) => c.visible))
          HomeCustomItem(
            label: c.name,
            cta: 'Shop Now',
            route: c.route,
            imageUrl: c.imageUrl,
          ),
      ];
    }
    if (sectionId == 'occasion') {
      return [
        for (final (label, _, route) in ShopByOccasion.occasions)
          HomeCustomItem(label: label, cta: 'Shop Now', route: route),
      ];
    }
    if (sectionId == 'metal') {
      return [
        for (final (name, _) in ShopByMetal.metals)
          HomeCustomItem(
            label: name,
            cta: 'Shop Now',
            route: catalogueLocation(metal: name),
          ),
      ];
    }
    if (sectionId == 'gifts' && store.seedDemoData) {
      return [
        for (final name in const ['Earrings', 'Pendants', 'Necklaces', 'Rings'])
          HomeCustomItem(
            label: name,
            cta: 'Shop Now',
            group: 'For Her',
            route: '/catalogue?category=${Uri.encodeQueryComponent(name)}',
          ),
        for (final name in const [
          'Signet Ring',
          'Bangles & Bracelets',
          'Gold Coins & Bars',
          'Solitaire',
        ])
          HomeCustomItem(
            label: name,
            cta: 'Shop Now',
            group: 'For Him',
            route: '/catalogue?category=${Uri.encodeQueryComponent(name)}',
          ),
      ];
    }
    return const [];
  }

  String _mediaFormatBadge(String url) {
    final cleaned = url.split('?').first.trim().toLowerCase();
    final dot = cleaned.lastIndexOf('.');
    if (dot != -1 && dot < cleaned.length - 1) {
      final ext = cleaned.substring(dot + 1).toUpperCase();
      if (ext.length <= 5) return ext;
    }
    return 'MEDIA';
  }

  Widget _buildImageFormatConfigurator({
    required BuildContext dialogContext,
    required String imageUrl,
    required String fallbackImageUrl,
    required String imageShape,
    required String imageFit,
    required double previewWidth,
    required double previewHeight,
    required ValueChanged<String> onShapeChanged,
    required ValueChanged<String> onFitChanged,
    required void Function(int width, int height, String shape) onPresetApplied,
  }) {
    final effectiveUrl = imageUrl.trim().isNotEmpty
        ? imageUrl.trim()
        : fallbackImageUrl.trim();
    final boxFit = imageFit == 'contain' ? BoxFit.contain : BoxFit.cover;
    final ratio = previewHeight > 0
        ? (previewWidth / previewHeight).clamp(0.45, 4.0)
        : 16 / 9;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(dialogContext).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(dialogContext).colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.aspect_ratio, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Media Format, Aspect Ratio & Framing',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppPalette.goldLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'PNG · JPG · WEBP · GIF · AVIF · SVG · MP4 · WEBM',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.goldDark,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Quick Format Presets',
            style: AppTypography.caption.copyWith(color: AppPalette.textMuted),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final preset in _formatPresets)
                ActionChip(
                  label: Text(
                    preset.label,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      onPresetApplied(preset.width, preset.height, preset.shape),
                ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final shapeDropdown = DropdownButtonFormField<String>(
                initialValue: normalizeStorefrontShape(imageShape),
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Frame shape',
                  isDense: true,
                ),
                items: [
                  for (final shape in storefrontShapeValues)
                    DropdownMenuItem(
                      value: shape,
                      child: Text(_shapeLabel(shape)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) onShapeChanged(value);
                },
              );
              final fitDropdown = DropdownButtonFormField<String>(
                initialValue: imageFit,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Image scaling fit',
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'cover',
                    child: Text('Fill frame cleanly (cover)'),
                  ),
                  DropdownMenuItem(
                    value: 'contain',
                    child: Text('Transparent / Cutout fit (contain)'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) onFitChanged(value);
                },
              );
              if (constraints.maxWidth < 380) {
                return Column(
                  children: [
                    shapeDropdown,
                    const SizedBox(height: 8),
                    fitDropdown,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: shapeDropdown),
                  const SizedBox(width: 10),
                  Expanded(child: fitDropdown),
                ],
              );
            },
          ),
          if (effectiveUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Live Format Preview (${previewWidth.toInt()} × ${previewHeight.toInt()} · $imageShape · $imageFit)',
              style: AppTypography.caption.copyWith(color: AppPalette.textMuted),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 190),
              child: Center(
                child: AspectRatio(
                  aspectRatio: ratio,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const RadialGradient(
                            center: Alignment.center,
                            radius: 0.85,
                            colors: [Color(0xFFFAF5EC), Color(0xFFEFE3CB)],
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: StorefrontImageClip(
                          shape: imageShape,
                          child: ProductImageTile(
                            url: effectiveUrl,
                            fit: boxFit,
                            placeholderColor: Colors.transparent,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _mediaFormatBadge(effectiveUrl),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionReorderRow(
    BuildContext context,
    CommerceStore store,
    List<String> ids,
    int index,
  ) {
    final id = ids[index];
    final content = store.homeSectionContentFor(id);
    final customName = content?.sectionName.trim() ?? '';
    final visible = !store.homeSectionHidden.contains(id);
    final isBuiltIn = _defaultIds.contains(id);
    final templateLabel = content != null && content.templateId.isNotEmpty
        ? kHomeTemplateCatalog
              .where((t) => t.id == content.templateId)
              .map((t) => t.label)
              .firstOrNull ??
            content.templateId
        : null;
    final usingThemeDefault =
        content == null ||
        (content.templateId.isEmpty &&
            content.tokensOverride == null &&
            content.background == 'transparent');
    final mode = switch (content?.displayMode) {
      'banner' => 'Promotion only',
      'promotion' => 'Section + promotion',
      'products' => 'Selected products',
      _ => 'Built-in / Template',
    };
    final deviceLabel = switch (content?.visibleOn ?? 'both') {
      'desktop' => 'Desktop only',
      'mobile' => 'Mobile only',
      _ => 'Desktop + Mobile',
    };

    final compactLayout = MediaQuery.sizeOf(context).width < 760;
    final headerContent = Row(
      children: [
        ReorderableDragStartListener(
          index: index,
          child: const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Icon(Icons.drag_indicator, color: AppPalette.textMuted),
          ),
        ),
        SizedBox(
          width: 24,
          child: Text(
            '${index + 1}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                customName.isEmpty ? _titleFor(id) : customName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 3),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _statusBadge(
                    context,
                    templateLabel ?? mode,
                    highlight: templateLabel != null,
                  ),
                  if (!isBuiltIn)
                    _statusBadge(context, 'Custom ID: $id', highlight: true),
                  if (usingThemeDefault)
                    _statusBadge(context, 'Using theme default'),
                  if ((content?.productIds.length ?? 0) > 0)
                    _statusBadge(
                      context,
                      '${content!.productIds.length} items',
                    ),
                  _statusBadge(context, deviceLabel),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    final actionControls = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 2,
      runSpacing: 2,
      children: [
        Switch(
          value: visible,
          onChanged: (value) => store.setHomeSectionVisible(id, value),
        ),
        IconButton(
          tooltip: 'Move up',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.keyboard_arrow_up),
          onPressed:
              index == 0 || id == 'footer' || ids[index - 1] == 'footer'
              ? null
              : () => _moveSection(store, ids, index, -1),
        ),
        IconButton(
          tooltip: 'Move down',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.keyboard_arrow_down),
          onPressed:
              index == ids.length - 1 ||
                  id == 'footer' ||
                  ids[index + 1] == 'footer'
              ? null
              : () => _moveSection(store, ids, index, 1),
        ),
        IconButton(
          key: ValueKey('home-section-edit-$id'),
          tooltip: 'Edit section',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => _editSectionContent(id, existing: content),
        ),
        if (id != 'footer')
          IconButton(
            key: ValueKey('home-section-duplicate-$id'),
            tooltip: 'Duplicate section',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.copy_all_outlined),
            onPressed: () => store.duplicateHomeSection(
              id,
              standardFallbackOrder: _defaultIds,
            ),
          ),
        IconButton(
          key: ValueKey('home-section-delete-$id'),
          tooltip: visible ? 'Hide section' : 'Restore section',
          visualDensity: VisualDensity.compact,
          icon: Icon(
            visible
                ? Icons.visibility_off_outlined
                : Icons.restore_outlined,
          ),
          onPressed: () => _confirmSectionRemoval(id, visible: visible),
        ),
        if (!isBuiltIn)
          IconButton(
            key: ValueKey('home-section-remove-$id'),
            tooltip: 'Delete custom section',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDeleteCustomSection(id),
          )
        else if (content != null)
          IconButton(
            key: ValueKey('home-section-delete-content-$id'),
            tooltip: 'Remove custom content',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.layers_clear_outlined),
            onPressed: () => _confirmRemoveSectionContent(id),
          ),
      ],
    );

    return Container(
      key: ValueKey('home-section-row-$id'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppPalette.border),
      ),
      child: compactLayout
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                headerContent,
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: actionControls,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: headerContent),
                const SizedBox(width: 8),
                actionControls,
              ],
            ),
    );
  }

  Widget _statusBadge(
    BuildContext context,
    String text, {
    bool highlight = false,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: highlight
          ? AppPalette.goldLight
          : Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w600,
        color: highlight
            ? AppPalette.goldDark
            : Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );


  DataRow _slideDataRow(
    CommerceStore store,
    List<HeroSlide> slides,
    int index,
  ) {
    final slide = slides[index];
    final productName = store.shopProducts
        .where((product) => product.id == slide.productId)
        .firstOrNull
        ?.name;
    final collectionName = store.collectionById(slide.collectionId)?.name;
    final destination = collectionName != null
        ? '${slide.cta} â†’ $collectionName'
        : productName != null
        ? '${slide.cta} â†’ $productName'
        : '${slide.cta} â†’ ${slide.location}';
    return DataRow(
      key: ValueKey('hero-slide-row-${slide.title}-$index'),
      cells: [
        DataCell(Text('${index + 1}')),
        DataCell(
          SizedBox(
            width: 220,
            child: Text(
              slide.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        DataCell(
          SizedBox(
            width: 260,
            child: Text(
              destination,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        DataCell(
          Text(
            '${slide.maxWidth} Ã— ${slide.desktopHeight} / ${slide.mobileHeight}px',
          ),
        ),
        DataCell(
          Switch(
            value: slide.enabled,
            onChanged: (enabled) => _updateSlide(
              index,
              (current) => current.copyWith(enabled: enabled),
            ),
          ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Move up',
                icon: const Icon(Icons.keyboard_arrow_up),
                onPressed: index == 0 ? null : () => _moveSlide(index, -1),
              ),
              IconButton(
                tooltip: 'Move down',
                icon: const Icon(Icons.keyboard_arrow_down),
                onPressed: index == slides.length - 1
                    ? null
                    : () => _moveSlide(index, 1),
              ),
              IconButton(
                key: ValueKey('hero-edit-$index'),
                tooltip: 'Edit banner',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _editSlide(index),
              ),
              IconButton(
                key: ValueKey('hero-delete-${slide.title}'),
                tooltip: 'Delete banner',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _removeSlide(index),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final config = context.watch<BusinessConfigProvider>().config;
    final ids = _effectiveSectionIds(store);
    final slides =
        store.heroSlides ??
        (store.seedDemoData ? defaultHeroSlides(config) : const <HeroSlide>[]);

    return Scaffold(
      appBar: AppBarWidget(
        title: 'Home Builder',
        centerTitle: false,
        actions: [
          IconButton(
            key: const ValueKey('home-builder-media-library-btn'),
            tooltip: 'Media Library',
            icon: const Icon(Icons.photo_library_outlined),
            onPressed: () =>
                MediaLibraryPickerDialog.pick(context, store: store),
          ),
          IconButton(
            key: const ValueKey('home-builder-live-preview-btn'),
            tooltip: 'Live Preview',
            icon: const Icon(Icons.visibility_outlined),
            onPressed: () => HomeLivePreviewDialog.show(context),
          ),
          IconButton(
            key: const ValueKey('home-builder-create-section-btn'),
            tooltip: 'New Section',
            icon: const Icon(Icons.add_box_outlined),
            onPressed: _createSectionDialog,
          ),
          IconButton(
            tooltip: 'Reset home page',
            icon: const Icon(Icons.restart_alt_outlined),
            onPressed: _confirmReset,
          ),
        ],
      ),
      body: ListView(
        padding: Responsive.padding(context),
        children: [
          Text(
            'Reorder, create, duplicate, or customize every storefront band, announcement ribbon, '
            'editorial template, theme token preset, and hero banner. Changes sync '
            'immediately to the live customer storefront.',
            style: AppTypography.bodyMuted.copyWith(height: 1.6),
          ),
          const SizedBox(height: AppSpacing.md),
          const HomeThemeStudioCard(),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text('Sections (${ids.length})', style: AppTypography.eyebrow),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => HomeLivePreviewDialog.show(
                      context,
                      initialMobile: true,
                    ),
                    icon: const Icon(Icons.smartphone_outlined, size: 16),
                    label: const Text('Preview Mobile 375px'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _createSectionDialog,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Add Section from Template'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: ids.length,
            onReorder: (oldIndex, newIndex) =>
                _reorderSection(store, ids, oldIndex, newIndex),
            itemBuilder: (ctx, index) =>
                _sectionReorderRow(ctx, store, ids, index),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Promotional banners', style: AppTypography.eyebrow),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Decide what shoppers see in the full-width banner carousel here: '
            'set the headline, supporting text, button, and destination. '
            'Feature a collection or product, or use a custom route and image.',
            style: AppTypography.bodyMuted.copyWith(height: 1.5),
          ),
          const SizedBox(height: AppSpacing.sm),
          ErpDataTable(
            minWidth: 1040,
            emptyMessage: 'No promotional banners have been added.',
            columns: const [
              DataColumn(label: Text('Order')),
              DataColumn(label: Text('Banner')),
              DataColumn(label: Text('Destination')),
              DataColumn(label: Text('Format')),
              DataColumn(label: Text('Visibility')),
              DataColumn(label: Text('Actions')),
            ],
            rows: [
              for (var index = 0; index < slides.length; index++)
                _slideDataRow(store, slides, index),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () => _editSlide(
                  -1,
                  seed: const HeroSlide(
                    title: 'New slide',
                    subtitle: 'Describe the offer',
                    cta: 'Shop now',
                    location: '/catalogue',
                  ),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Add promotional banner'),
              ),
              OutlinedButton.icon(
                onPressed: _uploadingBanners ? null : _uploadBannersMulti,
                icon: _uploadingBanners
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.upload_file),
                label: Text(
                  _uploadingBanners ? 'Uploading' : 'Upload multiple banners',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppPalette.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Header Announcement & Hero Promises',
                        style: AppTypography.subtitle.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Customize top ribbon text, diamond quality promises pill, and express strip.',
                        style: AppTypography.caption.copyWith(
                          color: AppPalette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _editSectionContent(
                          'announcement',
                          existing: store.homeSectionContentFor('announcement'),
                        ),
                        icon: const Icon(Icons.campaign_outlined, size: 17),
                        label: const Text('Top Announcement'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _editSectionContent(
                          'heroPromises',
                          existing: store.homeSectionContentFor('heroPromises'),
                        ),
                        icon: const Icon(Icons.verified_outlined, size: 17),
                        label: const Text('Hero Trust Promises'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Trending collections imagery & titles', style: AppTypography.eyebrow),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Upload portrait/square artwork (PNG, JPG, WebP, GIF, AVIF, MP4), rename titles, '
            'or toggle collection visibility on the customer showcase.',
            style: AppTypography.bodyMuted.copyWith(height: 1.5),
          ),
          const SizedBox(height: AppSpacing.sm),
          ErpDataTable(
            minWidth: 920,
            emptyMessage: 'No collections created yet.',
            columns: const [
              DataColumn(label: Text('Collection')),
              DataColumn(label: Text('Route')),
              DataColumn(label: Text('Artwork')),
              DataColumn(label: Text('Visible')),
              DataColumn(label: Text('Edit')),
            ],
            rows: [
              for (final collection in store.collections)
                DataRow(
                  cells: [
                    DataCell(
                      Text(
                        collection.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    DataCell(Text(collection.route)),
                    DataCell(
                      collection.imageUrl.trim().isEmpty
                          ? const Text(
                              'Auto from catalogue',
                              style: TextStyle(color: AppPalette.textMuted),
                            )
                          : SizedBox(
                              width: 48,
                              height: 48,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: ProductImageTile(
                                  url: collection.imageUrl,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                    ),
                    DataCell(
                      Switch(
                        value: collection.visible,
                        onChanged: (v) => store.upsertCollection(
                          collection.copyWith(visible: v),
                        ),
                      ),
                    ),
                    DataCell(
                      IconButton(
                        tooltip: 'Edit collection artwork & name',
                        icon: const Icon(Icons.image_outlined),
                        onPressed: () => _editCollectionMedia(collection),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSectionRemoval(
    String sectionId, {
    required bool visible,
  }) async {
    final store = context.read<CommerceStore>();
    if (!visible) {
      store.setHomeSectionVisible(sectionId, true);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Remove ${_titleFor(sectionId)} from storefront?'),
        content: const Text(
          'This section will no longer appear on the live storefront. '
          'Its saved custom content is kept and will be there if you restore it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove section'),
          ),
        ],
      ),
    );
    if ((confirmed ?? false) && mounted) {
      store.setHomeSectionVisible(sectionId, false);
    }
  }

  Future<void> _confirmRemoveSectionContent(String sectionId) async {
    final store = context.read<CommerceStore>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove section content?'),
        content: const Text(
          'The section will return to its built-in storefront content.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if ((confirmed ?? false) && mounted) {
      store.removeHomeSectionContent(sectionId);
    }
  }

  Widget _emojiField(
    BuildContext context,
    TextEditingController controller,
    String label, {
    int? minLines,
    int? maxLines,
  }) => TextField(
    controller: controller,
    minLines: minLines,
    maxLines: maxLines,
    style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
    decoration: InputDecoration(
      labelText: label,
      suffixIcon: IconButton(
        tooltip: 'Insert emoji',
        icon: const Icon(Icons.emoji_emotions_outlined),
        onPressed: () => _insertEmoji(context, controller),
      ),
    ),
  );

  Future<void> _insertEmoji(
    BuildContext context,
    TextEditingController controller,
  ) async {
    const emojis = [
      '\u{2728}',
      '\u{1F48E}',
      '\u{1F48D}',
      '\u{1F451}',
      '\u{1F381}',
      '\u{1F338}',
      '\u{2764}\u{FE0F}',
      '\u{1FAB7}',
      '\u{1F6CD}\u{FE0F}',
      '\u{1F31F}',
      '\u{1F389}',
      '\u{1F4AB}',
      '\u{1F525}',
      '\u{1F942}',
      '\u{1F98B}',
      '\u{1F339}',
      '\u{1F380}',
      '\u{1F490}',
    ];
    final emoji = await showModalBottomSheet<String>(
      context: context,
      builder: (pickerContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: GridView.count(
            shrinkWrap: true,
            crossAxisCount: 6,
            children: [
              for (final value in emojis)
                IconButton(
                  tooltip: value,
                  onPressed: () => Navigator.of(pickerContext).pop(value),
                  icon: Text(value, style: const TextStyle(fontSize: 24)),
                ),
            ],
          ),
        ),
      ),
    );
    if (emoji == null || !mounted) return;
    final value = controller.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    final start = selection.start;
    final end = selection.end;
    controller.value = TextEditingValue(
      text: value.text.replaceRange(start, end, emoji),
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  Future<T?> _showDialogAndWaitForDismissal<T>(WidgetBuilder builder) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<T>(
      context: context,
      builder: builder,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      barrierColor:
          Theme.of(context).dialogTheme.barrierColor ?? Colors.black54,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    );
    final result = await navigator.push<T>(route);
    await route.completed;
    return result;
  }

  Future<void> _editSectionContent(
    String sectionId, {
    HomeSectionContent? existing,
  }) async {
    final store = context.read<CommerceStore>();
    final erpStore = context.read<ErpStore?>();
    List<HomeStockOption>? stockOptions;
    var legacyMigrated = false;
    final nameController = TextEditingController(
      text: existing?.sectionName.isNotEmpty == true
          ? existing!.sectionName
          : _titleFor(sectionId),
    );
    final titleController = TextEditingController(text: existing?.title ?? '');
    final eyebrowController = TextEditingController(
      text: existing?.eyebrow ?? '',
    );
    final bodyController = TextEditingController(text: existing?.body ?? '');
    final ctaController = TextEditingController(text: existing?.cta ?? '');
    final routeController = TextEditingController(text: existing?.route ?? '');
    final imageController = TextEditingController(
      text: existing?.imageUrl ?? '',
    );
    final imageWidthController = TextEditingController(
      text: (existing?.imageWidth ?? 1200).toString(),
    );
    final imageHeightController = TextEditingController(
      text: (existing?.imageHeight ?? 500).toString(),
    );
    var productIds = Set<String>.from(existing?.productIds ?? const []);
    var displayMode = existing?.displayMode ?? 'default';

    List<HomeStockOption> ensureStockLoaded() {
      final loaded = _stockLoader.load(store, erpStore);
      stockOptions = loaded;
      if (!legacyMigrated) {
        HomeStockLoader.migrateLegacyIds(productIds, loaded);
        legacyMigrated = true;
      }
      OwnerHomeBuilderScreen.debugLastStockBuildCount =
          _stockLoader.debugBuildCount;
      return loaded;
    }

    OwnerHomeBuilderScreen.debugLastStockBuildCount =
        _stockLoader.debugBuildCount;
    if (displayMode == 'products') {
      ensureStockLoaded();
    }
    var cardStyle = existing?.cardStyle ?? 'default';
    var boxArrangement = existing?.boxArrangement ?? 'equal_row';
    var desktopColumns = existing?.desktopColumns ?? 4;
    var mobileColumns = existing?.mobileColumns ?? 2;
    var showPriceOnEditorial = existing?.showPriceOnEditorial ?? true;
    var previewMobile = false;
    var imageShape = normalizeStorefrontShape(existing?.imageShape);
    var imageFit = existing?.imageFit ?? 'cover';
    var themeFormat = existing?.themeFormat ?? 'default';
    var frameFormat = existing?.productFrameFormat ?? 'square';
    var frameSize = existing?.productFrameSize ?? 'standard';
    var frameEffect = existing?.productFrameEffect ?? 'none';
    var templateId = existing?.templateId ?? '';
    var layoutSpec = existing?.layout ?? const HomeLayoutSpec();
    var sectionMedia = existing?.media ??
        BreakpointMediaPair(
          desktop: MediaPlacement(url: existing?.imageUrl ?? ''),
        );
    var background = existing?.background ?? 'transparent';
    var alignment = existing?.alignment ?? 'left';
    var headerAlign = existing?.headerAlign ?? '';
    var hideWhenEmpty = existing?.hideWhenEmpty ?? true;
    var reveal = existing?.reveal ?? 'none';
    var visibleOn = existing?.visibleOn ?? 'both';
    var customItems = List<HomeCustomItem>.from(
      existing?.customItems ?? const [],
    );
    var giftPreviewGroup = 'For Her';
    var uploading = false;
    const supportsCustomItems = true;
    final config = context.read<BusinessConfigProvider>().config;
    final defaultSeedItems = _seedCustomItemsForSection(sectionId, store, config);
    // Multi-image section banners: [imageUrls] is everything the owner has
    // attached, [imageController] stays the single primary slot for the URL
    // field and for older rows that only ever stored one picture.
    var imageUrls = List<String>.from(existing?.imageUrls ?? const []);

    final result = await _showDialogAndWaitForDismissal<String>(
      (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final showBanner =
              displayMode == 'banner' || displayMode == 'promotion';
          final dimensionsValid =
              !showBanner ||
              (_validDimension(imageWidthController.text, 200, 1920) &&
                  _validDimension(imageHeightController.text, 120, 1200));
          final canSave =
              (displayMode != 'products' || productIds.isNotEmpty) &&
              dimensionsValid;
          final viewport = MediaQuery.of(dialogContext).size;
          final maxDialogWidth = math.max(
            280.0,
            math.min(920.0, viewport.width - 24),
          );
          final maxDialogHeight = math.max(
            320.0,
            math.min(860.0, viewport.height * 0.88),
          );
          return Dialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 20,
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxDialogWidth.toDouble(),
                maxHeight: maxDialogHeight.toDouble(),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                    child: Text(
                      'Edit ${_titleFor(sectionId)} section',
                      style: Theme.of(dialogContext).textTheme.headlineSmall,
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView(
                      key: ValueKey('home-edit-section-scroll-$sectionId'),
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                      children: [
                  _emojiField(dialogContext, nameController, 'Section name'),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: displayMode,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Storefront content',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'default',
                        child: Text('Built-in section'),
                      ),
                      DropdownMenuItem(
                        value: 'promotion',
                        child: Text('Built-in section + promotion'),
                      ),
                      DropdownMenuItem(
                        value: 'banner',
                        child: Text('Promotion only'),
                      ),
                      DropdownMenuItem(
                        value: 'products',
                        child: Text('Selected products'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          displayMode = value;
                          if (value == 'products') {
                            ensureStockLoaded();
                          }
                        });
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<String>(
                    initialValue: frameFormat,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Product frame format',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'square',
                        child: Text(
                          'Square · 1:1 (consistent storefront tile)',
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => frameFormat = value);
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: frameSize,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Product frame size',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'compact',
                              child: Text('Compact'),
                            ),
                            DropdownMenuItem(
                              value: 'standard',
                              child: Text('Standard'),
                            ),
                            DropdownMenuItem(
                              value: 'large',
                              child: Text('Large'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setDialogState(() => frameSize = value);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: frameEffect,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Product frame effect',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'none',
                              child: Text('Clean'),
                            ),
                            DropdownMenuItem(
                              value: 'border',
                              child: Text('Fine border'),
                            ),
                            DropdownMenuItem(
                              value: 'shadow',
                              child: Text('Soft shadow'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setDialogState(() => frameEffect = value);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _emojiField(dialogContext, titleController, 'Heading'),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: eyebrowController,
                    style: TextStyle(
                      color: Theme.of(dialogContext).colorScheme.onSurface,
                    ),
                    decoration: const InputDecoration(
                      labelText:
                          'Tracked Eyebrow Label (optional — leave blank for none)',
                      hintText: 'e.g. SIGNATURE SERIES',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _emojiField(
                    dialogContext,
                    bodyController,
                    'Supporting text',
                    minLines: 2,
                    maxLines: 4,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _emojiField(
                    dialogContext,
                    ctaController,
                    'Button label (optional)',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: routeController,
                    style: TextStyle(
                      color: Theme.of(dialogContext).colorScheme.onSurface,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Target route (optional)',
                      hintText: '/catalogue',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: themeFormat,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Section theme palette',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: 'default',
                        child: Text('Storefront Default Luxury Palette'),
                      ),
                      for (final format in BannerThemeFormat.values)
                        DropdownMenuItem(
                          value: format.name,
                          child: Text(format.label),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => themeFormat = value);
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Theme.of(dialogContext).colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Theme.of(dialogContext).dividerColor,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.auto_awesome_outlined, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Editorial Layout Template, Art Direction & Framing (v2)',
                                style: AppTypography.subtitle.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: templateId.isEmpty
                                    ? Theme.of(dialogContext).colorScheme.surfaceContainerHighest
                                    : AppPalette.goldLight,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                templateId.isEmpty
                                    ? 'Using theme default'
                                    : templateId,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: templateId.isEmpty
                                      ? Theme.of(dialogContext).colorScheme.onSurfaceVariant
                                      : AppPalette.goldDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          key: const ValueKey('section-template-dropdown'),
                          initialValue: kHomeTemplateCatalog.any((t) => t.id == templateId)
                              ? templateId
                              : '',
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Layout Template',
                            isDense: true,
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('Built-in Section Layout (Default)'),
                            ),
                            for (final tpl in kHomeTemplateCatalog)
                              DropdownMenuItem(
                                value: tpl.id,
                                child: Text('${tpl.label} — ${tpl.description}'),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setDialogState(() => templateId = v);
                          },
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            SizedBox(
                              width: 170,
                              child: DropdownButtonFormField<String>(
                                initialValue: layoutSpec.aspectRatio,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Aspect Ratio Lock',
                                  isDense: true,
                                ),
                                items: [
                                  for (final p in kHomeAspectRatioPresets)
                                    DropdownMenuItem(
                                      value: p.id,
                                      child: Text(p.label),
                                    ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setDialogState(
                                      () => layoutSpec = layoutSpec.copyWith(aspectRatio: v),
                                    );
                                  }
                                },
                              ),
                            ),
                            SizedBox(
                              width: 170,
                              child: DropdownButtonFormField<String>(
                                initialValue: background,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Background Surface',
                                  isDense: true,
                                ),
                                items: const [
                                  DropdownMenuItem(value: 'transparent', child: Text('Transparent')),
                                  DropdownMenuItem(value: 'ground', child: Text('Page Ground')),
                                  DropdownMenuItem(value: 'band', child: Text('Editorial Band')),
                                  DropdownMenuItem(value: 'accent', child: Text('Accent Soft')),
                                  DropdownMenuItem(value: 'image_blur', child: Text('Image Soft Tint')),
                                ],
                                onChanged: (v) {
                                  if (v != null) setDialogState(() => background = v);
                                },
                              ),
                            ),
                            SizedBox(
                              width: 170,
                              child: DropdownButtonFormField<String>(
                                initialValue: visibleOn,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Device Visibility',
                                  isDense: true,
                                ),
                                items: const [
                                  DropdownMenuItem(value: 'both', child: Text('Desktop & Mobile')),
                                  DropdownMenuItem(value: 'desktop', child: Text('Desktop Only')),
                                  DropdownMenuItem(value: 'mobile', child: Text('Mobile Only')),
                                ],
                                onChanged: (v) {
                                  if (v != null) setDialogState(() => visibleOn = v);
                                },
                              ),
                            ),
                            SizedBox(
                              width: 150,
                              child: DropdownButtonFormField<String>(
                                initialValue: reveal,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Scroll Reveal Motion',
                                  isDense: true,
                                ),
                                items: const [
                                  DropdownMenuItem(value: 'none', child: Text('Instant')),
                                  DropdownMenuItem(value: 'fade_rise', child: Text('Fade & Rise')),
                                  DropdownMenuItem(value: 'fade_scale', child: Text('Fade & Scale')),
                                ],
                                onChanged: (v) {
                                  if (v != null) setDialogState(() => reveal = v);
                                },
                              ),
                            ),
                            SizedBox(
                              width: 145,
                              child: DropdownButtonFormField<String>(
                                initialValue: layoutSpec.textPosition,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Copy Placement',
                                  isDense: true,
                                ),
                                items: const [
                                  DropdownMenuItem(value: 'overlay', child: Text('Overlay on image')),
                                  DropdownMenuItem(value: 'below', child: Text('Below image')),
                                  DropdownMenuItem(value: 'side', child: Text('Side-by-side')),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setDialogState(
                                      () => layoutSpec = layoutSpec.copyWith(textPosition: v),
                                    );
                                  }
                                },
                              ),
                            ),
                            SizedBox(
                              width: 135,
                              child: DropdownButtonFormField<String>(
                                initialValue: alignment,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Text Alignment',
                                  isDense: true,
                                ),
                                items: const [
                                  DropdownMenuItem(value: 'left', child: Text('Left')),
                                  DropdownMenuItem(value: 'center', child: Text('Center')),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setDialogState(() {
                                      alignment = v;
                                      layoutSpec = layoutSpec.copyWith(textAlign: v);
                                    });
                                  }
                                },
                              ),
                            ),
                            SizedBox(
                              width: 155,
                              child: DropdownButtonFormField<String>(
                                initialValue: headerAlign,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Heading Align',
                                  isDense: true,
                                ),
                                items: const [
                                  DropdownMenuItem(value: '', child: Text('Auto (Unified)')),
                                  DropdownMenuItem(value: 'left', child: Text('Left Aligned')),
                                  DropdownMenuItem(value: 'center', child: Text('Centered')),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setDialogState(() => headerAlign = v);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Scrim overlay strength: ${layoutSpec.scrimStrength}%',
                                style: AppTypography.caption,
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Slider(
                                min: 0,
                                max: 100,
                                divisions: 20,
                                value: layoutSpec.scrimStrength.toDouble(),
                                onChanged: (v) => setDialogState(
                                  () => layoutSpec = layoutSpec.copyWith(
                                    scrimStrength: v.round(),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            FilterChip(
                              label: const Text('Hide section when empty'),
                              selected: hideWhenEmpty,
                              onSelected: (v) => setDialogState(
                                () => hideWhenEmpty = v,
                              ),
                            ),
                            FilterChip(
                              label: const Text('Ken Burns slow pan'),
                              selected: layoutSpec.kenBurns,
                              onSelected: (v) => setDialogState(
                                () => layoutSpec = layoutSpec.copyWith(kenBurns: v),
                              ),
                            ),
                            FilterChip(
                              label: const Text('Smart Focal Crop'),
                              selected: layoutSpec.smartCrop,
                              onSelected: (v) => setDialogState(
                                () => layoutSpec = layoutSpec.copyWith(smartCrop: v),
                              ),
                            ),
                            FilterChip(
                              label: const Text('Show CTA'),
                              selected: layoutSpec.showCta,
                              onSelected: (v) => setDialogState(
                                () => layoutSpec = layoutSpec.copyWith(showCta: v),
                              ),
                            ),
                            FilterChip(
                              label: const Text('Show Badges'),
                              selected: layoutSpec.showBadge,
                              onSelected: (v) => setDialogState(
                                () => layoutSpec = layoutSpec.copyWith(showBadge: v),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await MediaLibraryPickerDialog.pick(
                                  dialogContext,
                                  store: store,
                                  initialPlacement: sectionMedia.desktop.hasUrl
                                      ? sectionMedia.desktop
                                      : MediaPlacement(url: imageController.text.trim()),
                                  previewAspectRatio:
                                      aspectRatioValueFor(layoutSpec.aspectRatio) ?? (16 / 9),
                                  title: 'Desktop Image & Focal Point',
                                );
                                if (picked != null && dialogContext.mounted) {
                                  setDialogState(() {
                                    sectionMedia = sectionMedia.copyWith(desktop: picked);
                                    imageController.text = picked.url;
                                    layoutSpec = layoutSpec.copyWith(
                                      focalPointX: picked.focalX,
                                      focalPointY: picked.focalY,
                                    );
                                  });
                                }
                              },
                              icon: const Icon(Icons.desktop_windows_outlined, size: 16),
                              label: Text(
                                sectionMedia.desktop.hasUrl
                                    ? 'Desktop Image (${(sectionMedia.desktop.focalX * 100).round()}%, ${(sectionMedia.desktop.focalY * 100).round()}%)'
                                    : 'Pick Desktop Image + Focal',
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await MediaLibraryPickerDialog.pick(
                                  dialogContext,
                                  store: store,
                                  initialPlacement: sectionMedia.mobile ?? sectionMedia.desktop,
                                  previewAspectRatio:
                                      aspectRatioValueFor(layoutSpec.aspectRatio) ?? (4 / 5),
                                  title: 'Mobile Art-Direction Override',
                                );
                                if (picked != null && dialogContext.mounted) {
                                  setDialogState(() {
                                    sectionMedia = sectionMedia.copyWith(mobile: picked);
                                  });
                                }
                              },
                              icon: const Icon(Icons.smartphone_outlined, size: 16),
                              label: Text(
                                (sectionMedia.mobile?.hasUrl ?? false)
                                    ? 'Mobile Image (${(sectionMedia.mobile!.focalX * 100).round()}%, ${(sectionMedia.mobile!.focalY * 100).round()}%)'
                                    : 'Pick Mobile Override (optional)',
                              ),
                            ),
                            if (sectionMedia.mobile?.hasUrl ?? false)
                              TextButton.icon(
                                onPressed: () => setDialogState(() {
                                  sectionMedia = sectionMedia.copyWith(clearMobile: true);
                                }),
                                icon: const Icon(Icons.close, size: 15),
                                label: const Text('Clear mobile'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (supportsCustomItems) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4FAF9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFDDE7E6)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.dashboard_customize_outlined,
                                size: 18,
                                color: Color(0xFF0D5C58),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Design Section · Card Format & Multi-Shape Box',
                                  style: AppTypography.subtitle.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF3E2914),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Control card UI (Trending Editorial vs Product Detail vs 1–5 Image Multi-Shape Box), '
                            'container widths, per-image shapes, and responsive mobile fit.',
                            style: AppTypography.caption.copyWith(
                              color: AppPalette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          DropdownButtonFormField<String>(
                            initialValue: cardStyle,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Section Card / Box Presentation',
                              isDense: true,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'default',
                                child: Text(
                                  'Storefront Default (Editorial Trending UI for Categories & Arrivals)',
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'editorial_trending',
                                child: Text(
                                  'Editorial Trending Cards (Photo + Title + "Shop Now" Pill)',
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'box_collage',
                                child: Text(
                                  'Single Container Box (Up to 4–5 Mixed Shapes & Widths)',
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'product_detail',
                                child: Text(
                                  'Detailed Spec Cards (SKU, Metal Weight, Price & Add)',
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setDialogState(() => cardStyle = v);
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              SizedBox(
                                width: 220,
                                child: DropdownButtonFormField<String>(
                                  initialValue: boxArrangement,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Multi-image box layout',
                                    isDense: true,
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'equal_row',
                                      child: Text('Row / Weighted Grid'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'square_bento_4',
                                      child: Text('Single Box · 4 Images (1+3)'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'square_bento_5',
                                      child: Text('Single Box · 5 Images (1+4)'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'staggered_collage',
                                      child: Text('Staggered Multi-Shape Row'),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setDialogState(() {
                                        boxArrangement = v;
                                        if (v == 'square_bento_4' ||
                                            v == 'square_bento_5') {
                                          cardStyle = 'box_collage';
                                          imageWidthController.text = '720';
                                          imageHeightController.text = '720';
                                        }
                                      });
                                    }
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 150,
                                child: DropdownButtonFormField<int>(
                                  initialValue: desktopColumns,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Desktop columns',
                                    isDense: true,
                                  ),
                                  items: const [
                                    DropdownMenuItem(value: 2, child: Text('2 cards')),
                                    DropdownMenuItem(value: 3, child: Text('3 cards')),
                                    DropdownMenuItem(value: 4, child: Text('4 cards')),
                                    DropdownMenuItem(value: 5, child: Text('5 cards')),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setDialogState(() => desktopColumns = v);
                                    }
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 150,
                                child: DropdownButtonFormField<int>(
                                  initialValue: mobileColumns,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Mobile auto-fit',
                                    isDense: true,
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 1,
                                      child: Text('1 per row (Full)'),
                                    ),
                                    DropdownMenuItem(
                                      value: 2,
                                      child: Text('2 per row (Grid)'),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setDialogState(() => mobileColumns = v);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ActionChip(
                                label: const Text('Square Box (720×720)'),
                                onPressed: () => setDialogState(() {
                                  cardStyle = 'box_collage';
                                  imageWidthController.text = '720';
                                  imageHeightController.text = '720';
                                }),
                              ),
                              ActionChip(
                                label: const Text('Wide Box (1120×520)'),
                                onPressed: () => setDialogState(() {
                                  imageWidthController.text = '1120';
                                  imageHeightController.text = '520';
                                }),
                              ),
                              if (sectionId == 'newArrivals' ||
                                  sectionId == 'bestsellers' ||
                                  sectionId == 'trending' ||
                                  sectionId == 'deals')
                                FilterChip(
                                  label: const Text('Show price/purity line'),
                                  selected: showPriceOnEditorial,
                                  onSelected: (v) => setDialogState(
                                    () => showPriceOnEditorial = v,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: imageWidthController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  onChanged: (_) => setDialogState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'Container / Box width',
                                    suffixText: 'px',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: imageHeightController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  onChanged: (_) => setDialogState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'Container / Box height',
                                    suffixText: 'px',
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              Text(
                                'Image Slots / Cards (${customItems.length})',
                                style: AppTypography.label.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  if (customItems.isEmpty &&
                                      defaultSeedItems.isNotEmpty)
                                    OutlinedButton.icon(
                                      onPressed: () => setDialogState(() {
                                        customItems.addAll(defaultSeedItems);
                                      }),
                                      icon: const Icon(
                                        Icons.auto_fix_high_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Load current items'),
                                    ),
                                  if (sectionId == 'gifts') ...[
                                    FilledButton.tonalIcon(
                                      key: const ValueKey('gifts-add-her'),
                                      onPressed: () async {
                                        final item = await _promptCustomItem(
                                          dialogContext,
                                          sectionId: sectionId,
                                          initialGroup: 'For Her',
                                          store: store,
                                        );
                                        if (item != null &&
                                            dialogContext.mounted) {
                                          setDialogState(() {
                                            giftPreviewGroup = 'For Her';
                                            customItems.add(item);
                                          });
                                        }
                                      },
                                      icon: const Icon(Icons.add, size: 16),
                                      label: const Text('Add "For Her" Card'),
                                    ),
                                    FilledButton.tonalIcon(
                                      key: const ValueKey('gifts-add-him'),
                                      onPressed: () async {
                                        final item = await _promptCustomItem(
                                          dialogContext,
                                          sectionId: sectionId,
                                          initialGroup: 'For Him',
                                          store: store,
                                        );
                                        if (item != null &&
                                            dialogContext.mounted) {
                                          setDialogState(() {
                                            giftPreviewGroup = 'For Him';
                                            customItems.add(item);
                                          });
                                        }
                                      },
                                      icon: const Icon(Icons.add, size: 16),
                                      label: const Text('Add "For Him" Card'),
                                    ),
                                  ] else ...[
                                    OutlinedButton.icon(
                                      onPressed: uploading
                                          ? null
                                          : () async {
                                              setDialogState(
                                                () => uploading = true,
                                              );
                                              try {
                                                final picked =
                                                    await UniversalMediaPicker.pick(
                                                      allowMultiple: true,
                                                      allowImages: true,
                                                      allowVideos: true,
                                                    );
                                                const cycleShapes = [
                                                  'arch',
                                                  'circle',
                                                  'square',
                                                  'pill',
                                                  'rectangle',
                                                ];
                                                for (
                                                  var idx = 0;
                                                  idx < picked.length &&
                                                      idx < 5;
                                                  idx++
                                                ) {
                                                  final media = picked[idx];
                                                  final url =
                                                      await BinaryMediaService.uploadBytes(
                                                        media.bytes,
                                                        media.name,
                                                        contentType:
                                                            media.contentType,
                                                        isVideo: media.isVideo,
                                                      );
                                                  customItems.add(
                                                    HomeCustomItem(
                                                      label:
                                                          media.name
                                                              .split('.')
                                                              .first,
                                                      cta:
                                                          ctaController.text
                                                              .trim()
                                                              .isNotEmpty
                                                          ? ctaController.text
                                                                .trim()
                                                          : 'Shop Now',
                                                      route: '/catalogue',
                                                      imageUrl: url,
                                                      shape:
                                                          cycleShapes[(customItems
                                                                  .length +
                                                              idx) %
                                                              cycleShapes
                                                                  .length],
                                                    ),
                                                  );
                                                }
                                                if (picked.isNotEmpty &&
                                                    customItems.length >= 2) {
                                                  cardStyle = 'box_collage';
                                                }
                                              } finally {
                                                if (dialogContext.mounted) {
                                                  setDialogState(
                                                    () => uploading = false,
                                                  );
                                                }
                                              }
                                            },
                                      icon: const Icon(
                                        Icons.collections_outlined,
                                        size: 16,
                                      ),
                                      label: Text(
                                        uploading
                                            ? 'Uploading...'
                                            : 'Add 1–5 box images',
                                      ),
                                    ),
                                    FilledButton.tonalIcon(
                                      onPressed: () async {
                                        final item = await _promptCustomItem(
                                          dialogContext,
                                          sectionId: sectionId,
                                          store: store,
                                        );
                                        if (item != null &&
                                            dialogContext.mounted) {
                                          setDialogState(
                                            () => customItems.add(item),
                                          );
                                        }
                                      },
                                      icon: const Icon(Icons.add, size: 16),
                                      label: const Text('Add custom slot'),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                          if (sectionId == 'gifts') ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                ChoiceChip(
                                  label: Text(
                                    'For Her (${customItems.where((i) => i.group.isEmpty || i.group.toLowerCase() == 'for her').length})',
                                  ),
                                  selected: giftPreviewGroup == 'For Her',
                                  onSelected: (_) => setDialogState(
                                    () => giftPreviewGroup = 'For Her',
                                  ),
                                ),
                                ChoiceChip(
                                  label: Text(
                                    'For Him (${customItems.where((i) => i.group.toLowerCase() == 'for him').length})',
                                  ),
                                  selected: giftPreviewGroup == 'For Him',
                                  onSelected: (_) => setDialogState(
                                    () => giftPreviewGroup = 'For Him',
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (customItems.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Live Box Preview (${previewMobile ? "Mobile 375px" : "Desktop"})',
                                  style: AppTypography.caption.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SegmentedButton<bool>(
                                  segments: const [
                                    ButtonSegment(
                                      value: false,
                                      label: Text('Desktop'),
                                      icon: Icon(Icons.desktop_windows_outlined, size: 14),
                                    ),
                                    ButtonSegment(
                                      value: true,
                                      label: Text('Mobile'),
                                      icon: Icon(Icons.smartphone_outlined, size: 14),
                                    ),
                                  ],
                                  selected: {previewMobile},
                                  onSelectionChanged: (sel) => setDialogState(
                                    () => previewMobile = sel.first,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Center(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                width: previewMobile ? 330 : 620,
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFD5BE98),
                                  ),
                                ),
                                child: MultiShapeDesignerBox(
                                  previewCompact: true,
                                  arrangement: boxArrangement,
                                  themeFormat: themeFormat,
                                  maxWidth: previewMobile ? 318 : 608,
                                  desktopHeight: 230,
                                  items: [
                                    for (final item
                                        in (sectionId == 'gifts'
                                                ? customItems.where(
                                                    (c) =>
                                                        (c.group.isEmpty &&
                                                            giftPreviewGroup ==
                                                                'For Her') ||
                                                        c.group
                                                                .toLowerCase() ==
                                                            giftPreviewGroup
                                                                .toLowerCase(),
                                                  )
                                                : customItems)
                                            .take(5))
                                      EditorialShowcaseItem(
                                        title: item.label,
                                        subtitle: item.subtitle,
                                        cta: item.cta.isNotEmpty
                                            ? item.cta
                                            : 'Shop Now',
                                        route: item.route,
                                        imageUrl: item.imageUrl,
                                        shape: item.shape,
                                        imageFit: item.imageFit,
                                        widthWeight: item.widthWeight,
                                        badge: item.badge,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            for (var i = 0; i < customItems.length; i++)
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: SizedBox(
                                  width: 42,
                                  height: 42,
                                  child: StorefrontImageClip(
                                    shape: customItems[i].shape,
                                    borderRadius: 6,
                                    child: customItems[i].imageUrl.isEmpty
                                        ? const ColoredBox(
                                            color: Color(0xFFF3ECE0),
                                            child: Icon(
                                              Icons.auto_awesome_outlined,
                                              size: 18,
                                            ),
                                          )
                                        : ProductImageTile(
                                            url: customItems[i].imageUrl,
                                            fit: customItems[i].imageFit ==
                                                    'contain'
                                                ? BoxFit.contain
                                                : BoxFit.cover,
                                          ),
                                  ),
                                ),
                                title: Text(
                                  customItems[i].label.isNotEmpty
                                      ? customItems[i].label
                                      : 'Image Slot #${i + 1}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  [
                                    if (customItems[i].group.isNotEmpty)
                                      customItems[i].group,
                                    _shapeLabel(customItems[i].shape),
                                    'Width ${customItems[i].widthWeight.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}x',
                                    customItems[i].imageFit,
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Move up',
                                      icon: const Icon(
                                        Icons.keyboard_arrow_up,
                                        size: 18,
                                      ),
                                      onPressed: i == 0
                                          ? null
                                          : () => setDialogState(() {
                                              final moved =
                                                  customItems.removeAt(i);
                                              customItems.insert(i - 1, moved);
                                            }),
                                    ),
                                    IconButton(
                                      tooltip: 'Edit item',
                                      icon: const Icon(Icons.edit_outlined, size: 18),
                                      onPressed: () async {
                                        final edited = await _promptCustomItem(
                                          dialogContext,
                                          sectionId: sectionId,
                                          initial: customItems[i],
                                          store: store,
                                        );
                                        if (edited != null &&
                                            dialogContext.mounted) {
                                          setDialogState(
                                            () => customItems[i] = edited,
                                          );
                                        }
                                      },
                                    ),
                                    IconButton(
                                      tooltip: 'Remove item',
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                      ),
                                      onPressed: () => setDialogState(
                                        () => customItems.removeAt(i),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (showBanner ||
                      sectionId == 'express' ||
                      sectionId == 'bridal') ...[
                    const SizedBox(height: AppSpacing.md),
                    _buildImageFormatConfigurator(
                      dialogContext: dialogContext,
                      imageUrl: imageController.text.trim(),
                      fallbackImageUrl: imageUrls.firstOrNull ?? '',
                      imageShape: imageShape,
                      imageFit: imageFit,
                      previewWidth:
                          double.tryParse(imageWidthController.text) ?? 1200,
                      previewHeight:
                          double.tryParse(imageHeightController.text) ?? 500,
                      onShapeChanged: (v) =>
                          setDialogState(() => imageShape = v),
                      onFitChanged: (v) => setDialogState(() => imageFit = v),
                      onPresetApplied: (w, h, shape) => setDialogState(() {
                        imageWidthController.text = '$w';
                        imageHeightController.text = '$h';
                        imageShape = shape;
                      }),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: ValueKey('home-image-width-$sectionId'),
                            controller: imageWidthController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (_) => setDialogState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Image width',
                              suffixText: 'px',
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: TextField(
                            key: ValueKey('home-image-height-$sectionId'),
                            controller: imageHeightController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (_) => setDialogState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Image height',
                              suffixText: 'px',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: imageController,
                      style: TextStyle(
                        color: Theme.of(dialogContext).colorScheme.onSurface,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Image URL (optional)',
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: uploading
                            ? null
                            : () async {
                                setDialogState(() => uploading = true);
                                try {
                                  // Accepts PNG, JPEG, GIF, AVIF, WebP, SVG, MP4, WebM, MOV
                                  final picked = await UniversalMediaPicker.pick(
                                    allowMultiple: true,
                                    allowImages: true,
                                    allowVideos: true,
                                  );
                                  for (final media in picked) {
                                    final url =
                                        await BinaryMediaService.uploadBytes(
                                          media.bytes,
                                          media.name,
                                          contentType: media.contentType,
                                          isVideo: media.isVideo,
                                        );
                                    if (!imageUrls.contains(url)) {
                                      imageUrls.add(url);
                                    }
                                  }
                                  if (picked.isNotEmpty) {
                                    imageController.text = imageUrls.first;
                                  }
                                } finally {
                                  if (dialogContext.mounted) {
                                    setDialogState(() => uploading = false);
                                  }
                                }
                              },
                        icon: const Icon(Icons.upload_file, size: 18),
                        label: Text(
                          uploading
                              ? 'Uploading'
                              : imageUrls.isEmpty
                              ? 'Upload images'
                              : 'Add more images',
                        ),
                      ),
                    ),
                    if (imageController.text.trim().isNotEmpty ||
                        imageUrls.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final url in <String>[
                            if (imageController.text.trim().isNotEmpty)
                              imageController.text.trim(),
                            ...imageUrls.where(
                              (u) => u != imageController.text.trim(),
                            ),
                          ])
                            SizedBox(
                              width: 150,
                              height: 84,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  StorefrontImageClip(
                                    shape: imageShape,
                                    child: ProductImageTile(
                                      url: url,
                                      fit: imageFit == 'contain'
                                          ? BoxFit.contain
                                          : BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: GestureDetector(
                                      onTap: () => setDialogState(() {
                                        imageUrls.remove(url);
                                        if (imageController.text.trim() ==
                                            url) {
                                          imageController.text =
                                              imageUrls.isEmpty
                                              ? ''
                                              : imageUrls.first;
                                        }
                                      }),
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: const BoxDecoration(
                                          color: Color(0xCC000000),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                  const SizedBox(height: AppSpacing.md),
                  const Divider(height: 1),
                  const SizedBox(height: AppSpacing.md),
                  Text('Zone D · Stock Selection', style: AppTypography.label),
                  const SizedBox(height: AppSpacing.xs),
                  if (displayMode != 'products')
                    Container(
                      key: ValueKey('home-stock-zone-collapsed-$sectionId'),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          dialogContext,
                        ).colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                          color: Theme.of(dialogContext).dividerColor,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Stock picker not needed — this section shows '
                            'built-in / promo content.',
                            style: AppTypography.bodyMuted,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          OutlinedButton.icon(
                            key: ValueKey(
                              'home-use-selected-products-$sectionId',
                            ),
                            onPressed: () => setDialogState(() {
                              displayMode = 'products';
                              ensureStockLoaded();
                            }),
                            icon: const Icon(Icons.inventory_2_outlined),
                            label: const Text('Use selected products'),
                          ),
                        ],
                      ),
                    )
                  else
                    Builder(
                      builder: (context) {
                        final loadedOptions =
                            stockOptions ?? ensureStockLoaded();
                        final verdict = HomeStockVerdict.compute(
                          loadedOptions,
                          selectedIds: productIds,
                          seedDemoData: store.seedDemoData,
                        );
                        return Container(
                          key: ValueKey('home-stock-zone-expanded-$sectionId'),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              dialogContext,
                            ).colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: Theme.of(dialogContext).dividerColor,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              HomeStockVerdictCard(
                                verdict: verdict,
                                compact: true,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  FilledButton.tonalIcon(
                                    key: ValueKey(
                                      'home-choose-stock-$sectionId',
                                    ),
                                    onPressed: () async {
                                      final loaded = ensureStockLoaded();
                                      final picked =
                                          await HomeStockPickerScreen.open(
                                            dialogContext,
                                            sectionId: sectionId,
                                            sectionTitle: _titleFor(sectionId),
                                            options: loaded,
                                            initialSelectedIds: productIds,
                                            seedDemoData: store.seedDemoData,
                                          );
                                      if (picked != null &&
                                          dialogContext.mounted) {
                                        setDialogState(
                                          () => productIds = picked,
                                        );
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.inventory_2_outlined,
                                    ),
                                    label: Text(
                                      'Choose stock… '
                                      '(${productIds.length} selected)',
                                    ),
                                  ),
                                  TextButton(
                                    key: ValueKey(
                                      'home-clear-stock-$sectionId',
                                    ),
                                    onPressed: productIds.isEmpty
                                        ? null
                                        : () => setDialogState(
                                            productIds.clear,
                                          ),
                                    child: const Text('Clear'),
                                  ),
                                ],
                              ),
                              if (productIds.isEmpty) ...[
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Select at least 1 stock item before saving.',
                                  style: AppTypography.caption.copyWith(
                                    color: AppPalette.warning,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (existing != null)
                          TextButton.icon(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop('delete'),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Delete content'),
                          ),
                        TextButton(
                          onPressed: () =>
                              Navigator.of(dialogContext).pop('cancel'),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: canSave
                              ? () => Navigator.of(dialogContext).pop('save')
                              : null,
                          child: const Text('Save'),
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
    );

    if (!mounted) return;
    if (result == 'delete') {
      store.removeHomeSectionContent(sectionId);
    } else if (result == 'save') {
      store.setHomeSectionContent(
        HomeSectionContent(
          sectionId: sectionId,
          sectionName: nameController.text.trim(),
          displayMode: displayMode,
          title: titleController.text.trim(),
          body: bodyController.text.trim(),
          productIds: productIds.toList(),
          imageUrl: imageController.text.trim(),
          imageUrls: List<String>.from(imageUrls)
            ..removeWhere((u) => u.trim().isEmpty),
          imageShape: imageShape,
          imageFit: imageFit,
          themeFormat: themeFormat,
          imageWidth:
              int.tryParse(imageWidthController.text) ??
              existing?.imageWidth ??
              1200,
          imageHeight:
              int.tryParse(imageHeightController.text) ??
              existing?.imageHeight ??
              500,
          productFrameFormat: frameFormat,
          productFrameSize: frameSize,
          productFrameEffect: frameEffect,
          cta: ctaController.text.trim(),
          route: routeController.text.trim(),
          cardStyle: cardStyle,
          boxArrangement: boxArrangement,
          desktopColumns: desktopColumns,
          mobileColumns: mobileColumns,
          showPriceOnEditorial: showPriceOnEditorial,
          customItems: customItems,
          templateId: templateId,
          layout: layoutSpec,
          media: sectionMedia.isEmpty && imageController.text.trim().isEmpty
              ? null
              : sectionMedia.copyWith(
                  desktop: sectionMedia.desktop.hasUrl
                      ? sectionMedia.desktop
                      : MediaPlacement(
                          url: imageController.text.trim(),
                          focalX: layoutSpec.focalPointX,
                          focalY: layoutSpec.focalPointY,
                        ),
                ),
          background: background,
          alignment: alignment,
          reveal: reveal,
          visibleOn: visibleOn,
          tokensOverride: existing?.tokensOverride,
          eyebrow: eyebrowController.text.trim(),
          headerAlign: headerAlign,
          hideWhenEmpty: hideWhenEmpty,
        ),
      );
    }
    nameController.dispose();
    eyebrowController.dispose();
    titleController.dispose();
    bodyController.dispose();
    ctaController.dispose();
    routeController.dispose();
    imageController.dispose();
    imageWidthController.dispose();
    imageHeightController.dispose();
  }

  // ------------------------------------------------------------ slide edits

  /// Every mutation runs through this so the first edit seeds the explicit
  /// list from whatever the customer currently sees.
  void _mutateSlides(List<HeroSlide> Function(List<HeroSlide> current) edit) {
    final store = context.read<CommerceStore>();
    final config = context.read<BusinessConfigProvider>().config;
    final current =
        store.heroSlides ??
        (store.seedDemoData ? defaultHeroSlides(config) : const <HeroSlide>[]);
    store.setHeroSlides(edit(current));
  }

  void _moveSlide(int index, int delta) {
    _mutateSlides((current) {
      final target = index + delta;
      if (target < 0 || target >= current.length) return current;
      final next = List<HeroSlide>.of(current);
      final item = next.removeAt(index);
      next.insert(target, item);
      return next;
    });
  }

  void _updateSlide(int index, HeroSlide Function(HeroSlide) change) {
    _mutateSlides((current) {
      if (index < 0 || index >= current.length) return current;
      final next = List<HeroSlide>.of(current);
      next[index] = change(next[index]);
      return next;
    });
  }

  void _removeSlide(int index) {
    _mutateSlides((current) {
      if (index < 0 || index >= current.length) return current;
      return [...current]..removeAt(index);
    });
  }

  bool _validDimension(String value, int minimum, int maximum) {
    final dimension = int.tryParse(value);
    return dimension != null && dimension >= minimum && dimension <= maximum;
  }

  Future<void> _editSlide(int index, {HeroSlide? seed}) async {
    final store = context.read<CommerceStore>();
    final config = context.read<BusinessConfigProvider>().config;
    final current = List<HeroSlide>.of(
      store.heroSlides ??
          (store.seedDemoData
              ? defaultHeroSlides(config)
              : const <HeroSlide>[]),
    );
    final isNew = seed != null;
    final source = isNew ? seed : current[index];
    if (seed != null) current.add(seed);

    final titleController = TextEditingController(text: source.title);
    final subtitleController = TextEditingController(text: source.subtitle);
    final ctaController = TextEditingController(text: source.cta);
    final locationController = TextEditingController(text: source.location);
    final imageController = TextEditingController(text: source.imageUrl);
    final maxWidthController = TextEditingController(
      text: source.maxWidth.toString(),
    );
    final desktopHeightController = TextEditingController(
      text: source.desktopHeight.toString(),
    );
    final mobileHeightController = TextEditingController(
      text: source.mobileHeight.toString(),
    );
    var selectedProductId = source.productId;
    var selectedCollectionId = source.collectionId;
    var selectedProductImage =
        store.shopProducts
            .where((product) => product.id == selectedProductId)
            .firstOrNull
            ?.images
            .firstOrNull ??
        '';
    var selectedCollectionImage =
        store.collectionById(selectedCollectionId)?.imageUrl ?? '';
    var themeFormat = source.themeFormat;
    var imageShape = source.imageShape;
    var imageFit = source.imageFit;
    var slideMedia = source.media ??
        BreakpointMediaPair(
          desktop: MediaPlacement(url: source.imageUrl),
        );
    var slideScrimStrength = source.scrimStrength;
    var slideKenBurns = source.kenBurns;
    var uploading = false;

    final saved = await _showDialogAndWaitForDismissal<bool>(
      (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(isNew ? 'New promotional banner' : 'Edit banner'),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 24,
          ),
          content: SizedBox(
            width: math.min(
              920.0,
              MediaQuery.of(dialogContext).size.width - 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _emojiField(dialogContext, titleController, 'Title'),
                  const SizedBox(height: AppSpacing.sm),
                  _emojiField(dialogContext, subtitleController, 'Subtitle'),
                  const SizedBox(height: AppSpacing.sm),
                  _emojiField(dialogContext, ctaController, 'Button label'),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: locationController,
                    enabled:
                        selectedCollectionId.isEmpty &&
                        selectedProductId.isEmpty,
                    style: TextStyle(
                      color: Theme.of(dialogContext).colorScheme.onSurface,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Button destination route',
                      hintText:
                          'A featured collection or product fills this in',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Choose an existing collection or product to link the '
                    'banner. The linked item supplies its storefront image and '
                    'destination unless you add an image override.',
                    style: AppTypography.caption.copyWith(
                      color: AppPalette.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SearchableComboBox<String>(
                    key: const ValueKey('hero-collection-selector'),
                    label: 'Featured collection (optional)',
                    hint: store.collections.isEmpty
                        ? 'No collections available'
                        : 'Select an existing collection',
                    selectedValue: selectedCollectionId.isEmpty
                        ? null
                        : selectedCollectionId,
                    enabled: store.collections.isNotEmpty,
                    items: store.collections
                        .map(
                          (collection) => ComboBoxItem(
                            value: collection.id,
                            label: collection.name,
                            subtitle: collection.route,
                            badge: collection.visible
                                ? 'Live'
                                : 'Hidden from collection rail',
                            icon: Icons.collections_bookmark_outlined,
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      final collection = store.collectionById(value ?? '');
                      setDialogState(() {
                        selectedCollectionId = value ?? '';
                        selectedProductId = '';
                        selectedCollectionImage = collection?.imageUrl ?? '';
                        selectedProductImage = '';
                        if (collection != null) {
                          if (titleController.text.trim().isEmpty ||
                              titleController.text.trim() == 'New slide') {
                            titleController.text = collection.name;
                          }
                          if (subtitleController.text.trim().isEmpty ||
                              subtitleController.text.trim() ==
                                  'Describe the offer') {
                            subtitleController.text =
                                'Explore the ${collection.name} collection';
                          }
                          locationController.text = collection.route;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SearchableComboBox<String>(
                    key: const ValueKey('hero-product-selector'),
                    label: 'Featured product (optional)',
                    hint: store.shopProducts.isEmpty
                        ? 'No published products available'
                        : 'Select a published product',
                    selectedValue: selectedProductId.isEmpty
                        ? null
                        : selectedProductId,
                    enabled: store.shopProducts.isNotEmpty,
                    items: store.shopProducts
                        .map(
                          (product) => ComboBoxItem(
                            value: product.id,
                            label: product.name,
                            subtitle: '${product.brand} Â· ${product.sku}',
                            badge: 'â‚¹${product.price}',
                            icon: product.icon,
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      final product = store.shopProducts
                          .where((item) => item.id == value)
                          .firstOrNull;
                      setDialogState(() {
                        selectedProductId = value ?? '';
                        selectedCollectionId = '';
                        selectedCollectionImage = '';
                        selectedProductImage =
                            product?.images.firstOrNull ?? '';
                        if (product != null) {
                          if (titleController.text.trim().isEmpty ||
                              titleController.text.trim() == 'New slide') {
                            titleController.text = product.name;
                          }
                          if (subtitleController.text.trim().isEmpty ||
                              subtitleController.text.trim() ==
                                  'Describe the offer') {
                            subtitleController.text = product.description;
                          }
                          locationController.text = '/product/${product.id}';
                        }
                      });
                    },
                  ),
                  if (selectedProductId.isNotEmpty ||
                      selectedCollectionId.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const ValueKey('hero-clear-featured-item'),
                        onPressed: () => setDialogState(() {
                          selectedProductId = '';
                          selectedCollectionId = '';
                          selectedProductImage = '';
                          selectedCollectionImage = '';
                        }),
                        icon: const Icon(Icons.link_off, size: 18),
                        label: const Text('Clear featured item'),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<String>(
                    initialValue: themeFormat,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Banner theme format',
                    ),
                    items: [
                      for (final format in BannerThemeFormat.values)
                        DropdownMenuItem(
                          value: format.name,
                          child: Text(
                            format.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => themeFormat = value);
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _buildImageFormatConfigurator(
                    dialogContext: dialogContext,
                    imageUrl: imageController.text.trim(),
                    fallbackImageUrl: selectedCollectionImage.isNotEmpty
                        ? selectedCollectionImage
                        : selectedProductImage,
                    imageShape: imageShape,
                    imageFit: imageFit,
                    previewWidth: double.tryParse(maxWidthController.text) ?? 1600,
                    previewHeight:
                        double.tryParse(desktopHeightController.text) ?? 360,
                    onShapeChanged: (v) => setDialogState(() => imageShape = v),
                    onFitChanged: (v) => setDialogState(() => imageFit = v),
                    onPresetApplied: (w, h, shape) => setDialogState(() {
                      maxWidthController.text = '$w';
                      desktopHeightController.text = '${h.clamp(160, 640)}';
                      mobileHeightController.text =
                          '${(h * 0.65).round().clamp(160, 640)}';
                      imageShape = shape;
                    }),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Display dimensions (logical pixels)',
                    style: AppTypography.label,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Width is a maximum; the banner shrinks to fit smaller '
                    'screens. Defaults: 1920 wide Ã— 320 high on desktop, '
                    'up to 1920 Ã— 280 on mobile. Use JPG/WebP for photos or '
                    'PNG for graphic artwork. A 2400 Ã— 400 px image (6:1) '
                    'matches the default desktop proportion; mobile crops '
                    'the sides to fill its narrower frame, so keep the focal '
                    'subject near center. Square and circle use the smaller '
                    'of the width and height, so use similar values for both.',
                    style: AppTypography.caption.copyWith(
                      color: AppPalette.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    key: const ValueKey('hero-max-width'),
                    controller: maxWidthController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Banner width',
                      suffixText: 'px',
                      helperText: '280â€“1920 logical px; responsive maximum',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    key: const ValueKey('hero-desktop-height'),
                    controller: desktopHeightController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Desktop / tablet height',
                      suffixText: 'px',
                      helperText: '160â€“640 logical px',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    key: const ValueKey('hero-mobile-height'),
                    controller: mobileHeightController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Mobile height',
                      suffixText: 'px',
                      helperText: '160â€“640 logical px',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: imageController,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(
                          labelText: 'Banner image override (optional)',
                          hintText:
                              'Defaults to linked collection/product image',
                          suffixIcon: imageController.text.trim().isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Use linked item image',
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    imageController.clear();
                                    setDialogState(() {});
                                  },
                                ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          alignment: Alignment.centerLeft,
                        ),
                        onPressed: uploading
                            ? null
                            : () async {
                                setDialogState(() => uploading = true);
                                try {
                                  final picked = await UniversalMediaPicker.pick(
                                    allowMultiple: false,
                                    allowImages: true,
                                    allowVideos: true,
                                  );
                                  if (picked.isNotEmpty) {
                                    final media = picked.first;
                                    imageController.text =
                                        await BinaryMediaService.uploadBytes(
                                          media.bytes,
                                          media.name,
                                          contentType: media.contentType,
                                          isVideo: media.isVideo,
                                        );
                                  }
                                } finally {
                                  if (dialogContext.mounted) {
                                    setDialogState(() => uploading = false);
                                  }
                                }
                              },
                        icon: uploading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.upload_file, size: 18),
                        label: Text(uploading ? 'Uploading' : 'Upload'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await MediaLibraryPickerDialog.pick(
                            dialogContext,
                            store: store,
                            initialPlacement: slideMedia.desktop.hasUrl
                                ? slideMedia.desktop
                                : MediaPlacement(url: imageController.text.trim()),
                            previewAspectRatio: 16 / 5,
                            title: 'Desktop Banner & Focal Point',
                          );
                          if (picked != null && dialogContext.mounted) {
                            setDialogState(() {
                              slideMedia = slideMedia.copyWith(desktop: picked);
                              imageController.text = picked.url;
                            });
                          }
                        },
                        icon: const Icon(Icons.photo_library_outlined, size: 16),
                        label: const Text('Library + Focal'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await MediaLibraryPickerDialog.pick(
                            dialogContext,
                            store: store,
                            initialPlacement: slideMedia.mobile ?? slideMedia.desktop,
                            previewAspectRatio: 4 / 5,
                            title: 'Mobile Banner Override',
                          );
                          if (picked != null && dialogContext.mounted) {
                            setDialogState(() {
                              slideMedia = slideMedia.copyWith(mobile: picked);
                            });
                          }
                        },
                        icon: const Icon(Icons.smartphone_outlined, size: 16),
                        label: Text(
                          (slideMedia.mobile?.hasUrl ?? false)
                              ? 'Mobile Set'
                              : 'Mobile Override',
                        ),
                      ),
                      FilterChip(
                        label: const Text('Ken Burns pan'),
                        selected: slideKenBurns,
                        onSelected: (v) =>
                            setDialogState(() => slideKenBurns = v),
                      ),
                      SizedBox(
                        width: 210,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Scrim: $slideScrimStrength%',
                              style: AppTypography.caption,
                            ),
                            Slider(
                              min: 0,
                              max: 100,
                              divisions: 20,
                              value: slideScrimStrength.toDouble(),
                              onChanged: (v) => setDialogState(
                                () => slideScrimStrength = v.round(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                    if (imageController.text.trim().isNotEmpty ||
                        selectedCollectionImage.isNotEmpty ||
                        selectedProductImage.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Active slide banner media is previewed above with your chosen aspect ratio, shape, and scaling.',
                          style: AppTypography.caption.copyWith(
                            color: AppPalette.textMuted,
                          ),
                        ),
                      ),
                    ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed:
                  _validDimension(maxWidthController.text, 280, 1920) &&
                      _validDimension(desktopHeightController.text, 160, 640) &&
                      _validDimension(mobileHeightController.text, 160, 640)
                  ? () => Navigator.of(dialogContext).pop(true)
                  : null,
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if ((saved ?? false) && mounted) {
      final replaceAt = isNew ? current.length - 1 : index;
      current[replaceAt] = current[replaceAt].copyWith(
        title: titleController.text.trim().isEmpty
            ? current[replaceAt].title
            : titleController.text.trim(),
        subtitle: subtitleController.text.trim(),
        cta: ctaController.text.trim().isEmpty
            ? current[replaceAt].cta
            : ctaController.text.trim(),
        location: locationController.text.trim().isEmpty
            ? current[replaceAt].location
            : locationController.text.trim(),
        imageUrl: imageController.text.trim(),
        imageShape: imageShape,
        imageFit: imageFit,
        themeFormat: themeFormat,
        productId: selectedProductId,
        collectionId: selectedCollectionId,
        maxWidth: int.parse(maxWidthController.text),
        desktopHeight: int.parse(desktopHeightController.text),
        mobileHeight: int.parse(mobileHeightController.text),
        media: slideMedia.isEmpty && imageController.text.trim().isEmpty
            ? null
            : slideMedia.copyWith(
                desktop: slideMedia.desktop.hasUrl
                    ? slideMedia.desktop
                    : MediaPlacement(url: imageController.text.trim()),
              ),
        scrimStrength: slideScrimStrength,
        kenBurns: slideKenBurns,
      );
      store.setHeroSlides(current);
    }

    titleController.dispose();
    subtitleController.dispose();
    ctaController.dispose();
    locationController.dispose();
    imageController.dispose();
    maxWidthController.dispose();
    desktopHeightController.dispose();
    mobileHeightController.dispose();
  }

  Future<void> _confirmReset() async {
    final store = context.read<CommerceStore>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset home page?'),
        content: const Text(
          'Section order, hidden sections and hero slides return to the '
          'default layout.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      store.resetHomeLayout();
      store.resetHeroSlides();
    }
  }

  Future<HomeCustomItem?> _promptCustomItem(
    BuildContext parentContext, {
    required String sectionId,
    HomeCustomItem? initial,
    String? initialGroup,
    CommerceStore? store,
  }) async {
    final labelCtrl = TextEditingController(text: initial?.label ?? '');
    final subtitleCtrl = TextEditingController(text: initial?.subtitle ?? '');
    final ctaCtrl = TextEditingController(text: initial?.cta ?? 'Shop Now');
    final badgeCtrl = TextEditingController(text: initial?.badge ?? '');
    final routeCtrl = TextEditingController(
      text: initial?.route ?? '/catalogue',
    );
    final imageCtrl = TextEditingController(text: initial?.imageUrl ?? '');
    final groupCtrl = TextEditingController(
      text: initial?.group.isNotEmpty == true
          ? initial!.group
          : (initialGroup ?? (sectionId == 'gifts' ? 'For Her' : '')),
    );
    String? pickedPresetKey;
    final presetEntries = <({String key, String label, String route, String badge, String imageUrl})>[
      if (store != null) ...[
        for (final item in store.itemsMaster.where((i) => i.isActive))
          (
            key: 'item:${item.id}',
            label: item.name,
            route: '/catalogue?search=${Uri.encodeQueryComponent(item.name)}',
            badge: 'Item',
            imageUrl: '',
          ),
        for (final cat in store.categoriesMaster.where((c) => c.isVisible))
          (
            key: 'design:${cat.id}',
            label: cat.name,
            route: '/catalogue?category=${Uri.encodeQueryComponent(cat.name)}',
            badge: 'Design',
            imageUrl: '',
          ),
        for (final col in store.collections.where((c) => c.visible))
          (
            key: 'col:${col.id}',
            label: col.name,
            route: col.route.startsWith('/') ? col.route : '/${col.route}',
            badge: 'Collection',
            imageUrl: col.imageUrl,
          ),
      ],
    ];
    var slotShape = normalizeStorefrontShape(initial?.shape);
    var slotFit = switch (initial?.imageFit) {
      'contain' || 'smart_crop' => initial!.imageFit,
      _ => 'cover',
    };
    var widthWeight = (initial?.widthWeight ?? 1.0).clamp(0.5, 4.0);
    var slotMedia = initial?.media ??
        BreakpointMediaPair(
          desktop: MediaPlacement(url: initial?.imageUrl ?? ''),
        );
    var uploading = false;
    final saved = await showDialog<bool>(
      context: parentContext,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(initial == null ? 'Add box image / card' : 'Edit slot / card'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (presetEntries.isNotEmpty) ...[
                    SearchableComboBox<String>(
                      label: 'Link Item / Design / Collection (optional)',
                      selectedValue: pickedPresetKey,
                      items: [
                        for (final p in presetEntries)
                          ComboBoxItem(
                            value: p.key,
                            label: p.label,
                            badge: p.badge,
                          ),
                      ],
                      onChanged: (key) {
                        final chosen = presetEntries
                            .where((p) => p.key == key)
                            .firstOrNull;
                        setState(() {
                          pickedPresetKey = key;
                          if (chosen != null) {
                            labelCtrl.text = chosen.label;
                            routeCtrl.text = chosen.route;
                            if (chosen.imageUrl.isNotEmpty &&
                                imageCtrl.text.trim().isEmpty) {
                              imageCtrl.text = chosen.imageUrl;
                              slotMedia = slotMedia.copyWith(
                                desktop: MediaPlacement(url: chosen.imageUrl),
                              );
                            }
                          }
                        });
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  TextField(
                    controller: labelCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Title / Label (optional for photo-only slot)',
                      hintText: 'e.g. Earrings, Bridal Heritage',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (sectionId == 'gifts')
                    DropdownButtonFormField<String>(
                      initialValue: groupCtrl.text == 'For Him'
                          ? 'For Him'
                          : 'For Her',
                      decoration: const InputDecoration(labelText: 'Tab Group'),
                      items: const [
                        DropdownMenuItem(value: 'For Her', child: Text('For Her')),
                        DropdownMenuItem(value: 'For Him', child: Text('For Him')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => groupCtrl.text = v);
                      },
                    )
                  else
                    TextField(
                      controller: subtitleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Subtitle / Price / Note (optional)',
                      ),
                    ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: ctaCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Pill button text',
                            hintText: 'Shop Now',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: badgeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Top badge (optional)',
                            hintText: 'NEW / 22K',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: slotShape,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Image shape',
                            isDense: true,
                          ),
                          items: [
                            for (final shape in storefrontShapeValues)
                              DropdownMenuItem(
                                value: shape,
                                child: Text(_shapeLabel(shape)),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => slotShape = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<double>(
                          initialValue: [0.75, 1.0, 1.25, 1.5, 2.0].contains(
                                  widthWeight)
                              ? widthWeight
                              : 1.0,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Slot width weight',
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(value: 0.75, child: Text('0.75x Compact')),
                            DropdownMenuItem(value: 1.0, child: Text('1.0x Standard')),
                            DropdownMenuItem(value: 1.25, child: Text('1.25x Medium')),
                            DropdownMenuItem(value: 1.5, child: Text('1.5x Wide')),
                            DropdownMenuItem(value: 2.0, child: Text('2.0x Featured')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => widthWeight = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: slotFit,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Transparent / Photo scaling',
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'cover',
                        child: Text('Full-bleed editorial photo (cover)'),
                      ),
                      DropdownMenuItem(
                        value: 'contain',
                        child: Text('Transparent PNG/WebP studio fit (contain)'),
                      ),
                      DropdownMenuItem(
                        value: 'smart_crop',
                        child: Text('Smart Focal-Point Crop'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => slotFit = v);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: routeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Target route',
                      hintText: '/catalogue?category=Earrings',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: imageCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Custom image/video URL',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: uploading
                            ? null
                            : () async {
                                setState(() => uploading = true);
                                try {
                                  final picked = await UniversalMediaPicker.pick(
                                    allowMultiple: false,
                                    allowImages: true,
                                    allowVideos: true,
                                  );
                                  if (picked.isNotEmpty) {
                                    final m = picked.first;
                                    final url = await BinaryMediaService.uploadBytes(
                                      m.bytes,
                                      m.name,
                                      contentType: m.contentType,
                                      isVideo: m.isVideo,
                                    );
                                    imageCtrl.text = url;
                                    slotMedia = slotMedia.copyWith(
                                      desktop: MediaPlacement(url: url),
                                    );
                                  }
                                } finally {
                                  if (ctx.mounted) setState(() => uploading = false);
                                }
                              },
                        icon: const Icon(Icons.upload_file, size: 17),
                        label: Text(
                          uploading
                              ? 'Uploading...'
                              : 'Upload Media',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await MediaLibraryPickerDialog.pick(
                            ctx,
                            initialPlacement: slotMedia.desktop.hasUrl
                                ? slotMedia.desktop
                                : MediaPlacement(url: imageCtrl.text.trim()),
                            title: 'Slot Image & Focal Point',
                          );
                          if (picked != null && ctx.mounted) {
                            setState(() {
                              slotMedia = slotMedia.copyWith(desktop: picked);
                              imageCtrl.text = picked.url;
                            });
                          }
                        },
                        icon: const Icon(Icons.photo_library_outlined, size: 17),
                        label: const Text('Media Library + Focal'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await MediaLibraryPickerDialog.pick(
                            ctx,
                            initialPlacement: slotMedia.mobile ?? slotMedia.desktop,
                            previewAspectRatio: 4 / 5,
                            title: 'Slot Mobile Image Override',
                          );
                          if (picked != null && ctx.mounted) {
                            setState(() {
                              slotMedia = slotMedia.copyWith(mobile: picked);
                            });
                          }
                        },
                        icon: const Icon(Icons.smartphone_outlined, size: 17),
                        label: Text(
                          (slotMedia.mobile?.hasUrl ?? false)
                              ? 'Mobile Set'
                              : 'Mobile Image',
                        ),
                      ),
                    ],
                  ),
                  if (imageCtrl.text.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Center(
                      child: SizedBox(
                        width: 170,
                        height: 170,
                        child: StorefrontImageClip(
                          shape: slotShape,
                          borderRadius: 14,
                          child: DecoratedBox(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFFFDF8EE), Color(0xFFF1E4CA)],
                              ),
                            ),
                            child: ProductImageTile(
                              url: imageCtrl.text.trim(),
                              fit: slotFit == 'contain'
                                  ? BoxFit.contain
                                  : BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (labelCtrl.text.trim().isEmpty &&
                    imageCtrl.text.trim().isEmpty) {
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Save item'),
            ),
          ],
        ),
      ),
    );
    HomeCustomItem? result;
    if (saved == true &&
        (labelCtrl.text.trim().isNotEmpty ||
            imageCtrl.text.trim().isNotEmpty)) {
      result = HomeCustomItem(
        label: labelCtrl.text.trim(),
        subtitle: subtitleCtrl.text.trim(),
        cta: ctaCtrl.text.trim(),
        badge: badgeCtrl.text.trim(),
        route: routeCtrl.text.trim().isEmpty
            ? '/catalogue'
            : routeCtrl.text.trim(),
        imageUrl: imageCtrl.text.trim(),
        group: groupCtrl.text.trim(),
        shape: slotShape,
        imageFit: slotFit,
        widthWeight: widthWeight,
        media: slotMedia.isEmpty ? null : slotMedia,
      );
    }
    labelCtrl.dispose();
    subtitleCtrl.dispose();
    ctaCtrl.dispose();
    badgeCtrl.dispose();
    routeCtrl.dispose();
    imageCtrl.dispose();
    groupCtrl.dispose();
    return result;
  }

  Future<void> _editCollectionMedia(ShopCollection collection) async {
    final store = context.read<CommerceStore>();
    final nameCtrl = TextEditingController(text: collection.name);
    final routeCtrl = TextEditingController(text: collection.route);
    final imageCtrl = TextEditingController(text: collection.imageUrl);
    var shape = 'rectangle';
    var fit = 'cover';
    var uploading = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text('Customize "${collection.name}"'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Collection Name'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: routeCtrl,
                    decoration: const InputDecoration(labelText: 'Target Route'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: imageCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Portrait / Showcase Media URL',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: uploading
                        ? null
                        : () async {
                            setState(() => uploading = true);
                            try {
                              final picked = await UniversalMediaPicker.pick(
                                allowMultiple: false,
                                allowImages: true,
                                allowVideos: true,
                              );
                              if (picked.isNotEmpty) {
                                final m = picked.first;
                                imageCtrl.text =
                                    await BinaryMediaService.uploadBytes(
                                      m.bytes,
                                      m.name,
                                      contentType: m.contentType,
                                      isVideo: m.isVideo,
                                    );
                              }
                            } finally {
                              if (ctx.mounted) setState(() => uploading = false);
                            }
                          },
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: Text(
                      uploading
                          ? 'Uploading...'
                          : 'Upload Artwork (PNG/JPG/WebP/GIF/AVIF/MP4)',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _buildImageFormatConfigurator(
                    dialogContext: ctx,
                    imageUrl: imageCtrl.text.trim(),
                    fallbackImageUrl: '',
                    imageShape: shape,
                    imageFit: fit,
                    previewWidth: 600,
                    previewHeight: 780,
                    onShapeChanged: (v) => setState(() => shape = v),
                    onFitChanged: (v) => setState(() => fit = v),
                    onPresetApplied: (_, _, s) => setState(() => shape = s),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save Collection'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      store.upsertCollection(
        collection.copyWith(
          name: nameCtrl.text.trim().isEmpty
              ? collection.name
              : nameCtrl.text.trim(),
          route: routeCtrl.text.trim().isEmpty
              ? collection.route
              : routeCtrl.text.trim(),
          imageUrl: imageCtrl.text.trim(),
        ),
      );
    }
    nameCtrl.dispose();
    routeCtrl.dispose();
    imageCtrl.dispose();
  }
}
