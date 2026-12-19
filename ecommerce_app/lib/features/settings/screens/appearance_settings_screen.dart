import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:common_widgets/common_widgets.dart';

import '../../../core/business_config.dart';
import '../../../core/models/user.dart';
import '../../auth/providers/auth_provider.dart';
import '../../config/providers/business_config_provider.dart';
import '../providers/appearance_provider.dart';

/// Enterprise appearance centre: theme mode, typography and brand palette,
/// plus owner-only privacy switches for screenshots and sharing.
class AppearanceSettingsScreen extends StatelessWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appearance = context.watch<AppearanceProvider>();
    final configProvider = context.watch<BusinessConfigProvider>();
    final auth = context.watch<AuthProvider>();
    final config = configProvider.config;
    final isOwner = auth.role == UserRole.owner;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Appearance & Settings')),
      body: ListView(
        padding: Responsive.padding(context),
        children: [
          _Section(
            title: 'Theme',
            subtitle: 'Choose how the storefront looks on this device.',
            child: Column(
              children: [
                _ChoiceRow<ThemeMode>(
                  value: appearance.themeMode,
                  options: const [
                    (ThemeMode.light, 'Light', Icons.light_mode_outlined),
                    (ThemeMode.dark, 'Dark', Icons.dark_mode_outlined),
                    (
                      ThemeMode.system,
                      'System',
                      Icons.brightness_auto_outlined,
                    ),
                  ],
                  onChanged: appearance.setThemeMode,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _Section(
            title: 'Typography',
            subtitle:
                'A premium serif for headings, with a comfortable reading size.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: appearance.premiumHeadings,
                  onChanged: appearance.setPremiumHeadings,
                  title: const Text('Premium serif headings'),
                  subtitle: const Text(
                    'Playfair Display for titles and headings',
                  ),
                  activeThumbColor: scheme.primary,
                ),
                const SizedBox(height: 8),
                Text(
                  'Text size',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in AppearanceProvider.fontScaleOptions)
                      ChoiceChip(
                        label: Text(option.label),
                        selected: appearance.fontScale == option.value,
                        onSelected: (_) =>
                            appearance.setFontScale(option.value),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _Section(
            title: 'Brand palette',
            subtitle: 'Pick the colour story that suits your shop.',
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final palette in BusinessConfig.colorOptions)
                  _PaletteSwatch(
                    palette: palette,
                    selected:
                        config.primaryColor == palette.primary &&
                        config.secondaryColor == palette.secondary &&
                        config.accentColor == palette.accent,
                    onTap: () => configProvider.applyPalette(palette),
                  ),
              ],
            ),
          ),
          if (isOwner) ...[
            const SizedBox(height: 20),
            _Section(
              title: 'Security & IP Protection (Super Admin Only)',
              subtitle:
                  'Only the Super Admin can change content protection. '
                  'Enable to prevent customers from capturing screenshots or sharing catalogue media.',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: !config.rules.allowScreenshots &&
                        !config.rules.allowShare &&
                        !config.rules.allowDownload,
                    onChanged: (prevent) {
                      configProvider.updateRules(
                        config.rules.copyWith(
                          allowScreenshots: !prevent,
                          allowShare: !prevent,
                          allowDownload: !prevent,
                        ),
                      );
                    },
                    title: const Text('Prevent image share & screenshots'),
                    subtitle: Text(
                      (!config.rules.allowScreenshots &&
                              !config.rules.allowShare)
                          ? 'Enabled: screenshots, image saving, right-click & sharing are blocked.'
                          : 'Disabled: shoppers may capture screenshots and share images.',
                    ),
                    activeThumbColor: scheme.primary,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 32),
          Center(
            child: TextButton.icon(
              onPressed: appearance.reset,
              icon: const Icon(Icons.restart_alt, size: 18),
              label: const Text('Reset to defaults'),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _Section({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _ChoiceRow<T> extends StatelessWidget {
  final T value;
  final List<(T, String, IconData)> options;
  final ValueChanged<T> onChanged;

  const _ChoiceRow({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final (optionValue, label, icon) in options)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onChanged(optionValue),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: value == optionValue
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: value == optionValue
                      ? scheme.primary
                      : scheme.outlineVariant,
                  width: value == optionValue ? 1.6 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: value == optionValue
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: value == optionValue
                          ? scheme.primary
                          : scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _PaletteSwatch extends StatelessWidget {
  final ColorPaletteOption palette;
  final bool selected;
  final VoidCallback onTap;

  const _PaletteSwatch({
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: palette.name,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: palette.accent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? palette.primary : scheme.outlineVariant,
              width: selected ? 2.5 : 1,
            ),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: palette.primary,
              shape: BoxShape.circle,
              border: Border.all(color: palette.secondary, width: 4),
            ),
            child: selected
                ? Icon(
                    Icons.check,
                    size: 14,
                    color: palette.primary.computeLuminance() > 0.5
                        ? Colors.black
                        : Colors.white,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
