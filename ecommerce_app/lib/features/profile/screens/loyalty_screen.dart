import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';

import '../../../core/navigation/nav_helpers.dart';
import '../../shell/site_footer.dart';

/// Club Loyal Programme balance and ledger (§10.2).
class LoyaltyScreen extends StatelessWidget {
  const LoyaltyScreen({super.key});

  static const int balance = 1250;

  static const _ledger = [
    ('Order ORD-1042', '+120 pts', '26 Sep 2026'),
    ('Redeemed at checkout', '−300 pts', '12 Sep 2026'),
    ('Order ORD-1018', '+240 pts', '2 Sep 2026'),
    ('Welcome bonus', '+100 pts', '14 Aug 2026'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            children: [
              // Breadcrumbs
              Row(
                children: [
                  InkWell(
                    onTap: () => navTo(context, '/app'),
                    child: const Text('Home', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('›', style: TextStyle(fontSize: 14, color: Color(0xFF94A3B8))),
                  ),
                  InkWell(
                    onTap: () => navTo(context, '/profile'),
                    child: const Text('Your Account', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('›', style: TextStyle(fontSize: 14, color: Color(0xFF94A3B8))),
                  ),
                  const Text('Loyalty Points', style: TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 16),

              // Title
              const Text(
                'Club Loyalty Points & Rewards',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Earn points on every hallmarked gold and diamond purchase. Redeem directly at checkout.',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 24),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF380B13), Color(0xFF541220)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CLUB LOYAL PRIVILEGE',
                      style: AppTypography.overline.copyWith(
                        color: const Color(0xFFF0C14B),
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      '$balance points',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Worth ₹$balance at checkout, redeemable up to 20% of your cart value.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .8),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Text('RECENT ACTIVITY', style: AppTypography.overline),
              const SizedBox(height: AppSpacing.sm),
              for (final entry in _ledger)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      borderRadius: AppRadius.allSm,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(entry.$1, style: AppTypography.body),
                        ),
                        Text(
                          entry.$2,
                          style: AppTypography.label.copyWith(
                            color: entry.$2.startsWith('+')
                                ? AppPalette.success
                                : AppPalette.textSecondary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Text(entry.$3, style: AppTypography.caption),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Points post after the return window closes and can be '
                'redeemed from the cart. See the CLP Terms for details.',
                style: AppTypography.caption.copyWith(height: 1.6),
              ),
              const SizedBox(height: 48),
              const SiteFooter(),
            ],
          ),
        ),
      ),
    );
  }
}
