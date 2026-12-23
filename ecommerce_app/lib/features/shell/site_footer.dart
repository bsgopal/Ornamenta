import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';
import 'package:provider/provider.dart';

import '../../core/navigation/nav_helpers.dart';
import '../config/providers/business_config_provider.dart';
import '../home/home_tokens.dart';
import 'contact_actions.dart';

/// Site footer (architecture Â§5.8): link columns Â· newsletter + social +
/// app block Â· copyright.
///
/// Compact renders each column as a collapsible accordion; newsletter and
/// copyright stay open. Desktop renders five columns in one row.
class SiteFooter extends StatefulWidget {
  const SiteFooter({super.key});

  /// Footer link columns (§5.8) — public so the route-map test can walk
  /// every target.
  static const linkColumns = <String, List<List<String>>>{
    'About Us': [
      ['About Us', '/world-of-kirtilals'],
      ['Blog', '/blog/country/kirtilals-india'],
      ['F.A.Q.', '/faq'],
      ['Give Feedback', '/feedback'],
    ],
    'Customer Delight': [
      ['Contact Us', '/contactusform'],
    ],
    'Policies': [
      ['Privacy Policy', '/privacy-policy'],
      ['Shipping & Returns', '/shipping-and-return-policy'],
      ['Investors', '/investors'],
      ['Terms of Service', '/terms-and-conditions'],
      ['CLP Terms & Conditions', '/clp-terms'],
    ],
    'Services': [
      ['Bespoke', '/bespoke'],
      ['Our Store', '/tryinstore'],
    ],
  };

  @override
  State<SiteFooter> createState() => _SiteFooterState();
}

