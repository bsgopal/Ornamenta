import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../constants/api_constants.dart';
import '../../../core/models/order.dart';
import '../../../core/pricing.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';

enum _KanbanColumn { todo, inProgress, ready, completed }

class _BoardTask {
  const _BoardTask({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.code,
    required this.column,
    required this.categoryLabel,
    required this.priorityScore,
    required this.priorityColor,
    required this.statusLabel,
    required this.progress,
    required this.assigneeName,
    required this.route,
    required this.createdAt,
    this.dueDate,
    this.amount,
    this.notes = '',
    this.attachments = const [],
    this.details = const [],
  });

  final String id;
  final String title;
  final String subtitle;
  final String code;
  final _KanbanColumn column;
  final String categoryLabel;
  final int priorityScore;
  final Color priorityColor;
  final String statusLabel;
  final double progress;
  final String assigneeName;
  final String route;
  final DateTime createdAt;
  final DateTime? dueDate;
  final double? amount;
  final String notes;
  final List<String> attachments;
  final List<(String Label, String Value)> details;
}

class DashboardKanbanBoard extends StatefulWidget {
  const DashboardKanbanBoard({
    super.key,
    required this.store,
    required this.erp,
    required this.ownerId,
    required this.currencySymbol,
  });

  final CommerceStore store;
  final ErpStore erp;
  final String ownerId;
  final String currencySymbol;

  @override
  State<DashboardKanbanBoard> createState() => _DashboardKanbanBoardState();
}

class _DashboardKanbanBoardState extends State<DashboardKanbanBoard> {
  String? _selectedId;
  int _drawerTab = 0;

