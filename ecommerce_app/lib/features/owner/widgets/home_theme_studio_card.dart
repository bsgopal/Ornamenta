import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/store/commerce_store.dart';
import '../../home/home_tokens.dart';
import '../../home/theme_presets.dart';

/// Theme Presets & Global Design Tokens Editor for Home Builder v2 (`R3`, `R10`).
///
/// Surfaces whether tokens are currently unconfigured (`Using theme default`) or
/// customized via a preset or manual overrides, with instant reset back to
/// defaults.
class HomeThemeStudioCard extends StatefulWidget {
  const HomeThemeStudioCard({super.key});

  @override
  State<HomeThemeStudioCard> createState() => _HomeThemeStudioCardState();
}

class _HomeThemeStudioCardState extends State<HomeThemeStudioCard> {
  bool _applyRhythmCycle = true;
  bool _expanded = false;

  static const _colorSwatches = <Color>[
    Color(0xFFFAF8F4),
    Color(0xFFFBF7F2),
    Color(0xFFF5F1EA),
    Color(0xFFFFFFFF),
    Color(0xFFB18A45),
    Color(0xFF5D1322),
    Color(0xFF154734),
    Color(0xFF0E131F),
    Color(0xFF171E2E),
    Color(0xFFD9B26F),
    Color(0xFF1C1B19),
    Color(0xFF6B6B6B),
    Color(0xFFEAE3DB),
  ];

