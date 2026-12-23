import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../../core/models/notification.dart';
import '../../../core/models/user.dart';
import '../../../core/navigation/nav_helpers.dart';
import '../../../core/store/commerce_store.dart';
import '../../auth/providers/auth_provider.dart';
import '../../config/providers/business_config_provider.dart';
import '../../shell/site_footer.dart';

/// The buyer's notification feed, generated from real domain events.
///
/// Tapping a row marks it read and follows its route, so an order update
/// lands the shopper directly on that order.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, this.embeddedInOwner = false});

  final bool embeddedInOwner;

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final user = context.watch<AuthProvider>().user;
    final audience = user?.id ?? '';
    final isOwner = user?.role == UserRole.owner;

    final notes = store.notificationsFor(audience, isOwner: isOwner);
    final unread = notes.where((n) => !n.read).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF4FAF9),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            children: [
              // Breadcrumbs
              Row(
                children: [
                  Flexible(
                    child: InkWell(
                      onTap: () =>
                          navTo(context, embeddedInOwner ? '/owner' : '/app'),
                      child: Text(
                        embeddedInOwner ? 'Dashboard' : 'Home',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF526160),
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      '›',
                      style: TextStyle(fontSize: 14, color: Color(0xFF667574)),
                    ),
                  ),
                  Flexible(
                    child: InkWell(
                      onTap: () => navTo(
                        context,
                        embeddedInOwner ? '/owner/settings' : '/profile',
                      ),
                      child: Text(
                        embeddedInOwner ? 'Shop Settings' : 'Your Account',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF526160),
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      '›',
                      style: TextStyle(fontSize: 14, color: Color(0xFF667574)),
                    ),
                  ),
                  Flexible(
                    child: const Text(
                      'Notifications',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF141A1A),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Title and Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          unread > 0
                              ? 'Notifications ($unread unread)'
                              : 'Notifications',
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF141A1A),
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Real-time updates on orders, gold rate spikes, dispatch alerts, and store messages.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF526160),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (unread > 0)
                        TextButton(
                          onPressed: () =>
                              store.markAllRead(audience, isOwner: isOwner),
                          child: const Text('Mark all read'),
                        ),
                      if (notes.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear notifications',
                          icon: const Icon(Icons.clear_all_outlined),
                          onPressed: () => _confirmClear(
                            context,
                            store,
                            audience,
                            isOwner: isOwner,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),

              if (notes.isEmpty)
                _Empty(icon: config.icon)
              else
                for (final n in notes) ...[
                  _Row(
                    note: n,
                    accent: config.accentColor,
                    brand: config.primaryColor,
                    onOpen: () {
                      store.markNotificationRead(n.id);
                      if (n.title == 'Customer problem report') {
                        showDialog<void>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: Text(n.title),
                            content: SingleChildScrollView(
                              child: SelectableText(n.body),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        );
                        return;
                      }
                      final route = n.route;
                      if (route != null && route.isNotEmpty)
                        context.push(route);
                    },
                    onToggleRead: () =>
                        store.markNotificationRead(n.id, read: !n.read),
                  ),
                  const SizedBox(height: 8),
                ],

              if (!embeddedInOwner) ...[
                const SizedBox(height: 48),
                const SiteFooter(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmClear(
    BuildContext context,
    CommerceStore store,
    String audience, {
    bool isOwner = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear notifications?'),
        content: const Text('This removes your notification history.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      store.clearNotifications(audience, isOwner: isOwner);
    }
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.note,
    required this.accent,
    required this.brand,
    required this.onOpen,
    required this.onToggleRead,
  });

  final AppNotification note;
  final Color accent;
  final Color brand;
  final VoidCallback onOpen;
  final VoidCallback onToggleRead;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onOpen,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(note.type.icon, color: brand, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (!note.read) ...[
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: const BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                    Flexible(
                      child: Text(
                        note.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: Responsive.fontSize(context, mobile: 14),
                          fontWeight: note.read
                              ? FontWeight.w500
                              : FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  note.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: Responsive.fontSize(context, mobile: 12),
                    color: AppPalette.textSecondary,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _relative(note.createdAt),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: Responsive.fontSize(context, mobile: 11),
                    color: Colors.grey[400],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: note.read ? 'Mark unread' : 'Mark read',
            visualDensity: VisualDensity.compact,
            onPressed: onToggleRead,
            icon: Icon(
              note.read
                  ? Icons.mark_email_read_outlined
                  : Icons.mark_email_unread_outlined,
              size: 18,
              color: AppPalette.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 60, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'Nothing yet',
              style: TextStyle(
                fontSize: Responsive.fontSize(context, mobile: 16),
                fontWeight: FontWeight.w600,
                color: AppPalette.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Order updates and new arrivals show up here as they happen.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppPalette.textMuted,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _relative(DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.isNegative || diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  if (diff.inDays < 7) return '${diff.inDays} d ago';
  const names = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${time.day} ${names[time.month < 1 || time.month > 12 ? 0 : time.month - 1]}';
}