  List<_BoardTask> _buildTasks() {
    final tasks = <_BoardTask>[];
    final erp = widget.erp;
    final storeOrders = widget.store.ordersForOwner(widget.ownerId);

    // 1. Custom Orders
    for (final c in erp.customOrders) {
      final st = c.status.name.toLowerCase();
      final col = switch (st) {
        'rejected' => _KanbanColumn.completed,
        'approved' when c.isConverted => _KanbanColumn.inProgress,
        'ready' => _KanbanColumn.ready,
        'completed' || 'delivered' => _KanbanColumn.completed,
        _ => _KanbanColumn.todo,
      };
      final progress = switch (col) {
        _KanbanColumn.todo => 0.20,
        _KanbanColumn.inProgress => 0.55,
        _KanbanColumn.ready => 0.85,
        _KanbanColumn.completed => 1.0,
      };
      final firstItem = c.items.isNotEmpty ? c.items.first : null;
      final imgs = c.items
          .expand((it) => it.designImages)
          .where((u) => u.trim().isNotEmpty)
          .map(ApiConstants.resolveMediaUrl)
          .toList();
      final estTotal = c.estimatedTotal ?? 0;
      tasks.add(
        _BoardTask(
          id: 'custom:${c.id}',
          title: (firstItem?.itemName.trim().isNotEmpty ?? false)
              ? firstItem!.itemName
              : 'Custom Order',
          subtitle: (c.reviewNotes ?? '').trim().isNotEmpty
              ? c.reviewNotes!.trim()
              : 'Custom order from ${c.customerName.isEmpty ? "Customer" : c.customerName}',
          code: c.erpOrderNumber.isNotEmpty
              ? c.erpOrderNumber
              : c.customOrderNumber,
          column: col,
          categoryLabel: 'Custom Order',
          priorityScore: col == _KanbanColumn.todo ? 8 : 6,
          priorityColor: const Color(0xFF141A1A),
          statusLabel: c.status.name,
          progress: progress,
          assigneeName: c.customerName.isEmpty ? 'Customer' : c.customerName,
          route: '/owner/orders',
          createdAt: c.createdAt ?? DateTime.now(),
          dueDate: c.effectiveDeliveryDate,
          amount: estTotal > 0 ? estTotal : null,
          notes: c.reviewNotes ?? (firstItem?.notes ?? ''),
          attachments: imgs,
          details: [
            ('Customer', c.customerName.isEmpty ? '—' : c.customerName),
            (
              'Metal / Purity',
              '${firstItem?.metal ?? ''} ${firstItem?.purity ?? ''}'.trim().isEmpty
                  ? '—'
                  : '${firstItem?.metal ?? ''} ${firstItem?.purity ?? ''}'.trim(),
            ),
            ('Order No.', c.customOrderNumber),
            if (c.erpOrderNumber.isNotEmpty) ('ERP Order', c.erpOrderNumber),
            if ((firstItem?.grossWeightGrams ?? 0) > 0)
              (
                'Gross Wt.',
                '${firstItem!.grossWeightGrams!.toStringAsFixed(2)} g',
              ),
          ],
        ),
      );
    }

    // 2. Workshop / Kaarigar Orders
    for (final w in erp.workshopOrders) {
      final st = w.status.toLowerCase();
      final col = switch (st) {
        'pending' || 'assigned' || 'issued' => _KanbanColumn.todo,
        'accepted' || 'in_progress' || 'crafting' => _KanbanColumn.inProgress,
        'ready' || 'completed' || 'returned' => _KanbanColumn.ready,
        'consumed' || 'settled' || 'cancelled' || 'delivered' =>
          _KanbanColumn.completed,
        _ => _KanbanColumn.inProgress,
      };
      final progress = switch (st) {
        'pending' || 'issued' => 0.15,
        'assigned' => 0.25,
        'accepted' => 0.40,
        'in_progress' || 'crafting' => 0.65,
        'ready' || 'completed' || 'returned' => 0.85,
        _ => 1.0,
      };
      final wImgs = w.images
          .where((u) => u.trim().isNotEmpty)
          .map(ApiConstants.resolveMediaUrl)
          .toList();
      tasks.add(
        _BoardTask(
          id: 'workshop:${w.id}',
          title: w.notes.trim().isNotEmpty
              ? w.notes.trim()
              : '${w.metal} ${w.purity} Order'.trim(),
          subtitle: w.kaarigarName.isNotEmpty
              ? 'Assigned to ${w.kaarigarName}'
              : 'Awaiting Kaarigar assignment',
          code: w.erpOrderNumber.isNotEmpty ? w.erpOrderNumber : w.orderNumber,
          column: col,
          categoryLabel: 'Workshop',
          priorityScore: col == _KanbanColumn.inProgress ? 7 : 5,
          priorityColor: const Color(0xFFB08D57),
          statusLabel: w.status.replaceAll('_', ' '),
          progress: progress,
          assigneeName: w.kaarigarName.isEmpty ? 'Unassigned' : w.kaarigarName,
          route: '/owner/workshop',
          createdAt: w.issuedAt,
          dueDate: w.effectiveDueDate,
          notes: w.notes,
          attachments: wImgs,
          details: [
            ('Kaarigar', w.kaarigarName.isEmpty ? '—' : w.kaarigarName),
            ('ERP Order', w.erpOrderNumber.isEmpty ? '—' : w.erpOrderNumber),
            ('Order No.', w.orderNumber.isEmpty ? '—' : w.orderNumber),
            ('Metal / Purity', '${w.metal} ${w.purity}'.trim()),
            ('Issued Wt.', '${w.issuedWeightGrams.toStringAsFixed(2)} g'),
          ],
        ),
      );
    }

    // 3. B2B / ERP Customer Orders
    for (final o in erp.customerOrders) {
      final st = o.status.toLowerCase();
      final dSt = o.deliveryStatus.toLowerCase();
      final col = (dSt == 'delivered' ||
              st == 'delivered' ||
              st == 'completed' ||
              st == 'cancelled')
          ? _KanbanColumn.completed
          : (st == 'ready' || st == 'billed' || dSt == 'shipped'
              ? _KanbanColumn.ready
              : (st == 'confirmed' || st == 'in_production'
                  ? _KanbanColumn.inProgress
                  : _KanbanColumn.todo));
      final progress = switch (col) {
        _KanbanColumn.todo => 0.20,
        _KanbanColumn.inProgress => 0.50,
        _KanbanColumn.ready => 0.80,
        _KanbanColumn.completed => 1.0,
      };
      tasks.add(
        _BoardTask(
          id: 'erp:${o.id}',
          title: o.customerName.isNotEmpty
              ? o.customerName
              : 'Customer Order',
          subtitle: 'Order ${o.orderNumber} · ${o.orderKind}',
          code: o.erpOrderNumber.isNotEmpty ? o.erpOrderNumber : o.orderNumber,
          column: col,
          categoryLabel: 'B2B Order',
          priorityScore: o.balanceDue > 0 ? 7 : 4,
          priorityColor: const Color(0xFF5C4736),
          statusLabel: o.status.replaceAll('_', ' '),
          progress: progress,
          assigneeName: o.customerName.isEmpty ? 'Customer' : o.customerName,
          route: '/owner/orders',
          createdAt: o.placedAt,
          dueDate: o.revisedDeliveryDate ?? o.expectedDeliveryDate ?? o.dueDate,
          amount: o.total > 0 ? o.total : null,
          notes: (o.customSpec['notes'] ?? '').toString(),
          details: [
            ('Customer', o.customerName.isEmpty ? '—' : o.customerName),
            ('Order No.', o.orderNumber),
            ('Payment', o.paymentStatus),
            ('Delivery', o.deliveryStatus),
            if (o.balanceDue > 0)
              (
                'Balance Due',
                Pricing.money(
                  o.balanceDue.round(),
                  currencySymbol: widget.currencySymbol,
                ),
              ),
          ],
        ),
      );
    }

    // 4. Storefront Orders (only recent 15 if board is light)
    for (final o in storeOrders.take(15)) {
      final col = switch (o.status) {
        OrderStatus.placed || OrderStatus.confirmed => _KanbanColumn.todo,
        OrderStatus.packed => _KanbanColumn.ready,
        OrderStatus.shipped || OrderStatus.outForDelivery =>
          _KanbanColumn.inProgress,
        OrderStatus.delivered ||
        OrderStatus.cancelled ||
        OrderStatus.returned =>
          _KanbanColumn.completed,
      };
      final progress = switch (col) {
        _KanbanColumn.todo => 0.25,
        _KanbanColumn.inProgress => 0.60,
        _KanbanColumn.ready => 0.85,
        _KanbanColumn.completed => 1.0,
      };
      tasks.add(
        _BoardTask(
          id: 'store:${o.id}',
          title: o.items.isNotEmpty ? o.items.first.name : 'Store Order',
          subtitle: '${o.items.length} item(s) · ${o.customerName}',
          code: o.id,
          column: col,
          categoryLabel: 'Storefront',
          priorityScore: 5,
          priorityColor: const Color(0xFF141A1A),
          statusLabel: o.status.label,
          progress: progress,
          assigneeName: o.customerName.isEmpty ? 'Buyer' : o.customerName,
          route: '/owner/orders',
          createdAt: o.placedAt,
          amount: o.subtotal > 0 ? o.subtotal.toDouble() : null,
          attachments: o.items
              .expand((it) => it.images)
              .where((u) => u.trim().isNotEmpty)
              .map(ApiConstants.resolveMediaUrl)
              .take(3)
              .toList(),
          details: [
            ('Order No.', o.id),
            ('Buyer', o.customerName.isEmpty ? '—' : o.customerName),
            ('Items', '${o.items.length}'),
            (
              'Subtotal',
              Pricing.money(o.subtotal, currencySymbol: widget.currencySymbol),
            ),
          ],
        ),
      );
    }

    return tasks;
  }

