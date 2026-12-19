import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/store/commerce_store.dart';
import '../../home/home_layout.dart';
import '../../home/home_tokens.dart';

/// Full storefront live preview dialog allowing owners to inspect the exact
/// saved/active layout (`resolveHomeLayout`) across Desktop (`1280px`) and
/// Mobile (`375px`) viewports without leaving the Home Builder.
class HomeLivePreviewDialog extends StatefulWidget {
  const HomeLivePreviewDialog({super.key, this.initialMobile = false});

  final bool initialMobile;

  static Future<void> show(
    BuildContext context, {
    bool initialMobile = false,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => HomeLivePreviewDialog(initialMobile: initialMobile),
    );
  }

  @override
  State<HomeLivePreviewDialog> createState() => _HomeLivePreviewDialogState();
}

class _HomeLivePreviewDialogState extends State<HomeLivePreviewDialog> {
  late bool _mobile;

  @override
  void initState() {
    super.initState();
    _mobile = widget.initialMobile;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final layout = resolveHomeLayout(store);
    final tokens = ResolvedHomeTokens.resolve(store.homeTokens);
    final media = MediaQuery.of(context);
    final dialogW = (media.size.width - 32).clamp(320.0, 1180.0);
    final dialogH = (media.size.height - 64).clamp(360.0, 820.0);
    final targetViewportWidth = _mobile ? 375.0 : 1280.0;

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.visibility_outlined, size: 20),
          const SizedBox(width: 8),
          const Expanded(child: Text('Live Storefront Preview')),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: false,
                label: Text('Desktop 1280px'),
                icon: Icon(Icons.desktop_windows_outlined, size: 15),
              ),
              ButtonSegment(
                value: true,
                label: Text('Mobile 375px'),
                icon: Icon(Icons.smartphone_outlined, size: 15),
              ),
            ],
            selected: {_mobile},
            onSelectionChanged: (sel) =>
                setState(() => _mobile = sel.first),
          ),
        ],
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      content: SizedBox(
        width: dialogW,
        height: dialogH - 110,
        child: Container(
          decoration: BoxDecoration(
            color: tokens.ground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: tokens.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final availableW = constraints.maxWidth;
              final availableH = constraints.maxHeight;
              final renderW = _mobile
                  ? targetViewportWidth.clamp(280.0, availableW)
                  : targetViewportWidth;
              final scale = _mobile
                  ? 1.0
                  : (availableW / targetViewportWidth).clamp(0.35, 1.0);
              final scaledHeight = availableH / scale;

              return Center(
                child: SizedBox(
                  width: _mobile ? renderW : availableW,
                  height: availableH,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: renderW,
                      height: scaledHeight,
                      child: MediaQuery(
                        data: media.copyWith(
                          size: Size(renderW, scaledHeight),
                        ),
                        child: HomeThemeScope(
                          tokens: tokens,
                          child: TickerMode(
                            enabled: false,
                            child: ColoredBox(
                              color: tokens.ground,
                              child: CustomScrollView(
                                slivers: [
                                  SliverList.builder(
                                    itemCount: layout.sections.length,
                                    itemBuilder: (ctx, i) => KeyedSubtree(
                                      key: ValueKey(
                                        'preview-${layout.sections[i].id}',
                                      ),
                                      child: layout.sections[i].build(ctx),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Text(
            '${layout.sections.length} visible section(s) · ${tokens.displayFont}',
            style: AppTypography.caption,
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close Preview'),
        ),
      ],
    );
  }
}