  Future<void> _pickColor({
    required String label,
    required Color current,
    required ValueChanged<Color> onPicked,
  }) async {
    final hexController = TextEditingController(
      text: formatTokenColor(current),
    );
    Color draft = current;
    final picked = await showDialog<Color>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Choose $label'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in _colorSwatches)
                      InkWell(
                        onTap: () => setState(() {
                          draft = c;
                          hexController.text = formatTokenColor(c);
                        }),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: draft.toARGB32() == c.toARGB32()
                                  ? Theme.of(ctx).colorScheme.primary
                                  : Colors.black26,
                              width: draft.toARGB32() == c.toARGB32() ? 3 : 1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: hexController,
                  decoration: const InputDecoration(
                    labelText: 'Hex color (#RRGGBB)',
                    isDense: true,
                  ),
                  onChanged: (v) {
                    final parsed = parseTokenColor(v);
                    if (parsed != null) setState(() => draft = parsed);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(draft),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    hexController.dispose();
    if (picked != null) onPicked(picked);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final tokens = store.homeTokens;
    final resolved = ResolvedHomeTokens.resolve(tokens);
    final usingDefault = tokens.isUsingDefault;
    final activePreset = findHomeThemePreset(tokens.presetId);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppPalette.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Icon(Icons.palette_outlined, size: 18),
                        Text(
                          'Storefront Theme Studio & Tokens',
                          style: AppTypography.subtitle.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: usingDefault
                                ? Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest
                                : AppPalette.goldLight,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            usingDefault
                                ? 'Using theme default'
                                : (activePreset != null
                                      ? 'Preset: ${activePreset.name}'
                                      : 'Custom tokens active'),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: usingDefault
                                  ? Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant
                                  : AppPalette.goldDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Apply a curated editorial palette or customize spacing, corners, typography & reveal motion.',
                      style: AppTypography.caption.copyWith(
                        color: AppPalette.textSecondary,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (!usingDefault)
                      OutlinedButton.icon(
                        key: const ValueKey('home-theme-reset-btn'),
                        onPressed: () => store.resetHomeTokens(),
                        icon: const Icon(Icons.restart_alt, size: 16),
                        label: const Text('Revert to default'),
                      ),
                    TextButton.icon(
                      key: const ValueKey('home-theme-expand-btn'),
                      onPressed: () => setState(() => _expanded = !_expanded),
                      icon: Icon(
                        _expanded
                            ? Icons.expand_less
                            : Icons.tune_outlined,
                        size: 16,
                      ),
                      label: Text(_expanded ? 'Hide tokens' : 'Edit tokens'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final preset in kHomeThemePresets)
                  _PresetCard(
                    preset: preset,
                    selected: tokens.presetId == preset.id,
                    onApply: () => store.applyHomeTokensPreset(
                      preset,
                      applyBackgroundCycle: _applyRhythmCycle,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text(
                'Alternate section backgrounds cleanly (Editorial Rhythm) when applying a preset',
                style: TextStyle(fontSize: 12.5),
              ),
              value: _applyRhythmCycle,
              onChanged: (v) =>
                  setState(() => _applyRhythmCycle = v ?? true),
            ),
            if (_expanded) ...[
              const Divider(height: 24),
              Text(
                'Fine-Tune Tokens (overrides active preset or theme default)',
                style: AppTypography.label.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _ColorTokenChip(
                    label: 'Ground',
                    color: resolved.ground,
                    isOverridden: tokens.palette.ground != null,
                    onTap: () => _pickColor(
                      label: 'Page Ground',
                      current: resolved.ground,
                      onPicked: (c) => store.setHomeTokens(
                        tokens.copyWith(
                          palette: tokens.palette.copyWith(ground: c),
                        ),
                      ),
                    ),
                  ),
                  _ColorTokenChip(
                    label: 'Band',
                    color: resolved.band,
                    isOverridden: tokens.palette.band != null,
                    onTap: () => _pickColor(
                      label: 'Editorial Band',
                      current: resolved.band,
                      onPicked: (c) => store.setHomeTokens(
                        tokens.copyWith(
                          palette: tokens.palette.copyWith(band: c),
                        ),
                      ),
                    ),
                  ),
                  _ColorTokenChip(
                    label: 'Accent',
                    color: resolved.accent,
                    isOverridden: tokens.palette.accent != null,
                    onTap: () => _pickColor(
                      label: 'Gold / Primary Accent',
                      current: resolved.accent,
                      onPicked: (c) => store.setHomeTokens(
                        tokens.copyWith(
                          palette: tokens.palette.copyWith(accent: c),
                        ),
                      ),
                    ),
                  ),
                  _ColorTokenChip(
                    label: 'Ink',
                    color: resolved.ink,
                    isOverridden: tokens.palette.ink != null,
                    onTap: () => _pickColor(
                      label: 'Heading Ink',
                      current: resolved.ink,
                      onPicked: (c) => store.setHomeTokens(
                        tokens.copyWith(
                          palette: tokens.palette.copyWith(ink: c),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 18,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: 240,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Section vertical pad: ${resolved.sectionPadY.round()}px',
                          style: AppTypography.caption,
                        ),
                        Slider(
                          min: 20,
                          max: 112,
                          divisions: 23,
                          value: resolved.sectionPadY.clamp(20, 112),
                          onChanged: (v) => store.setHomeTokens(
                            tokens.copyWith(
                              space: tokens.space.copyWith(sectionPadY: v),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 240,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Grid gutter: ${resolved.gutter.round()}px',
                          style: AppTypography.caption,
                        ),
                        Slider(
                          min: 8,
                          max: 40,
                          divisions: 16,
                          value: resolved.gutter.clamp(8, 40),
                          onChanged: (v) => store.setHomeTokens(
                            tokens.copyWith(
                              space: tokens.space.copyWith(gutter: v),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 240,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Corner radius: ${resolved.radiusMd.round()}px',
                          style: AppTypography.caption,
                        ),
                        Slider(
                          min: 0,
                          max: 28,
                          divisions: 14,
                          value: resolved.radiusMd.clamp(0, 28),
                          onChanged: (v) => store.setHomeTokens(
                            tokens.copyWith(
                              shape: tokens.shape.copyWith(
                                radiusSm: (v * 0.6).clamp(0, 20),
                                radiusMd: v,
                                radiusLg: (v * 1.4).clamp(4, 34),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 240,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hover scale: ${resolved.hoverScale.toStringAsFixed(2)}x',
                          style: AppTypography.caption,
                        ),
                        Slider(
                          min: 1.0,
                          max: 1.08,
                          divisions: 8,
                          value: resolved.hoverScale.clamp(1.0, 1.08),
                          onChanged: (v) => store.setHomeTokens(
                            tokens.copyWith(
                              motion: tokens.motion.copyWith(hoverScale: v),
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
        ),
      ),
    );
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({
    required this.preset,
    required this.selected,
    required this.onApply,
  });

  final HomeThemePreset preset;
  final bool selected;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final p = preset.tokens.palette;
    return InkWell(
      key: ValueKey('home-preset-${preset.id}'),
      onTap: onApply,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).dividerColor,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _dot(p.ground ?? AppPalette.background),
                _dot(p.band ?? AppPalette.warm),
                _dot(p.accent ?? AppPalette.gold),
                _dot(p.ink ?? AppPalette.ink),
                const Spacer(),
                if (selected)
                  Icon(
                    Icons.check_circle,
                    size: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              preset.name,
              style: AppTypography.label.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              preset.tagline,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                fontSize: 11,
                color: AppPalette.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dot(Color c) => Container(
    width: 14,
    height: 14,
    margin: const EdgeInsets.only(right: 4),
    decoration: BoxDecoration(
      color: c,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.black26, width: 0.5),
    ),
  );
}

class _ColorTokenChip extends StatelessWidget {
  const _ColorTokenChip({
    required this.label,
    required this.color,
    required this.isOverridden,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool isOverridden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black26),
            ),
          ),
          const SizedBox(width: 8),
          Text(isOverridden ? '$label *' : label),
        ],
      ),
    );
  }
}