  String _formatDate(DateTime? d) {
    if (d == null) return 'Not set';
    final l = d.toLocal();
    const months = [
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
    return '${months[l.month - 1]} ${l.day}, ${l.year}';
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'OR';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  void _openTask(BuildContext context, _BoardTask task, bool wide) {
    setState(() {
      _selectedId = task.id;
      _drawerTab = 0;
    });
    if (!wide) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetCtx) => DraggableScrollableSheet(
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (_, controller) => ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: _DetailPanel(
              task: task,
              currencySymbol: widget.currencySymbol,
              activeTab: _drawerTab,
              onTabChanged: (i) => setState(() => _drawerTab = i),
              onClose: () => Navigator.of(sheetCtx).pop(),
              onOpenModule: () {
                Navigator.of(sheetCtx).pop();
                context.go(task.route);
              },
              formatDate: _formatDate,
              initials: _initials,
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasks = _buildTasks();
    final grouped = <_KanbanColumn, List<_BoardTask>>{
      _KanbanColumn.todo: [],
      _KanbanColumn.inProgress: [],
      _KanbanColumn.ready: [],
      _KanbanColumn.completed: [],
    };
    for (final t in tasks) {
      grouped[t.column]!.add(t);
    }

    final columns = [
      (
        col: _KanbanColumn.todo,
        title: 'To do',
        icon: Icons.pending_actions_outlined,
        route: '/owner/orders',
      ),
      (
        col: _KanbanColumn.inProgress,
        title: 'In progress',
        icon: Icons.construction_outlined,
        route: '/owner/workshop',
      ),
      (
        col: _KanbanColumn.ready,
        title: 'Ready / Billing',
        icon: Icons.receipt_long_outlined,
        route: '/owner/billing',
      ),
      (
        col: _KanbanColumn.completed,
        title: 'Completed',
        icon: Icons.check_circle_outline_rounded,
        route: '/owner/orders',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 920;
        final selectedTask = wide && _selectedId != null
            ? tasks.where((t) => t.id == _selectedId).firstOrNull
            : null;

        final board = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final c in columns) ...[
                _KanbanColumnView(
                  title: c.title,
                  icon: c.icon,
                  tasks: grouped[c.col]!,
                  selectedId: selectedTask?.id,
                  currencySymbol: widget.currencySymbol,
                  initials: _initials,
                  onAddTap: () => context.go(c.route),
                  onCardTap: (task) => _openTask(context, task, wide),
                ),
                const SizedBox(width: 14),
              ],
            ],
          ),
        );

        if (!wide || selectedTask == null) return board;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: board),
            Container(
              width: 390,
              margin: const EdgeInsets.fromLTRB(0, 8, 14, 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppPalette.divider),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 24,
                    offset: const Offset(-4, 6),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: _DetailPanel(
                task: selectedTask,
                currencySymbol: widget.currencySymbol,
                activeTab: _drawerTab,
                onTabChanged: (i) => setState(() => _drawerTab = i),
                onClose: () => setState(() => _selectedId = null),
                onOpenModule: () => context.go(selectedTask.route),
                formatDate: _formatDate,
                initials: _initials,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _KanbanColumnView extends StatelessWidget {
  const _KanbanColumnView({
    required this.title,
    required this.icon,
    required this.tasks,
    required this.selectedId,
    required this.currencySymbol,
    required this.initials,
    required this.onAddTap,
    required this.onCardTap,
  });

  final String title;
  final IconData icon;
  final List<_BoardTask> tasks;
  final String? selectedId;
  final String currencySymbol;
  final String Function(String) initials;
  final VoidCallback onAddTap;
  final ValueChanged<_BoardTask> onCardTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 286,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppPalette.surfaceMuted,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.divider.withValues(alpha: 0.7)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: const Color(0xFF141A1A)),
              const SizedBox(width: 7),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppPalette.divider),
                ),
                child: Text(
                  '${tasks.length}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.textSecondary,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Add / open',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add, size: 18),
                onPressed: onAddTap,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (tasks.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppPalette.divider.withValues(alpha: 0.6)),
              ),
              child: const Column(
                children: [
                  Icon(Icons.inbox_outlined, size: 24, color: AppPalette.textHint),
                  SizedBox(height: 6),
                  Text(
                    'No orders here yet',
                    style: TextStyle(fontSize: 12, color: AppPalette.textHint),
                  ),
                ],
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 560),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: tasks.length > 15 ? 15 : tasks.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final t = tasks[i];
                  return _BoardCard(
                    task: t,
                    selected: t.id == selectedId,
                    initials: initials(t.assigneeName),
                    onTap: () => onCardTap(t),
                  );
                },
              ),
            ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onAddTap,
            style: TextButton.styleFrom(
              alignment: Alignment.centerLeft,
              foregroundColor: AppPalette.textSecondary,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            ),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Add / manage', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({
    required this.task,
    required this.selected,
    required this.initials,
    required this.onTap,
  });

  final _BoardTask task;
  final bool selected;
  final String initials;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pct = (task.progress * 100).round();
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? const Color(0xFF141A1A) : AppPalette.divider,
              width: selected ? 1.6 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: selected ? 0.08 : 0.03),
                blurRadius: selected ? 12 : 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: task.priorityColor,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '${task.priorityScore}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: task.priorityColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      task.categoryLabel,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: task.priorityColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                task.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                task.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppPalette.textSecondary,
                ),
              ),
              if (task.attachments.isNotEmpty) ...[
                const SizedBox(height: 9),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.network(
                      task.attachments.first,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: AppPalette.surfaceMuted,
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.image_outlined,
                          color: AppPalette.textHint,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: const Color(0xFF141A1A),
                    child: Text(
                      initials,
                      style: const TextStyle(
                        color: Color(0xFFB08D57),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      task.code,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppPalette.textHint,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      value: task.progress,
                      strokeWidth: 2.2,
                      backgroundColor: AppPalette.divider,
                      color: const Color(0xFF141A1A),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '$pct%',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailPanel extends StatelessWidget {
  const _DetailPanel({
    required this.task,
    required this.currencySymbol,
    required this.activeTab,
    required this.onTabChanged,
    required this.onClose,
    required this.onOpenModule,
    required this.formatDate,
    required this.initials,
  });

  final _BoardTask task;
  final String currencySymbol;
  final int activeTab;
  final ValueChanged<int> onTabChanged;
  final VoidCallback onClose;
  final VoidCallback onOpenModule;
  final String Function(DateTime?) formatDate;
  final String Function(String) initials;

  @override
  Widget build(BuildContext context) {
    final pct = (task.progress * 100).round();
    return ColoredBox(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 6),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Close',
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Open full screen',
                  onPressed: onOpenModule,
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 20),
              children: [
                Text(
                  task.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppPalette.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                _MetaRow(
                  icon: Icons.flag_outlined,
                  label: 'Priority',
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: task.priorityColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${task.priorityScore}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                _MetaRow(
                  icon: Icons.adjust_rounded,
                  label: 'Status',
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3EFE7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      task.statusLabel.toUpperCase(),
                      style: const TextStyle(
                        color: Color(0xFF4A0E17),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                _MetaRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Created date',
                  child: Text(
                    formatDate(task.createdAt),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _MetaRow(
                  icon: Icons.event_outlined,
                  label: 'Due date',
                  child: Text(
                    formatDate(task.dueDate),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _MetaRow(
                  icon: Icons.timelapse_rounded,
                  label: 'Progress',
                  child: Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: task.progress,
                            minHeight: 7,
                            backgroundColor: AppPalette.surfaceMuted,
                            color: const Color(0xFF141A1A),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$pct%',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                _MetaRow(
                  icon: Icons.person_outline,
                  label: 'Assignee',
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 11,
                        backgroundColor: const Color(0xFF4A0E17),
                        child: Text(
                          initials(task.assigneeName),
                          style: const TextStyle(
                            color: Color(0xFFD8C39A),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          task.assigneeName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppPalette.surfaceMuted,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    task.notes.isNotEmpty ? task.notes : task.subtitle,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppPalette.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ),
                if (task.attachments.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Row(
                    children: [
                      Icon(Icons.attach_file_rounded, size: 16),
                      SizedBox(width: 6),
                      Text(
                        'Attachments',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 68,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: task.attachments.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          task.attachments[i],
                          width: 68,
                          height: 68,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 68,
                            height: 68,
                            color: AppPalette.surfaceMuted,
                            child: const Icon(Icons.image_outlined, size: 20),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    _TabBtn(
                      label: 'Details',
                      count: task.details.length,
                      selected: activeTab == 0,
                      onTap: () => onTabChanged(0),
                    ),
                    const SizedBox(width: 14),
                    _TabBtn(
                      label: 'Summary',
                      selected: activeTab == 1,
                      onTap: () => onTabChanged(1),
                    ),
                  ],
                ),
                const Divider(height: 16),
                if (activeTab == 0)
                  for (final d in task.details)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 112,
                            child: Text(
                              d.$1,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppPalette.textHint,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              d.$2,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppPalette.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                else
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppPalette.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reference: ${task.code}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (task.amount != null)
                          Text(
                            'Amount: ${Pricing.money(task.amount!.round(), currencySymbol: currencySymbol)}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF4A0E17),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          'Current stage: ${task.statusLabel.toUpperCase()} ($pct%)',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppPalette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onOpenModule,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF141A1A),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: Text('Open ${task.categoryLabel}'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.label,
    required this.child,
  });

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          Icon(icon, size: 15, color: AppPalette.textHint),
          const SizedBox(width: 8),
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppPalette.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Align(alignment: Alignment.centerLeft, child: child),
          ),
        ],
      ),
    );
  }
}

class _TabBtn extends StatelessWidget {
  const _TabBtn({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? const Color(0xFF141A1A) : Colors.transparent,
              width: 2.2,
            ),
          ),
        ),
        child: Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected
                    ? AppPalette.textPrimary
                    : AppPalette.textSecondary,
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppPalette.surfaceMuted,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.textSecondary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