class _SiteFooterState extends State<SiteFooter> {
  final _emailController = TextEditingController();
  String? _newsletterMessage;
  bool _subscribed = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }



  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final brandName = config.name.trim().isNotEmpty
        ? config.name.trim().split(' ').first.toUpperCase()
        : 'ORNAMENTA';
    final wide = MediaQuery.sizeOf(context).width >= 780;
    final hPad = wide ? 48.0 : 20.0;

    return Material(
      color: const Color(0xFF08524F),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 40, hPad, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Centered Champagne Gold Wordmark with hairline rules
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 1,
                        color: const Color(0xFF283A38),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          Text(
                            brandName,
                            style: const TextStyle(
                              fontFamily: 'PlayfairDisplay',
                              fontSize: 22,
                              letterSpacing: 3.0,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFE6D3A3),
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Crafted To Shine',
                            style: TextStyle(
                              fontFamily: 'PlayfairDisplay',
                              fontStyle: FontStyle.italic,
                              fontSize: 11,
                              color: Color(0xFF8CA5A2),
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 1,
                        color: const Color(0xFF283A38),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 34),

                // 4 Link Columns (aqua-mint headers + crisp light links)
                wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final entry in SiteFooter.linkColumns.entries)
                            Expanded(
                              child: _gemoraLinkColumn(entry.key, entry.value),
                            ),
                        ],
                      )
                    : Wrap(
                        spacing: 24,
                        runSpacing: 22,
                        children: [
                          for (final entry in SiteFooter.linkColumns.entries)
                            SizedBox(
                              width: 150,
                              child: _gemoraLinkColumn(entry.key, entry.value),
                            ),
                        ],
                      ),
                const SizedBox(height: 34),

                // Newsletter Signup Row (never clips!)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 14,
                  children: [
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          size: 16,
                          color: Color(0xFFE6D3A3),
                        ),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Be the First to Discover New Collections',
                            style: TextStyle(
                              fontFamily: 'PlayfairDisplay',
                              fontStyle: FontStyle.italic,
                              fontSize: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: wide ? 260 : 210,
                          height: 40,
                          child: TextField(
                            controller: _emailController,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Email address',
                              hintStyle: const TextStyle(
                                color: Color(0xFF7B9391),
                                fontSize: 12,
                              ),
                              filled: true,
                              fillColor: const Color(0xFF0F201E),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(3),
                                borderSide: const BorderSide(
                                  color: Color(0xFF283A38),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(3),
                                borderSide: const BorderSide(
                                  color: Color(0xFF72C6C0),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 40,
                          child: FilledButton(
                            onPressed: () {
                              final email = _emailController.text.trim();
                              if (email.isEmpty || !email.contains('@')) {
                                setState(() {
                                  _newsletterMessage =
                                      'Please enter a valid email address.';
                                  _subscribed = false;
                                });
                                return;
                              }
                              setState(() {
                                _subscribed = true;
                                _newsletterMessage =
                                    'Subscribed! Watch your inbox for new arrivals.';
                                _emailController.clear();
                              });
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFE6D3A3),
                              foregroundColor: const Color(0xFF08524F),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(3),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                              ),
                            ),
                            child: const Text(
                              'Sign Up',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (_newsletterMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _newsletterMessage!,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: _subscribed
                          ? const Color(0xFF72C6C0)
                          : const Color(0xFFE6D3A3),
                    ),
                  ),
                ],
                const SizedBox(height: 28),
                Container(height: 1, color: const Color(0xFF1F302E)),
                const SizedBox(height: 16),

                // Bottom Social + Copyright Row
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final icon in const [
                          Icons.camera_alt_outlined,
                          Icons.play_circle_outline,
                          Icons.public_outlined,
                          Icons.mail_outline,
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF334A47),
                                ),
                              ),
                              child: Icon(
                                icon,
                                size: 14,
                                color: const Color(0xFFD4DFDE),
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      '© 2026 ${config.name.trim().isNotEmpty ? config.name.trim() : "Ornamenta"}. All Rights Reserved.',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF8CA5A2),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _gemoraLinkColumn(String heading, List<List<String>> links) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          heading,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF72C6C0),
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 12),
        for (final link in links)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => navTo(context, link[1]),
              child: Text(
                link[0],
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFD4DFDE),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _wideColumns(ResolvedHomeTokens tokens) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in SiteFooter.linkColumns.entries)
          Expanded(child: _linkColumn(entry.key, entry.value, tokens)),
        const SizedBox(width: AppSpacing.xxl),
        Expanded(flex: 2, child: _newsletterBlock()),
      ],
    );
  }

  Widget _compactColumns(ResolvedHomeTokens tokens) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in SiteFooter.linkColumns.entries)
          _accordionColumn(entry.key, entry.value, tokens),
        Divider(height: 1, color: tokens.hairline),
        const SizedBox(height: AppSpacing.lg),
        _newsletterBlock(),
      ],
    );
  }

  Widget _linkColumn(
    String heading,
    List<List<String>> links,
    ResolvedHomeTokens tokens,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Text(
            heading.toUpperCase(),
            style: AppTypography.footerHeading.copyWith(color: tokens.ink),
          ),
        ),
        for (final link in links)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: InkWell(
              onTap: () => navTo(context, link[1]),
              child: Text(
                link[0],
                style: AppTypography.caption.copyWith(
                  color: tokens.inkMuted,
                ),
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }

  Widget _accordionColumn(
    String heading,
    List<List<String>> links,
    ResolvedHomeTokens tokens,
  ) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: AppSpacing.md),
        title: Text(
          heading.toUpperCase(),
          style: AppTypography.footerHeading.copyWith(color: tokens.ink),
        ),
        iconColor: tokens.accent,
        collapsedIconColor: tokens.inkMuted,
        children: [
          for (final link in links)
            Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                onTap: () => navTo(context, link[1]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    link[0],
                    style: AppTypography.caption.copyWith(
                      color: tokens.inkMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _newsletterBlock() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('JOIN OUR EMAIL LIST', style: AppTypography.footerHeading),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Please sign me up to receive information about new designs and '
          'exclusive events.',
          style: AppTypography.caption.copyWith(
            color: AppPalette.textSupporting,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 42,
                child: TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  style: AppTypography.caption.copyWith(fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: 'Your email address',
                    hintStyle: TextStyle(fontSize: 13),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  onSubmitted: (_) => _subscribe(),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            SizedBox(
              height: 42,
              child: FilledButton(
                onPressed: _subscribe,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  backgroundColor: AppPalette.copper,
                  textStyle: AppTypography.buttonUppercase.copyWith(
                    fontSize: 12,
                  ),
                ),
                child: const Text('SUBSCRIBE'),
              ),
            ),
          ],
        ),
        if (_newsletterMessage != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            _newsletterMessage!,
            style: AppTypography.caption.copyWith(
              color: _subscribed ? AppPalette.success : AppPalette.error,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          spacing: AppSpacing.lg,
          children: [
            for (final social in const [
              ('Facebook', 'https://www.facebook.com/kirtilalsonline'),
              ('Instagram', 'https://www.instagram.com/kirtilalsonline'),
              ('YouTube', 'https://www.youtube.com/kirtilalsonline/'),
              ('Pinterest', 'https://in.pinterest.com/kirtilalsonline/'),
            ])
              InkWell(
                onTap: () => showContactSheet(
                  context,
                  title: social.$1,
                  line1: social.$2,
                ),
                child: Text(
                  social.$1,
                  style: AppTypography.caption.copyWith(
                    color: AppPalette.copperDark,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                    decorationColor: AppPalette.copperTint,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  void _subscribe() {
    final email = _emailController.text.trim();
    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
    setState(() {
      _subscribed = valid;
      _newsletterMessage = valid
          ? 'Thank you — you are on the list.'
          : 'Please enter a valid email address.';
      if (valid) _emailController.clear();
    });
  }

  Widget _copyright(String brandName, ResolvedHomeTokens tokens) {
    return Container(
      color: tokens.ink,
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.pageInset(context),
        vertical: AppSpacing.lg,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
          child: Text(
            '© $brandName',
            style: AppTypography.caption.copyWith(
              color: tokens.surface.withValues(alpha: 0.72),
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}
