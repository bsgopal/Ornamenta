import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../auth/providers/auth_provider.dart';
import '../../auth/widgets/sign_out_action.dart';
import '../../settings/providers/appearance_provider.dart';
import '../../../core/ui_messages.dart';

/// Unified Owner ERP Shop Settings & Logged-in Account screen.
/// Uses the same ERP card layout as Company Profile and SKU Settings so the
/// sidebar menu bar and top logged-in user bar remain visible and consistent.
class OwnerSettingsScreen extends StatefulWidget {
  const OwnerSettingsScreen({super.key});

  @override
  State<OwnerSettingsScreen> createState() => _OwnerSettingsScreenState();
}

class _OwnerSettingsScreenState extends State<OwnerSettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  bool _synced = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  void _sync(AuthProvider auth) {
    if (_synced || auth.user == null) return;
    _synced = true;
    _nameCtrl.text = auth.user!.name;
    _emailCtrl.text = auth.user!.email;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final appearance = context.watch<AppearanceProvider?>();
    final user = auth.user;
    _sync(auth);

    return Scaffold(
      appBar: AppBarWidget(
        title: 'Shop Settings & Logged-in Account',
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: OutlinedButton.icon(
              onPressed: () => confirmSignOut(context),
              icon: const Icon(Icons.logout_outlined, size: 18),
              label: const Text('Sign Out'),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 720;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: const Color(0xFF380B13),
                                  child: Text(
                                    user?.initials ?? 'U',
                                    style: const TextStyle(
                                      color: Color(0xFFD8C39A),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user?.name.isNotEmpty == true ? user!.name : (user?.phone ?? 'Logged-in User'),
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${user?.role.label ?? 'Owner'} • ${user?.phone ?? ''}',
                                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 28),
                            if (wide)
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _nameCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Logged-in Person Name *',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: TextField(
                                      controller: _emailCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Account Email',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else ...[
                              TextField(
                                controller: _nameCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Logged-in Person Name *',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _emailCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Account Email',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Align(
                              alignment: Alignment.centerRight,
                              child: FilledButton.icon(
                                onPressed: () {
                                  final name = _nameCtrl.text.trim();
                                  if (name.isEmpty) return;
                                  auth.updateUserDetails(
                                    name: name,
                                    email: _emailCtrl.text.trim(),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(UiMessages.updated('Account name'))),
                                  );
                                },
                                icon: const Icon(Icons.save_outlined, size: 18),
                                label: const Text('Update Account Name'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (appearance != null)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Display Theme',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 12),
                              SegmentedButton<ThemeMode>(
                                segments: const [
                                  ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Light')),
                                  ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Dark')),
                                  ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_outlined), label: Text('System')),
                                ],
                                selected: {appearance.themeMode},
                                onSelectionChanged: (v) => appearance.setThemeMode(v.first),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Quick Admin & Configuration Shortcuts',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => context.go('/owner/company'),
                                  icon: const Icon(Icons.business_outlined, size: 18),
                                  label: const Text('Company Profile & Invoice Terms'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => context.go('/owner/company/sku'),
                                  icon: const Icon(Icons.qr_code_2_outlined, size: 18),
                                  label: const Text('SKU & Auto-Batch Settings'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => context.go('/owner/staff'),
                                  icon: const Icon(Icons.badge_outlined, size: 18),
                                  label: const Text('Staff & Permissions'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => context.go('/owner/notifications'),
                                  icon: const Icon(Icons.notifications_outlined, size: 18),
                                  label: const Text('Notifications'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
