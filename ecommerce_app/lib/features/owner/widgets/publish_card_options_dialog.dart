import 'package:flutter/material.dart';

import '../../../core/models/erp_models.dart';

/// The "what shows on the storefront card" chooser shown **at publish time**.
///
/// Shared by the stock list (bulk publish) and the product form, so an owner
/// can revisit the same checkboxes later instead of being locked in at the
/// first publish.
///
/// Nothing is pre-ticked the first time: when [initial] is still the library
/// default the dialog opens blank and the shop owner decides every line.
/// Whatever they confirm is remembered and pre-ticked on the next publish.
Future<StorefrontCardDisplayConfig?> promptPublishCardOptions(
  BuildContext context, {
  required int count,
  required StorefrontCardDisplayConfig initial,
  String? title,
}) {
  var cfg = initial.isPristine
      ? StorefrontCardDisplayConfig.none
      : initial;
  return showDialog<StorefrontCardDisplayConfig>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) {
        Widget toggle(
          String heading,
          String subtitle,
          bool val,
          ValueChanged<bool> onChanged,
        ) {
          return CheckboxListTile(
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: val,
            onChanged: (v) => setDlg(() => onChanged(v ?? false)),
            title: Text(
              heading,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(subtitle, style: const TextStyle(fontSize: 11)),
          );
        }

        return AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(
            title ??
                'Publish $count Stock Item${count == 1 ? '' : 's'} to Storefront',
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF9F6),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFD4AF37)),
                    ),
                    child: const Text(
                      'Tick every detail customers will see on the Storefront '
                      'Product Card. Nothing is selected for you — and you can '
                      'come back and change these at any time.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 10),
                  toggle(
                    'Brand Name',
                    'e.g. AURELLE / ANTIQUE',
                    cfg.showBrand,
                    (v) => cfg = cfg.copyWith(showBrand: v),
                  ),
                  toggle(
                    'Design / Category Tag',
                    'e.g. Bridal Necklace, Solitaire Ring',
                    cfg.showDesign,
                    (v) => cfg = cfg.copyWith(showDesign: v),
                  ),
                  toggle(
                    'Metal & Purity Badge',
                    'e.g. 22K Gold, Silver 999',
                    cfg.showMetalPurity,
                    (v) => cfg = cfg.copyWith(showMetalPurity: v),
                  ),
                  toggle(
                    'Net Metal Weight',
                    'e.g. Net 77.360 g',
                    cfg.showNetWeight,
                    (v) => cfg = cfg.copyWith(showNetWeight: v),
                  ),
                  toggle(
                    'Stone / Gem Details',
                    'Display diamond, emerald, stone count & weight',
                    cfg.showStones,
                    (v) => cfg = cfg.copyWith(showStones: v),
                  ),
                  toggle(
                    'Gross Weight',
                    'e.g. Gross 80.360 g',
                    cfg.showGrossWeight,
                    (v) => cfg = cfg.copyWith(showGrossWeight: v),
                  ),
                  toggle(
                    'Wastage %',
                    'Show wastage percentage badge',
                    cfg.showWastage,
                    (v) => cfg = cfg.copyWith(showWastage: v),
                  ),
                  toggle(
                    'Making Charge',
                    'Show making charge rate / amount',
                    cfg.showMakingCharge,
                    (v) => cfg = cfg.copyWith(showMakingCharge: v),
                  ),
                  toggle(
                    'SKU Code',
                    'Display unique stock SKU on card',
                    cfg.showSku,
                    (v) => cfg = cfg.copyWith(showSku: v),
                  ),
                  toggle(
                    'Live Price (Today Rate)',
                    'Show valuation updated dynamically with daily bullion rates',
                    cfg.showPrice,
                    (v) => cfg = cfg.copyWith(showPrice: v),
                  ),
                  toggle(
                    'Rating & Reviews',
                    'Show star rating & review count',
                    cfg.showRating,
                    (v) => cfg = cfg.copyWith(showRating: v),
                  ),
                  toggle(
                    'Quick Add Button',
                    'Allow customers to add directly from listing card',
                    cfg.showQuickAdd,
                    (v) => cfg = cfg.copyWith(showQuickAdd: v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, cfg),
              icon: const Icon(Icons.publish_outlined, size: 17),
              label: Text(
                count == 1 ? 'Confirm' : 'Confirm & Publish ($count)',
              ),
            ),
          ],
        );
      },
    ),
  );
}
