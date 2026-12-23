import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/models/coupon.dart';
import '../../../core/navigation/nav_helpers.dart';
import '../../../core/pricing.dart';
import '../../../core/store/commerce_store.dart';
import '../../config/providers/business_config_provider.dart';
import '../../shell/site_footer.dart';

/// The account's coupon wallet (§10.2): every store coupon with the same
/// eligible / needs-more / applied states the mini-cart shows.
class CouponsScreen extends StatelessWidget {
  const CouponsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final padding = Responsive.padding(context);
    final subtotal = store.cartSubtotal;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F6),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            children: [
              // Breadcrumbs
              Row(
                children: [
                  InkWell(
                    onTap: () => navTo(context, '/app'),
                    child: const Text('Home', style: TextStyle(fontSize: 13, color: Color(0xFF5F6B70))),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('›', style: TextStyle(fontSize: 14, color: Color(0xFF667574))),
                  ),
                  InkWell(
                    onTap: () => navTo(context, '/profile'),
                    child: const Text('Your Account', style: TextStyle(fontSize: 13, color: Color(0xFF5F6B70))),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('›', style: TextStyle(fontSize: 14, color: Color(0xFF667574))),
                  ),
                  const Text('Coupons & Offers', style: TextStyle(fontSize: 13, color: Color(0xFF1F2A2E), fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 16),

              // Title
              const Text(
                'Coupons & Offers',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F2A2E),
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Coupons apply to your order subtotal. Making-charge waivers and festival vouchers update in real-time with your bag.',
                style: TextStyle(fontSize: 13, color: Color(0xFF5F6B70)),
              ),
              const SizedBox(height: 24),

              for (final coupon in store.coupons) ...[
                _CouponCard(
                  coupon: coupon,
                  status: couponStatusOf(
                    coupon: coupon,
                    subtotal: subtotal,
                    isApplied: store.appliedCoupon?.code == coupon.code,
                  ),
                  currency: config.currencySymbol,
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              const SizedBox(height: 48),
              const SiteFooter(),
            ],
          ),
        ),
      ),
    );
  }
}

class _CouponCard extends StatelessWidget {
  const _CouponCard({
    required this.coupon,
    required this.status,
    required this.currency,
  });

  final Coupon coupon;
  final CouponStatus status;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      CouponStatus.applied => ('Applied', AppPalette.success),
      CouponStatus.eligible => ('Eligible', AppPalette.copper),
      CouponStatus.needsMore => (
        'Add ${Pricing.money(coupon.missingFor(context.read<CommerceStore>().cartSubtotal), currencySymbol: currency)} more',
        AppPalette.textSecondary,
      ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.allMd,
        border: Border.all(
          color: status == CouponStatus.applied
              ? AppPalette.success
              : AppPalette.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  coupon.code,
                  style: AppTypography.subtitle.copyWith(letterSpacing: 1.2),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  coupon.description,
                  style: AppTypography.caption.copyWith(height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: AppRadius.allPill,
            ),
            child: Text(
              label,
              style: AppTypography.label.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
