import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../../core/models/user.dart';
import '../../../core/navigation/nav_helpers.dart';
import '../../../core/ui_messages.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/widgets/sign_out_action.dart';
import '../../config/providers/business_config_provider.dart';
import '../../shell/site_footer.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.showAppBar = false});

  final bool showAppBar;

  void _showMyProfile(BuildContext context, AppUser? user) {
    final nameCtrl = TextEditingController(text: user?.displayName ?? '');
    final phoneCtrl = TextEditingController(text: user?.phone ?? '');
    final emailCtrl = TextEditingController(
      text: (user?.hasRealEmail ?? false) ? user!.email : '',
    );
    var saving = false;
    String? errorMessage;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF08524F),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.person,
                  color: Color(0xFFD4AF37),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Edit Profile & Trade Details',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Color(0xFF08524F),
                  ),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameCtrl,
                  enabled: !saving,
                  decoration: const InputDecoration(
                    labelText: 'Legal Name / Business Entity',
                    prefixIcon: Icon(Icons.badge_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  enabled: !saving,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Registered Mobile Number',
                    prefixIcon: Icon(Icons.phone_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailCtrl,
                  enabled: !saving,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Business Email Address',
                    hintText: 'you@company.com',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                if (errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMessage!,
                    style: const TextStyle(color: Colors.red, fontSize: 12.5),
                  ),
                ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() {
                        saving = true;
                        errorMessage = null;
                      });
                      final err = await context.read<AuthProvider>().updateProfile(
                            name: nameCtrl.text,
                            phone: phoneCtrl.text,
                            email: emailCtrl.text,
                          );
                      if (!dialogContext.mounted) return;
                      if (err != null) {
                        setDlg(() {
                          saving = false;
                          errorMessage = err;
                        });
                        return;
                      }
                      Navigator.pop(dialogContext);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(UiMessages.updated('Profile credentials')),
                          backgroundColor: const Color(0xFF08524F),
                        ),
                      );
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF08524F),
                foregroundColor: const Color(0xFFD4AF37),
              ),
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFFD4AF37),
                      ),
                    )
                  : const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  void _showHelpSupport(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF08524F),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.support_agent,
                color: Color(0xFFD4AF37),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Aurelle Concierge & Support',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Color(0xFF08524F),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9F7F5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: const [
                    Icon(Icons.phone_in_talk, color: Color(0xFF08524F)),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Priority Trade Desk: +91 1800 212 9999',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: Color(0xFF08524F),
                            ),
                          ),
                          Text(
                            'Available Mon - Sat · 10:00 AM - 8:00 PM IST',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Frequently Asked Questions',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Color(0xFF08524F),
                ),
              ),
              const SizedBox(height: 8),
              _buildFaqItem(
                'How do I verify BIS Hallmarking?',
                'Each product carries a government-registered 6-character alphanumeric HUID laser inscribed alongside the BIS triangular mark.',
              ),
              _buildFaqItem(
                'What is the Lifetime Buyback Guarantee?',
                'We provide 100% buyback of pure gold bullion weight against prevailing live MCX gold market rates.',
              ),
              _buildFaqItem(
                'How is insured transit handled?',
                'All orders are shipped via armored high-security logistics with 100% door-to-door transit insurance.',
              ),
            ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  static Widget _buildFaqItem(String question, String answer) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '• $question',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12,
              color: Color(0xFF1E1E1E),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            answer,
            style: TextStyle(fontSize: 11, color: Colors.grey, height: 1.3),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final rules = context.watch<BusinessConfigProvider>().config.rules;
    final isOwner = user?.role == UserRole.owner;
    final details = [
      if (user?.phone.isNotEmpty ?? false) user!.phone,
      if (user?.hasRealEmail ?? false) user!.email,
    ].join('  ·  ');
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Breadcrumbs
                Row(
                  children: [
                    InkWell(
                      onTap: () => navTo(context, '/app'),
                      child: const Text(
                        'Home',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '›',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                    const Text(
                      'Your Account',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Page Title & Subtitle
                const Text(
                  'Your Account',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Manage your jewellery orders, saved addresses, verified trade credentials, and membership perks.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 20),

                // Customer Verified Identity Strip
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF08524F), Color(0xFF541220)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF08524F).withValues(alpha: 0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: const Color(
                              0xFFD4AF37,
                            ).withValues(alpha: 0.2),
                            foregroundColor: const Color(0xFFE4D6B7),
                            child: Text(
                              user?.initials ?? 'G',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFF3E5AB),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      user?.displayName ?? 'Guest account',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 19,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFFD4AF37,
                                        ).withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: const Color(
                                            0xFFD4AF37,
                                          ).withValues(alpha: 0.6),
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.verified,
                                            size: 13,
                                            color: Color(0xFF0B6E6A),
                                          ),
                                          SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              'VERIFIED B2B RETAILER',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFFF3E5AB),
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  details.isEmpty
                                      ? (user == null
                                            ? 'Sign in to sync your jewellery orders across devices'
                                            : user.role.label)
                                      : details,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: .75),
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFF3E5AB),
                          side: BorderSide(
                            color: const Color(
                              0xFFD4AF37,
                            ).withValues(alpha: 0.5),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () => _showMyProfile(context, user),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Edit Details'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Enterprise 8-Card Hub (Amazon / Flipkart layout)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final crossAxisCount = width > 700
                        ? 4
                        : (width > 550 ? 2 : 1);
                    return GridView.count(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      childAspectRatio: crossAxisCount == 4
                          ? 1.45
                          : (crossAxisCount == 2 ? 2.0 : 2.5),
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _HubTile(
                          icon: Icons.inventory_2_outlined,
                          iconColor: const Color(0xFFC48B28),
                          title: 'Your Orders',
                          subtitle:
                              'Track, return, download invoices or buy again',
                          onTap: () => navTo(context, '/orders'),
                        ),
                        _HubTile(
                          icon: Icons.location_on_outlined,
                          iconColor: const Color(0xFF2563EB),
                          title: 'Your Addresses',
                          subtitle:
                              'Edit delivery addresses & billing locations',
                          onTap: () => navTo(context, '/addresses'),
                        ),
                        _HubTile(
                          icon: Icons.favorite_border_rounded,
                          iconColor: const Color(0xFFE11D48),
                          title: 'Your Wishlist',
                          subtitle: 'Saved fine jewellery & bridal collections',
                          onTap: () => navTo(context, '/wishlist'),
                        ),
                        _HubTile(
                          icon: Icons.local_offer_outlined,
                          iconColor: const Color(0xFF16A34A),
                          title: 'Coupons & Deals',
                          subtitle: 'Explore making-charge waivers & discounts',
                          onTap: () => navTo(context, '/coupons'),
                        ),
                        _HubTile(
                          icon: Icons.storefront_outlined,
                          iconColor: const Color(0xFF7C3AED),
                          title: 'B2B Trade & GSTIN',
                          subtitle:
                              'Wholesale tax invoices & trade credentials',
                          onTap: () => _showMyProfile(context, user),
                        ),
                        _HubTile(
                          icon: Icons.monetization_on_outlined,
                          iconColor: const Color(0xFFD97706),
                          title: 'Bullion Rates & Ledger',
                          subtitle: 'Live 24K/22K metal rates & price alerts',
                          onTap: () => navTo(
                            context,
                            '/catalogue?category=Gold%20Coins%20%26%20Bars',
                          ),
                        ),
                        _HubTile(
                          icon: Icons.stars_outlined,
                          iconColor: const Color(0xFF0284C7),
                          title: 'Club Loyalty Points',
                          subtitle: 'Earn & redeem reward points on purchases',
                          onTap: () => navTo(context, '/loyalty'),
                        ),
                        _HubTile(
                          icon: Icons.support_agent_outlined,
                          iconColor: const Color(0xFF0D9488),
                          title: 'Concierge & Help',
                          subtitle:
                              'Frequently asked questions & WhatsApp care',
                          onTap: () => _showHelpSupport(context),
                        ),
                        _HubTile(
                          icon: Icons.assignment_outlined,
                          iconColor: const Color(0xFF6366F1),
                          title: 'Custom Orders',
                          subtitle:
                              'Create & track made-to-order jewellery requests',
                          onTap: () => navTo(context, '/custom-orders'),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 32),

                // Account Settings & Security Options
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ACCOUNT SETTINGS',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF64748B),
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _AccountAction(
                              icon: Icons.person_outline_rounded,
                              title: 'Personal Information',
                              subtitle: 'Edit name, phone and registered email',
                              onTap: () => _showMyProfile(context, user),
                            ),
                            _AccountAction(
                              icon: Icons.notifications_none_rounded,
                              title: 'Notifications',
                              subtitle:
                                  'Alerts, order updates and bullion rate triggers',
                              onTap: () => navTo(context, '/notifications'),
                            ),
                            _AccountAction(
                              icon: Icons.lock_outline_rounded,
                              title: 'Login & Security',
                              subtitle:
                                  'Password, biometric & account protection',
                              onTap: () => _showMyProfile(context, user),
                            ),
                            _AccountAction(
                              icon: Icons.palette_outlined,
                              title: 'Appearance & Settings',
                              subtitle: 'Theme, typography and brand palette',
                              onTap: () => navTo(context, '/settings'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'PREFERENCES & LOGOUT',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF64748B),
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Material(
                              color: Colors.transparent,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                leading: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEE2E2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.logout_rounded,
                                    color: Color(0xFFDC2626),
                                    size: 20,
                                  ),
                                ),
                                title: const Text(
                                  'Sign out',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFDC2626),
                                  ),
                                ),
                                subtitle: const Text(
                                  'Sign out of this session on this browser',
                                ),
                                onTap: () => confirmSignOut(context),
                              ),
                            ),
                            _AccountAction(
                              icon: Icons.language_outlined,
                              title: 'Country & Language',
                              subtitle: 'India · English (INR ₹)',
                              onTap: () {},
                            ),
                            _AccountAction(
                              icon: Icons.policy_outlined,
                              title: 'Privacy & Terms of Service',
                              subtitle: 'Legal policies and data rights',
                              onTap: () => navTo(context, '/privacy-policy'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 48),

                // Global Site Footer
                const SiteFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountAction extends StatelessWidget {
  const _AccountAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 15),
            child: Row(
              children: [
                Icon(icon, size: 21, color: AppPalette.textSecondary),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AppTypography.subtitle),
                      const SizedBox(height: 2),
                      Text(subtitle, style: AppTypography.caption),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppPalette.textHint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HubTile extends StatelessWidget {
  const _HubTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const Spacer(),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
