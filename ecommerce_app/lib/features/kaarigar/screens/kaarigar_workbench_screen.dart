import 'dart:math' as math;

import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/models/masters.dart';
import '../../../core/services/binary_media_service.dart';
import '../../../core/services/universal_media_picker.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../auth/widgets/sign_out_action.dart';
import '../../owner/widgets/order_media_preview.dart';
import '../../shell/app_header.dart';
import '../../shell/nav_drawer.dart';

const _ivoryBg = Color(0xFFF4FAF9);
const _champagneSurface = Color(0xFFF4EDE0);
const _softChampagne = Color(0xFFFBF8F2);
const _cardBorder = Color(0xFFDDE7E6);
const _antiqueGold = Color(0xFF8B6B3E);
const _goldBorder = Color(0xFFC5E3E0);
const _deepUmber = Color(0xFF141A1A);
const _mutedBronze = Color(0xFF7A6A55);

enum _QueueFilter { all, issued, inProgress, delivered, overdue }

/// Unified 3-Tab Kaarigar Artisan Atelier Workbench (`/kaarigar` & `/kaarigar/workbench`).
/// Renders strictly live PostgreSQL orders in a clean ERP detail table format.
class KaarigarWorkbenchScreen extends StatefulWidget {
  const KaarigarWorkbenchScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<KaarigarWorkbenchScreen> createState() =>
      _KaarigarWorkbenchScreenState();
}

class _KaarigarWorkbenchScreenState extends State<KaarigarWorkbenchScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchCtrl = TextEditingController();
  _QueueFilter _filter = _QueueFilter.all;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshAll());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshAll() async {
    if (!mounted) return;
    setState(() => _refreshing = true);
    try {
      final erp = context.read<ErpStore>();
      await Future.wait([
        erp.fetchMyKaarigarProfile(),
        erp.fetchMyWorkshopOrders(),
        erp.fetchMyConsumptionLogs(),
        erp.fetchMyKaarigarPayments(),
      ]);
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  ErpKaarigarModel? _activeArtisan(ErpStore erp) => erp.kaarigars.firstOrNull;

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final artisan = _activeArtisan(erp);
    final vis = artisan?.visibility ?? const ErpKaarigarVisibility();
    final hasDrawer = MediaQuery.sizeOf(context).width < 1200;

    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab.clamp(0, 2),
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: _ivoryBg,
        drawer: hasDrawer ? const NavDrawer() : null,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              AppHeader(
                onMenu: () => _scaffoldKey.currentState?.openDrawer(),
                showSubNav: false,
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: Color(0xFFDDE7E6)),
                    bottom: BorderSide(color: _cardBorder),
                  ),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: TabBar(
                        labelColor: _deepUmber,
                        unselectedLabelColor: _mutedBronze,
                        indicatorColor: _antiqueGold,
                        indicatorWeight: 3,
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        tabs: [
                          Tab(
                            icon: Icon(Icons.handyman_outlined, size: 17),
                            text: 'Bench Queue',
                          ),
                          Tab(
                            icon: Icon(Icons.receipt_long_outlined, size: 17),
                            text: 'Consumption & Returns',
                          ),
                          Tab(
                            icon: Icon(Icons.payments_outlined, size: 17),
                            text: 'Wages & Settlements',
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh Workbench',
                      onPressed: _refreshing ? null : _refreshAll,
                      icon: _refreshing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, color: _deepUmber),
                    ),
                    IconButton(
                      tooltip: 'Sign out',
                      onPressed: () => confirmSignOut(context),
                      icon: const Icon(Icons.logout_rounded, color: _deepUmber),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _buildBenchQueueTab(context, erp, artisan, vis),
                    _buildConsumptionTab(context, erp, vis),
                    _buildWagesTab(context, erp, artisan, vis),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _centeredBody({required List<Widget> children}) {
    return SizedBox(
      width: double.infinity,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: children,
      ),
    );
  }

  Widget _buildBenchQueueTab(
    BuildContext context,
    ErpStore erp,
    ErpKaarigarModel? artisan,
    ErpKaarigarVisibility vis,
  ) {
    final orders = erp.workshopOrders;
    final errorMsg = erp.kaarigarProfileError ?? erp.kaarigarOrdersError;
    final filtered = _filteredOrders(orders);

    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: _centeredBody(
        children: [
          _AtelierSummaryHeader(artisan: artisan, orders: orders, vis: vis),
          if (errorMsg != null) ...[
            const SizedBox(height: 12),
            _ErrorBanner(message: errorMsg, onRetry: _refreshAll),
          ],
          const SizedBox(height: 14),
          if (!vis.orders)
            const _PermissionNoticeCard(
              icon: Icons.visibility_off_outlined,
              title: 'Order Queue Hidden',
              subtitle:
                  'Your store owner has temporarily restricted order visibility for your account.',
            )
          else ...[
            _buildSearchAndFilters(orders),
            const SizedBox(height: 12),
            _AtelierTableShell(
              minWidth: 1120,
              emptyIcon: Icons.inventory_2_outlined,
              emptyTitle: orders.isEmpty
                  ? 'No workshop orders assigned yet'
                  : 'No workshop lots match this filter',
              emptySubtitle: orders.isEmpty
                  ? 'New workshop orders assigned by your store owner will appear here live.'
                  : 'Try clearing your search or switching back to "All" to view active jobs.',
              isEmpty: filtered.isEmpty,
              columns: const [
                DataColumn(label: Text('WO # & Issued')),
                DataColumn(label: Text('Metal & Craft Spec')),
                DataColumn(label: Text('Status & Due')),
                DataColumn(label: Text('Issued (g)'), numeric: true),
                DataColumn(label: Text('Consumed / Ret'), numeric: true),
                DataColumn(label: Text('On Bench (g)'), numeric: true),
                DataColumn(label: Text('Instructions & Media')),
                DataColumn(label: Text('Actions')),
              ],
              rows: filtered.map((order) {
                final st = WorkshopOrderStatus.fromName(order.status);
                return DataRow(
                  color: order.isOverdue
                      ? const WidgetStatePropertyAll(Color(0xFFFFF8F8))
                      : null,
                  cells: [
                    DataCell(
                      InkWell(
                        onTap: () => _openOrderDetailsDialog(
                          context,
                          erp,
                          order,
                          artisan,
                          vis,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.orderNumber,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: _deepUmber,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                            Text(
                              _formatShortDate(order.issuedAt),
                              style: const TextStyle(
                                fontSize: 11,
                                color: _mutedBronze,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 190),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${order.metal.isNotEmpty ? order.metal : 'Metal TBD'}'
                              '${order.purity.isNotEmpty ? ' · ${order.purity}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _deepUmber,
                              ),
                            ),
                            Text(
                              '${order.customerOrderId != null ? 'Custom Atelier Lot' : 'Workshop Stock Lot'}'
                              '${order.hsnCode.isNotEmpty ? ' · HSN ${order.hsnCode}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: _mutedBronze,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    DataCell(
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _StatusPill(
                            label: order.notes.contains('[Rework')
                                ? 'Rework / ${st.label}'
                                : st.label,
                            bg: order.isCompleted
                                ? const Color(0xFFECFDF3)
                                : order.notes.contains('[Rework')
                                ? const Color(0xFFF3E8FF)
                                : _champagneSurface,
                            fg: order.isCompleted
                                ? const Color(0xFF067647)
                                : order.notes.contains('[Rework')
                                ? const Color(0xFF6B21A8)
                                : _deepUmber,
                          ),
                          if (vis.delivery) _dueBadge(order),
                        ],
                      ),
                    ),
                    DataCell(
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            order.issuedWeightGrams > 0
                                ? '${order.issuedWeightGrams.toStringAsFixed(3)} g'
                                : 'Awaiting',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: order.issuedWeightGrams > 0
                                  ? _deepUmber
                                  : const Color(0xFFB45309),
                            ),
                          ),
                          if (order.materials.isNotEmpty)
                            Text(
                              '${order.materials.length} lot(s)',
                              style: const TextStyle(
                                fontSize: 11,
                                color: _mutedBronze,
                              ),
                            ),
                        ],
                      ),
                    ),
                    DataCell(
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${order.consumedWeightGrams.toStringAsFixed(3)} g',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: _deepUmber,
                            ),
                          ),
                          Text(
                            'Ret: ${order.returnedWeightGrams.toStringAsFixed(3)} g',
                            style: const TextStyle(
                              fontSize: 11,
                              color: _mutedBronze,
                            ),
                          ),
                        ],
                      ),
                    ),
                    DataCell(
                      Text(
                        '${order.remainingWeightGrams.toStringAsFixed(3)} g',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: _antiqueGold,
                        ),
                      ),
                    ),
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 210),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (vis.designs && order.images.isNotEmpty) ...[
                              InkWell(
                                onTap: () => showImageViewer(
                                  context,
                                  url: order.images.first,
                                  images: order.images,
                                  initialIndex: 0,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Image.network(
                                    order.images.first,
                                    width: 34,
                                    height: 34,
                                    cacheWidth: BinaryMediaService.isAnimatedOrVector(
                                            order.images.first)
                                        ? null
                                        : 120,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.image_outlined,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                order.notes.trim().isNotEmpty
                                    ? order.notes.trim()
                                    : (!vis.designs && order.images.isNotEmpty
                                          ? 'Design hidden'
                                          : '—'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: _mutedBronze,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    DataCell(
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          OutlinedButton(
                            style: _compactActionStyle(),
                            onPressed: () => _openOrderDetailsDialog(
                              context,
                              erp,
                              order,
                              artisan,
                              vis,
                            ),
                            child: const Text('Details'),
                          ),
                          if (st == WorkshopOrderStatus.issued)
                            FilledButton(
                              style: _compactFillStyle(_antiqueGold),
                              onPressed: () => _openHandoverOtpDialog(
                                context,
                                erp,
                                order,
                                artisan,
                                vis,
                              ),
                              child: const Text('Start'),
                            ),
                          if (!order.isCompleted)
                            OutlinedButton(
                              style: _compactActionStyle(),
                              onPressed: () => _openConsumptionDialog(
                                context,
                                erp,
                                order,
                                artisan,
                                vis,
                                defaultType: 'partial',
                              ),
                              child: const Text('Record Consumption'),
                            ),
                          if (!order.isCompleted)
                            FilledButton(
                              style: _compactFillStyle(const Color(0xFF067647)),
                              onPressed: () => _openMarkCompleteDialog(
                                context,
                                erp,
                                order,
                                artisan,
                                vis,
                              ),
                              child: const Text('Mark Complete'),
                            ),
                          OutlinedButton(
                            style: _compactActionStyle(),
                            onPressed: () =>
                                _openFlagNoteDialog(context, erp, order),
                            child: const Text('Flag'),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  ButtonStyle _compactActionStyle() => OutlinedButton.styleFrom(
    foregroundColor: _deepUmber,
    side: const BorderSide(color: _goldBorder),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    minimumSize: const Size(0, 32),
    textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
  );

  ButtonStyle _compactFillStyle(Color bg) => FilledButton.styleFrom(
    backgroundColor: bg,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    minimumSize: const Size(0, 32),
    textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
  );

  Widget _buildSearchAndFilters(List<WorkshopOrderModel> orders) {
    final issuedCount = orders
        .where(
          (o) =>
              WorkshopOrderStatus.fromName(o.status) ==
              WorkshopOrderStatus.issued,
        )
        .length;
    final inProgCount = orders
        .where(
          (o) =>
              WorkshopOrderStatus.fromName(o.status) ==
                  WorkshopOrderStatus.inProgress ||
              WorkshopOrderStatus.fromName(o.status) ==
                  WorkshopOrderStatus.partiallyDelivered ||
              WorkshopOrderStatus.fromName(o.status) ==
                  WorkshopOrderStatus.redesigning ||
              o.notes.contains('[Rework'),
        )
        .length;
    final deliveredCount = orders.where((o) => o.isCompleted).length;
    final overdueCount = orders.where((o) => o.isOverdue).length;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final searchField = TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search WO #, metal, purity or notes...',
              prefixIcon: const Icon(Icons.search_rounded, size: 19),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                    ),
              filled: true,
              fillColor: _softChampagne,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _cardBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _cardBorder),
              ),
            ),
          );

          final filterChips = Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _filterChip('All (${orders.length})', _QueueFilter.all),
              _filterChip('New Issued ($issuedCount)', _QueueFilter.issued),
              _filterChip(
                'In Production ($inProgCount)',
                _QueueFilter.inProgress,
              ),
              _filterChip(
                'Completed ($deliveredCount)',
                _QueueFilter.delivered,
              ),
              _filterChip('Overdue ($overdueCount)', _QueueFilter.overdue),
            ],
          );

          if (constraints.maxWidth >= 980) {
            return Row(
              children: [
                Expanded(flex: 4, child: searchField),
                const SizedBox(width: 14),
                Expanded(
                  flex: 6,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: filterChips,
                  ),
                ),
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              searchField,
              const SizedBox(height: 10),
              filterChips,
            ],
          );
        },
      ),
    );
  }

  Widget _filterChip(String label, _QueueFilter target) {
    final selected = _filter == target;
    return FilterChip(
      label: Text(label),
      selected: selected,
      selectedColor: _champagneSurface,
      checkmarkColor: _deepUmber,
      side: BorderSide(color: selected ? _antiqueGold : _cardBorder),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: _deepUmber,
      ),
      backgroundColor: Colors.white,
      onSelected: (_) => setState(() => _filter = target),
    );
  }

  List<WorkshopOrderModel> _filteredOrders(List<WorkshopOrderModel> orders) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = orders.where((o) {
      final st = WorkshopOrderStatus.fromName(o.status);
      final matchesFilter = switch (_filter) {
        _QueueFilter.all => true,
        _QueueFilter.issued => st == WorkshopOrderStatus.issued,
        _QueueFilter.inProgress =>
          st == WorkshopOrderStatus.inProgress ||
              st == WorkshopOrderStatus.partiallyDelivered ||
              st == WorkshopOrderStatus.redesigning ||
              o.notes.contains('[Rework'),
        _QueueFilter.delivered => o.isCompleted,
        _QueueFilter.overdue => o.isOverdue,
      };
      if (!matchesFilter) return false;
      if (q.isEmpty) return true;
      return o.orderNumber.toLowerCase().contains(q) ||
          o.metal.toLowerCase().contains(q) ||
          o.purity.toLowerCase().contains(q) ||
          o.notes.toLowerCase().contains(q);
    }).toList();

    int priorityOf(WorkshopOrderModel o) {
      final st = WorkshopOrderStatus.fromName(o.status);
      if (st == WorkshopOrderStatus.inProgress ||
          st == WorkshopOrderStatus.partiallyDelivered ||
          st == WorkshopOrderStatus.redesigning) {
        return 0;
      }
      if (st == WorkshopOrderStatus.issued) return 1;
      if (!o.isCompleted) return 2;
      return 3;
    }

    filtered.sort((a, b) => priorityOf(a).compareTo(priorityOf(b)));
    return filtered;
  }

  Widget _buildConsumptionTab(
    BuildContext context,
    ErpStore erp,
    ErpKaarigarVisibility vis,
  ) {
    if (!vis.orders) {
      return _centeredBody(
        children: const [
          _PermissionNoticeCard(
            icon: Icons.visibility_off_outlined,
            title: 'Consumption Ledger Hidden',
            subtitle:
                'Consumption logs are hidden while assigned order visibility is off.',
          ),
        ],
      );
    }

    final logs = erp.consumptionLogs;
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: _centeredBody(
        children: [
          _AtelierTableShell(
            minWidth: 1020,
            emptyIcon: Icons.scale_outlined,
            emptyTitle: 'No consumption entries yet',
            emptySubtitle:
                'Record partial progress or final delivery from Bench Queue to build your material & return ledger.',
            isEmpty: logs.isEmpty,
            columns: [
              const DataColumn(label: Text('Date')),
              const DataColumn(label: Text('WO #')),
              const DataColumn(label: Text('Finished Ornament')),
              const DataColumn(label: Text('Type')),
              const DataColumn(label: Text('Gross / Tare'), numeric: true),
              const DataColumn(label: Text('Net Wt (g)'), numeric: true),
              const DataColumn(label: Text('Metal / Stone Ret'), numeric: true),
              const DataColumn(label: Text('Wastage %'), numeric: true),
              if (vis.payments)
                const DataColumn(label: Text('Labour (INR)'), numeric: true),
              const DataColumn(label: Text('Proof')),
            ],
            rows: logs.map((log) {
              final isFull =
                  log.consumptionType == 'full' ||
                  log.consumptionType == 'full_complete';
              return DataRow(
                cells: [
                  DataCell(Text(_formatShortDate(log.consumedAt))),
                  DataCell(
                    Text(
                      log.workshopOrderNumber,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 190),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            log.itemName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${log.metal} ${log.purity}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: _mutedBronze,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(
                    _StatusPill(
                      label: isFull ? 'Final' : 'Partial',
                      bg: isFull ? const Color(0xFFECFDF3) : _champagneSurface,
                      fg: isFull ? const Color(0xFF067647) : _deepUmber,
                    ),
                  ),
                  DataCell(
                    Text(
                      '${log.grossWeightGrams.toStringAsFixed(3)} / ${(log.tareWeight1Grams + log.tareWeight2Grams).toStringAsFixed(3)} g',
                    ),
                  ),
                  DataCell(
                    Text(
                      '${log.netWeightGrams.toStringAsFixed(3)} g',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  DataCell(
                    Text(
                      '${log.metalReturnedGrams.toStringAsFixed(3)} g / ${log.stoneCountReturned} pcs',
                    ),
                  ),
                  DataCell(Text('${log.wastagePercent.toStringAsFixed(2)}%')),
                  if (vis.payments)
                    DataCell(
                      Text(
                        'INR ${log.labourPayable.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _antiqueGold,
                        ),
                      ),
                    ),
                  DataCell(
                    vis.designs && log.images.isNotEmpty
                        ? InkWell(
                            onTap: () => showImageViewer(
                              context,
                              url: log.images.first,
                              images: log.images,
                              initialIndex: 0,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.network(
                                log.images.first,
                                width: 34,
                                height: 34,
                                cacheWidth: BinaryMediaService.isAnimatedOrVector(
                                        log.images.first)
                                    ? null
                                    : 120,
                                fit: BoxFit.cover,
                              ),
                            ),
                          )
                        : const Text('—'),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildWagesTab(
    BuildContext context,
    ErpStore erp,
    ErpKaarigarModel? artisan,
    ErpKaarigarVisibility vis,
  ) {
    if (!vis.payments) {
      return _centeredBody(
        children: const [
          _PermissionNoticeCard(
            icon: Icons.lock_outline_rounded,
            title: 'Wages & Settlements Restricted',
            subtitle:
                'Your store owner has turned off wage & settlement visibility for your profile.',
          ),
        ],
      );
    }

    final payments = erp.kaarigarPayments;
    final totalEarned = erp.consumptionLogs.fold<double>(
      0,
      (sum, item) => sum + item.labourPayable,
    );
    final totalPaid = payments
        .where((p) => p.paymentStatus.toLowerCase() == 'paid')
        .fold<double>(0, (sum, item) => sum + item.amount);
    final pendingDues =
        artisan?.pendingDues ?? math.max(0, totalEarned - totalPaid);

    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: _centeredBody(
        children: [
          _KpiRowStrip(
            tiles: [
              _KpiTile(
                label: 'Labour Rate / g',
                value: 'INR ${(artisan?.ratePerGram ?? 0).toStringAsFixed(0)}',
                icon: Icons.workspace_premium_outlined,
              ),
              _KpiTile(
                label: 'Allowed Wastage',
                value:
                    '${(artisan?.wastageAllowancePct ?? 2.0).toStringAsFixed(1)}%',
                icon: Icons.percent_rounded,
              ),
              _KpiTile(
                label: 'Logged Labour',
                value: 'INR ${totalEarned.toStringAsFixed(0)}',
                icon: Icons.trending_up_rounded,
              ),
              _KpiTile(
                label: 'Settled Paid',
                value: 'INR ${totalPaid.toStringAsFixed(0)}',
                icon: Icons.check_circle_outline_rounded,
                tint: const Color(0xFFECFDF3),
                valueColor: const Color(0xFF067647),
              ),
              _KpiTile(
                label: 'Pending Dues',
                value: 'INR ${pendingDues.toStringAsFixed(0)}',
                icon: Icons.account_balance_wallet_outlined,
                tint: pendingDues > 0 ? const Color(0xFFFEF3C7) : Colors.white,
                valueColor: pendingDues > 0
                    ? const Color(0xFFB45309)
                    : _deepUmber,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Settlement Ledger',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _deepUmber,
            ),
          ),
          const SizedBox(height: 10),
          _AtelierTableShell(
            minWidth: 820,
            emptyIcon: Icons.receipt_outlined,
            emptyTitle: 'No wage payouts recorded yet',
            emptySubtitle:
                'Owner UTR, UPI, cash, and bank settlement receipts will appear here once issued.',
            isEmpty: payments.isEmpty,
            columns: const [
              DataColumn(label: Text('Paid Date')),
              DataColumn(label: Text('WO #')),
              DataColumn(label: Text('Amount (INR)'), numeric: true),
              DataColumn(label: Text('Mode')),
              DataColumn(label: Text('Reference / UTR')),
              DataColumn(label: Text('Status')),
              DataColumn(label: Text('Notes')),
            ],
            rows: payments.map((pay) {
              final paid = pay.paymentStatus.toLowerCase() == 'paid';
              return DataRow(
                cells: [
                  DataCell(Text(_formatShortDate(pay.paidAt))),
                  DataCell(
                    Text(
                      pay.workshopOrderNumber.isNotEmpty
                          ? pay.workshopOrderNumber
                          : 'General',
                    ),
                  ),
                  DataCell(
                    Text(
                      'INR ${pay.amount.toStringAsFixed(2)}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  DataCell(
                    _StatusPill(
                      label: pay.paymentMode.toUpperCase(),
                      bg: _champagneSurface,
                      fg: _deepUmber,
                    ),
                  ),
                  DataCell(
                    Text(
                      pay.referenceNo.isNotEmpty ? pay.referenceNo : '—',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(
                    _StatusPill(
                      label: pay.paymentStatus.toUpperCase(),
                      bg: paid
                          ? const Color(0xFFECFDF3)
                          : const Color(0xFFFEF3C7),
                      fg: paid
                          ? const Color(0xFF067647)
                          : const Color(0xFFB45309),
                    ),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 220),
                      child: Text(
                        pay.notes.isNotEmpty ? pay.notes : '—',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  /// Shared order-details summary block shown in Details, Acceptance, and
  /// Consumption dialogs (strictly omits customer identity for Kaarigar privacy).
  Widget _buildOrderSummaryContent(
    BuildContext context,
    WorkshopOrderModel order,
    ErpKaarigarVisibility vis, {
    bool compact = false,
  }) {
    final resolvedImages = order.images
        .where((s) => s.trim().isNotEmpty)
        .toList();
    final resolvedVideos = order.videos
        .where((s) => s.trim().isNotEmpty)
        .toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Metal: ${order.metal.isNotEmpty ? order.metal : 'TBD'} ${order.purity}'
              '${order.hsnCode.isNotEmpty ? ' · HSN ${order.hsnCode}' : ''}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: _deepUmber,
              ),
            ),
            if (vis.delivery && order.dueDate != null)
              _StatusPill(
                label: 'Due ${_fmtDate(order.dueDate!)}',
                bg: _champagneSurface,
                fg: _deepUmber,
              ),
            if (vis.delivery && order.revisedDate != null)
              _StatusPill(
                label: 'Revised ${_fmtDate(order.revisedDate!)}',
                bg: const Color(0xFFFEF3C7),
                fg: const Color(0xFF92400E),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _detailStat('Issued', '${order.issuedWeightGrams.toStringAsFixed(3)} g'),
            _detailStat('Consumed', '${order.consumedWeightGrams.toStringAsFixed(3)} g'),
            _detailStat('Returned', '${order.returnedWeightGrams.toStringAsFixed(3)} g'),
            _detailStat('On Bench', '${order.remainingWeightGrams.toStringAsFixed(3)} g'),
          ],
        ),
        if (order.materials.isNotEmpty) ...[
          SizedBox(height: compact ? 10 : 14),
          const Text(
            'Materials Allotted',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: const WidgetStatePropertyAll(_softChampagne),
              dataRowMinHeight: 34,
              dataRowMaxHeight: 42,
              columns: const [
                DataColumn(label: Text('Kind')),
                DataColumn(label: Text('Material')),
                DataColumn(label: Text('Purity')),
                DataColumn(label: Text('Qty'), numeric: true),
                DataColumn(label: Text('Weight (g)'), numeric: true),
              ],
              rows: order.materials
                  .map(
                    (m) => DataRow(
                      cells: [
                        DataCell(Text(m.kind == 'metal_bar' ? 'Metal' : 'Stone')),
                        DataCell(Text(m.materialName)),
                        DataCell(Text(m.purity.isEmpty ? '—' : m.purity)),
                        DataCell(Text('${m.qtyCount}')),
                        DataCell(Text(m.weightGrams.toStringAsFixed(3))),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
        if (order.notes.trim().isNotEmpty) ...[
          SizedBox(height: compact ? 10 : 12),
          const Text(
            'Workshop Notes & Instructions',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _softChampagne,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _cardBorder),
            ),
            child: Text(
              order.notes.trim(),
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
        ],
        if (vis.designs &&
            (resolvedImages.isNotEmpty || resolvedVideos.isNotEmpty)) ...[
          SizedBox(height: compact ? 10 : 12),
          Text(
            'Design Reference Media (${resolvedImages.length} image(s), ${resolvedVideos.length} video(s))',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < resolvedImages.length; i++)
                InkWell(
                  onTap: () => openOrderImageLightbox(
                    context,
                    resolvedImages,
                    i,
                    title: order.orderNumber,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      resolvedImages[i],
                      width: compact ? 64 : 74,
                      height: compact ? 64 : 74,
                      filterQuality: FilterQuality.high,
                      cacheWidth: BinaryMediaService.isAnimatedOrVector(
                        resolvedImages[i],
                      )
                          ? null
                          : 180,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: compact ? 64 : 74,
                        height: compact ? 64 : 74,
                        color: _champagneSurface,
                        child: const Icon(
                          Icons.broken_image_outlined,
                          color: _mutedBronze,
                        ),
                      ),
                    ),
                  ),
                ),
              for (var i = 0; i < resolvedVideos.length; i++)
                OutlinedButton.icon(
                  icon: const Icon(Icons.play_circle_outline, size: 17),
                  label: Text('Video ${i + 1}'),
                  onPressed: () => openOrderVideoDialog(
                    context,
                    resolvedVideos[i],
                    title: '${order.orderNumber} · Video ${i + 1}',
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  String _fmtDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  Future<void> _openOrderDetailsDialog(
    BuildContext context,
    ErpStore erp,
    WorkshopOrderModel order,
    ErpKaarigarModel? artisan,
    ErpKaarigarVisibility vis,
  ) async {
    final st = WorkshopOrderStatus.fromName(order.status);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Order Details · ${order.orderNumber}'),
            _StatusPill(
              label: st.label,
              bg: order.isCompleted
                  ? const Color(0xFFECFDF3)
                  : _champagneSurface,
              fg: order.isCompleted ? const Color(0xFF067647) : _deepUmber,
            ),
            if (vis.delivery) _dueBadge(order),
          ],
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: math.min(760, MediaQuery.sizeOf(ctx).width - 24),
          ),
          child: SingleChildScrollView(
            child: _buildOrderSummaryContent(ctx, order, vis),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          if (!order.isCompleted)
            OutlinedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _openConsumptionDialog(context, erp, order, artisan, vis);
              },
              child: const Text('Record Consumption'),
            ),
          if (!order.isCompleted)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF067647),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _openMarkCompleteDialog(context, erp, order, artisan, vis);
              },
              child: const Text('Mark Complete'),
            ),
        ],
      ),
    );
  }

  Widget _detailStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _softChampagne,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: _mutedBronze)),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: _deepUmber,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openHandoverOtpDialog(
    BuildContext context,
    ErpStore erp,
    WorkshopOrderModel order,
    ErpKaarigarModel? artisan,
    ErpKaarigarVisibility vis,
  ) async {
    final noteCtrl = TextEditingController();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text('Verify Order & Start Production · ${order.orderNumber}'),
          content: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.min(820, MediaQuery.sizeOf(ctx).width - 24),
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildOrderSummaryContent(ctx, order, vis),
                  const SizedBox(height: 14),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Bench Verification Note / Packet Ref (optional)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _antiqueGold),
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() => saving = true);
                      final mergedNote = [
                        if (order.notes.trim().isNotEmpty) order.notes.trim(),
                        if (noteCtrl.text.trim().isNotEmpty)
                          'Handover verified: ${noteCtrl.text.trim()}',
                      ].join(' | ');
                      final ok = await erp.updateWorkshopOrderStatus(
                        orderId: order.id,
                        status: WorkshopOrderStatus.inProgress,
                        notes: mergedNote.isEmpty ? null : mergedNote,
                        asKaarigar: true,
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (ok) {
                        _showToast(
                          context,
                          '${order.orderNumber} moved to In Production',
                        );
                      } else {
                        _showToast(
                          context,
                          erp.lastError ?? 'Could not update order status',
                          isError: true,
                        );
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Start Production'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openConsumptionDialog(
    BuildContext context,
    ErpStore erp,
    WorkshopOrderModel order,
    ErpKaarigarModel? artisan,
    ErpKaarigarVisibility vis, {
    String defaultType = 'partial',
  }) async {
    final commerce = context.read<CommerceStore>();
    String consumptionType = defaultType;
    final defaultItemLabel = [
      if (order.purity.trim().isNotEmpty) order.purity.trim(),
      if (order.metal.trim().isNotEmpty) order.metal.trim(),
      if (order.metal.trim().isNotEmpty || order.purity.trim().isNotEmpty)
        'Ornament',
    ].join(' ');
    String? selectedItem;
    String? selectedCategory;
    String? selectedDesign;
    String? selectedHsn = order.hsnCode.trim().isEmpty
        ? null
        : order.hsnCode.trim();
    String? selectedStone;
    bool showOrderRef = true;

    final itemCtrl = TextEditingController(text: defaultItemLabel);
    final categoryCtrl = TextEditingController();
    final designCtrl = TextEditingController();
    final hsnCtrl = TextEditingController(text: order.hsnCode);
    final grossCtrl = TextEditingController(
      text: order.remainingWeightGrams > 0
          ? order.remainingWeightGrams.toStringAsFixed(3)
          : '',
    );
    final tare1Ctrl = TextEditingController(text: '0');
    final tare2Ctrl = TextEditingController(text: '0');
    final metalReturnedCtrl = TextEditingController(text: '0');
    final stoneNameCtrl = TextEditingController();
    final stoneUsedCtrl = TextEditingController(text: '0');
    final stoneWeightCtrl = TextEditingController(text: '0');
    final stoneRetCountCtrl = TextEditingController(text: '0');
    final stoneRetWeightCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();
    final List<PickedMediaItem> returnProofMedia = [];
    final List<PickedMediaItem> media = [];
    bool submitting = false;

    final mNorm = order.metal.trim().toLowerCase();
    final pNorm = order.purity.trim().toLowerCase();
    final filteredItems = commerce.itemsMaster.where((it) {
      if (!it.isActive) return false;
      final itM = it.metalName.trim().toLowerCase();
      final itP = it.purityKarat.trim().toLowerCase();
      if (mNorm.isNotEmpty && itM.isNotEmpty && itM != mNorm) return false;
      if (pNorm.isNotEmpty && itP.isNotEmpty && itP != pNorm) return false;
      return true;
    }).toList();
    final activeItems = filteredItems.isNotEmpty
        ? filteredItems
        : commerce.itemsMaster.where((it) => it.isActive).toList();

    List<CategoryMasterEntry> categoriesFor(String? itemName) {
      final cats = commerce.categoriesMaster.toList();
      final iNorm = (itemName ?? '').trim().toLowerCase();
      if (iNorm.isEmpty) return cats;
      final matched = cats.where((c) {
        final cItem = c.itemName.trim().toLowerCase();
        return cItem == iNorm ||
            c.name.trim().toLowerCase() == iNorm;
      }).toList();
      return matched.isNotEmpty ? matched : cats;
    }

    List<ItemDesignMasterEntry> designsFor(String? categoryName) {
      final des = commerce.itemDesigns.where((d) => d.isActive).toList();
      final cNorm = (categoryName ?? '').trim().toLowerCase();
      if (cNorm.isEmpty) return des;
      final matched = des
          .where((d) => d.categoryName.trim().toLowerCase() == cNorm)
          .toList();
      return matched.isNotEmpty ? matched : des;
    }

    List<ComboBoxItem<String>> dedupCombo(List<ComboBoxItem<String>> raw) {
      final seen = <String>{};
      final out = <ComboBoxItem<String>>[];
      for (final item in raw) {
        if (item.value.trim().isEmpty) continue;
        if (seen.add(item.value)) out.add(item);
      }
      return out;
    }

    double numVal(TextEditingController c) =>
        double.tryParse(c.text.trim()) ?? 0;

    InputDecoration fieldDeco(String label, {String? suffixText}) =>
        InputDecoration(
          labelText: label,
          suffixText: suffixText,
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _cardBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _cardBorder),
          ),
        );

    Widget sectionCard({
      required String title,
      required IconData icon,
      required Widget child,
      Color bg = Colors.white,
    }) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: _antiqueGold),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: _deepUmber,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      );
    }

    Widget pickedThumbs(List<PickedMediaItem> items, StateSetter setDlg) {
      if (items.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: items.asMap().entries.map((entry) {
            final idx = entry.key;
            final item = entry.value;
            return Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: item.isVideo
                      ? Container(
                          width: 68,
                          height: 68,
                          color: _champagneSurface,
                          child: const Icon(
                            Icons.videocam,
                            color: _deepUmber,
                          ),
                        )
                      : Image.memory(
                          item.bytes,
                          width: 68,
                          height: 68,
                          fit: BoxFit.cover,
                        ),
                ),
                Positioned(
                  top: 2,
                  right: 2,
                  child: InkWell(
                    onTap: () => setDlg(() => items.removeAt(idx)),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close,
                        size: 13,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      );
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final gross = numVal(grossCtrl);
          final tare1 = numVal(tare1Ctrl);
          final tare2 = numVal(tare2Ctrl);
          final netWeight = math.max(0.0, gross - tare1 - tare2);
          final metalReturned = math.max(0.0, numVal(metalReturnedCtrl));
          final stoneRetCount = int.tryParse(stoneRetCountCtrl.text.trim()) ?? 0;
          final stoneRetWeight = math.max(0.0, numVal(stoneRetWeightCtrl));
          final hasAnyReturn =
              metalReturned > 0 || stoneRetCount > 0 || stoneRetWeight > 0;
          final missingReturnProof = hasAnyReturn && returnProofMedia.isEmpty;

          final issuedRef = order.remainingWeightGrams > 0
              ? order.remainingWeightGrams
              : order.issuedWeightGrams;
          final accountedWeight = netWeight + metalReturned;
          final wastageGrams = issuedRef > 0
              ? math.max(0.0, issuedRef - accountedWeight)
              : 0.0;
          final wastagePct =
              issuedRef > 0 ? (wastageGrams / issuedRef) * 100.0 : 0.0;
          final allowedPct = artisan?.wastageAllowancePct ?? 2.0;
          final overWastage =
              wastagePct > allowedPct && consumptionType == 'full_complete';
          final ratePerGram = artisan?.ratePerGram ?? 0.0;
          final estLabour = netWeight * ratePerGram;
          final screenSize = MediaQuery.sizeOf(ctx);
          final dialogWidth = math.min(1160.0, screenSize.width * 0.94);
          final maxDialogHeight = screenSize.height * 0.92;

          final visibleCats = categoriesFor(selectedItem);
          final visibleDesigns = designsFor(selectedCategory);
          final itemComboList = dedupCombo(
            activeItems
                .map((it) => ComboBoxItem(
                      value: it.name,
                      label: it.shortCode.isEmpty
                          ? it.name
                          : '${it.name} (${it.shortCode})',
                      badge: it.metalName,
                    ))
                .toList(),
          );
          final catComboList = dedupCombo(
            visibleCats
                .map((c) => ComboBoxItem(value: c.name, label: c.name))
                .toList(),
          );
          final designComboList = dedupCombo(
            visibleDesigns
                .map((d) => ComboBoxItem(value: d.name, label: d.name))
                .toList(),
          );
          final hsnComboList = dedupCombo([
            if (selectedHsn != null && selectedHsn!.isNotEmpty)
              ComboBoxItem(value: selectedHsn!, label: selectedHsn!),
            ...commerce.hsnCodes.map(
              (h) => ComboBoxItem(
                value: h.code,
                label: '${h.code} (${h.gstPercent}%)',
              ),
            ),
          ]);
          final stoneComboList = dedupCombo(
            commerce.stones
                .where((s) => s.isActive)
                .map((s) => ComboBoxItem(
                      value: s.stoneType,
                      label: s.clarity.isNotEmpty
                          ? '${s.stoneType} (${s.clarity})'
                          : s.stoneType,
                    ))
                .toList(),
          );

          Widget buildLeftColumn(double halfW) => Column(
            children: [
              sectionCard(
                title: 'Workshop Order Details & Design Media',
                icon: Icons.assignment_outlined,
                bg: _softChampagne,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () =>
                            setDlg(() => showOrderRef = !showOrderRef),
                        icon: Icon(
                          showOrderRef
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 18,
                        ),
                        label: Text(
                          showOrderRef ? 'Hide Order Info' : 'Show Order Info',
                        ),
                      ),
                    ),
                    if (showOrderRef)
                      _buildOrderSummaryContent(ctx, order, vis, compact: true),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              sectionCard(
                title: 'Stage & Master Jewellery Specifications',
                icon: Icons.diamond_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          avatar: const Icon(Icons.timelapse_rounded, size: 16),
                          label: const Text('Partial Progress'),
                          selected: consumptionType == 'partial',
                          selectedColor: _champagneSurface,
                          side: BorderSide(
                            color: consumptionType == 'partial'
                                ? _antiqueGold
                                : _cardBorder,
                          ),
                          onSelected: (_) =>
                              setDlg(() => consumptionType = 'partial'),
                        ),
                        ChoiceChip(
                          avatar: const Icon(Icons.task_alt_rounded, size: 16),
                          label: const Text('Final Completion'),
                          selected: consumptionType == 'full_complete',
                          selectedColor: const Color(0xFFECFDF3),
                          side: BorderSide(
                            color: consumptionType == 'full_complete'
                                ? const Color(0xFF067647)
                                : _cardBorder,
                          ),
                          onSelected: (_) =>
                              setDlg(() => consumptionType = 'full_complete'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SizedBox(
                          width: halfW,
                          child: SearchableComboBox<String>(
                            key: const ValueKey('kaarigar-consume-item-combo'),
                            label: '1. Item Master',
                            hint: itemComboList.isEmpty
                                ? 'No items in Master Hub'
                                : 'Select item',
                            selectedValue: selectedItem,
                            items: itemComboList,
                            onChanged: (v) {
                              setDlg(() {
                                selectedItem = v;
                                final nextCats = categoriesFor(v);
                                if (selectedCategory != null &&
                                    !nextCats.any(
                                      (c) => c.name == selectedCategory,
                                    )) {
                                  selectedCategory = null;
                                  categoryCtrl.text = '';
                                } else if (selectedCategory == null &&
                                    nextCats.length == 1) {
                                  selectedCategory = nextCats.first.name;
                                  categoryCtrl.text = nextCats.first.name;
                                }
                                final nextDesigns = designsFor(
                                  selectedCategory,
                                );
                                if (selectedDesign != null &&
                                    !nextDesigns.any(
                                      (d) => d.name == selectedDesign,
                                    )) {
                                  selectedDesign = null;
                                  designCtrl.text = '';
                                }
                                if (v != null && v.isNotEmpty) {
                                  itemCtrl.text = [
                                    if (order.purity.trim().isNotEmpty)
                                      order.purity.trim(),
                                    if (order.metal.trim().isNotEmpty)
                                      order.metal.trim(),
                                    v,
                                  ].join(' ');
                                }
                              });
                            },
                          ),
                        ),
                        SizedBox(
                          width: halfW,
                          child: SearchableComboBox<String>(
                            key: const ValueKey('kaarigar-consume-cat-combo'),
                            label: '2. Category',
                            hint: 'Select category',
                            selectedValue: selectedCategory,
                            items: catComboList,
                            onChanged: (v) {
                              setDlg(() {
                                selectedCategory = v;
                                categoryCtrl.text = v ?? '';
                                final nextDesigns = designsFor(v);
                                if (selectedDesign != null &&
                                    !nextDesigns.any(
                                      (d) => d.name == selectedDesign,
                                    )) {
                                  selectedDesign = null;
                                  designCtrl.text = '';
                                }
                              });
                            },
                          ),
                        ),
                        SizedBox(
                          width: halfW,
                          child: SearchableComboBox<String>(
                            key: const ValueKey(
                              'kaarigar-consume-design-combo',
                            ),
                            label: '3. Design / Motif',
                            hint: 'Select design',
                            selectedValue: selectedDesign,
                            items: designComboList,
                            onChanged: (v) {
                              setDlg(() {
                                selectedDesign = v;
                                designCtrl.text = v ?? '';
                              });
                            },
                          ),
                        ),
                        SizedBox(
                          width: halfW,
                          child: SearchableComboBox<String>(
                            key: const ValueKey('kaarigar-consume-hsn-combo'),
                            label: '4. HSN Code',
                            hint: 'Select HSN',
                            selectedValue: selectedHsn,
                            items: hsnComboList,
                            onChanged: (v) {
                              setDlg(() {
                                selectedHsn = v;
                                hsnCtrl.text = v ?? '';
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: itemCtrl,
                      decoration: fieldDeco('Finished Ornament Name *'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              sectionCard(
                title: 'Scale Weights & Live Reconciliation',
                icon: Icons.balance_outlined,
                bg: _softChampagne,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: grossCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setDlg(() {}),
                            decoration: fieldDeco(
                              'Gross Wt (g) *',
                              suffixText: 'g',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: tare1Ctrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setDlg(() {}),
                            decoration: fieldDeco(
                              'Tare 1 (g)',
                              suffixText: 'g',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: tare2Ctrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setDlg(() {}),
                            decoration: fieldDeco(
                              'Tare 2 (g)',
                              suffixText: 'g',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: overWastage
                            ? const Color(0xFFFEF3C7)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: overWastage
                              ? const Color(0xFFF59E0B)
                              : _goldBorder,
                        ),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Net Weight: ${netWeight.toStringAsFixed(3)} g',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: _deepUmber,
                            ),
                          ),
                          _StatusPill(
                            label:
                                'Wastage: ${wastagePct.toStringAsFixed(2)}% (Max ${allowedPct.toStringAsFixed(1)}%)',
                            bg: overWastage
                                ? const Color(0xFFFDE68A)
                                : const Color(0xFFECFDF3),
                            fg: overWastage
                                ? const Color(0xFFB45309)
                                : const Color(0xFF067647),
                          ),
                          if (vis.payments)
                            _StatusPill(
                              label:
                                  'Est. Labour: INR ${estLabour.toStringAsFixed(2)}',
                              bg: _champagneSurface,
                              fg: _antiqueGold,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          Widget buildRightColumn(double halfW) => Column(
            children: [
              sectionCard(
                title: 'Unused Metal & Stone Returns',
                icon: Icons.recycling_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SizedBox(
                          width: halfW,
                          child: TextField(
                            controller: metalReturnedCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setDlg(() {}),
                            decoration: fieldDeco(
                              'Unused Metal Returned (g)',
                              suffixText: 'g',
                            ),
                          ),
                        ),
                        SizedBox(
                          width: halfW,
                          child: SearchableComboBox<String>(
                            key: const ValueKey('kaarigar-consume-stone-combo'),
                            label: 'Stone Master (Optional)',
                            hint: 'Select gemstone',
                            selectedValue: selectedStone,
                            items: stoneComboList,
                            onChanged: (v) {
                              setDlg(() {
                                selectedStone = v;
                                stoneNameCtrl.text = v ?? '';
                              });
                            },
                          ),
                        ),
                        SizedBox(
                          width: halfW,
                          child: TextField(
                            controller: stoneUsedCtrl,
                            keyboardType: TextInputType.number,
                            decoration: fieldDeco('Stones Used (pcs)'),
                          ),
                        ),
                        SizedBox(
                          width: halfW,
                          child: TextField(
                            controller: stoneWeightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: fieldDeco(
                              'Stone Wt Used (g)',
                              suffixText: 'g',
                            ),
                          ),
                        ),
                        SizedBox(
                          width: halfW,
                          child: TextField(
                            controller: stoneRetCountCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setDlg(() {}),
                            decoration: fieldDeco('Stones Returned (pcs)'),
                          ),
                        ),
                        SizedBox(
                          width: halfW,
                          child: TextField(
                            controller: stoneRetWeightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setDlg(() {}),
                            decoration: fieldDeco(
                              'Stone Wt Returned (g)',
                              suffixText: 'g',
                            ),
                          ),
                        ),
                      ],
                    ),
                    // Compulsory proof media upload directly below return fields
                    const SizedBox(height: 12),
                    Container(
                      key: const ValueKey('return-proof-upload-box'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: hasAnyReturn
                            ? (missingReturnProof
                                  ? const Color(0xFFFEF2F2)
                                  : const Color(0xFFECFDF3))
                            : _softChampagne,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: hasAnyReturn
                              ? (missingReturnProof
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF16A34A))
                              : _goldBorder,
                          width: hasAnyReturn ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                hasAnyReturn
                                    ? (missingReturnProof
                                          ? Icons.warning_amber_rounded
                                          : Icons.check_circle_outline_rounded)
                                    : Icons.camera_alt_outlined,
                                size: 17,
                                color: hasAnyReturn
                                    ? (missingReturnProof
                                          ? const Color(0xFFB91C1C)
                                          : const Color(0xFF15803D))
                                    : _antiqueGold,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  hasAnyReturn
                                      ? 'Return Proof Upload Required * (Photos / Videos of Returned Metal/Stones)'
                                      : 'Return Proof Photo / Video (becomes compulsory if returning metal/stones)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: hasAnyReturn
                                        ? (missingReturnProof
                                              ? const Color(0xFFB91C1C)
                                              : const Color(0xFF15803D))
                                        : _deepUmber,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                key: const ValueKey(
                                  'return-proof-upload-button',
                                ),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: missingReturnProof
                                      ? const Color(0xFFB91C1C)
                                      : _deepUmber,
                                  side: BorderSide(
                                    color: missingReturnProof
                                        ? const Color(0xFFDC2626)
                                        : _goldBorder,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.add_a_photo_outlined,
                                  size: 16,
                                ),
                                label: Text(
                                  hasAnyReturn
                                      ? 'Upload Return Proof *'
                                      : 'Attach Return Proof',
                                ),
                                onPressed: () async {
                                  final picked =
                                      await UniversalMediaPicker.pick(
                                        allowMultiple: true,
                                        allowImages: true,
                                        allowVideos: true,
                                      );
                                  if (picked.isNotEmpty) {
                                    setDlg(() => returnProofMedia.addAll(picked));
                                  }
                                },
                              ),
                              Text(
                                '${returnProofMedia.length} proof file(s) attached',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: missingReturnProof
                                      ? const Color(0xFFB91C1C)
                                      : _mutedBronze,
                                ),
                              ),
                            ],
                          ),
                          pickedThumbs(returnProofMedia, setDlg),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              sectionCard(
                title: 'Notes & Craft Completion Media',
                icon: Icons.add_a_photo_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: fieldDeco('Bench Notes / Finish Details'),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _softChampagne,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _goldBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: _deepUmber,
                                  side: const BorderSide(color: _goldBorder),
                                ),
                                icon: const Icon(
                                  Icons.upload_file_rounded,
                                  size: 17,
                                ),
                                label: const Text(
                                  'Attach Finished Craft Photos / Videos',
                                ),
                                onPressed: () async {
                                  final picked =
                                      await UniversalMediaPicker.pick(
                                        allowMultiple: true,
                                        allowImages: true,
                                        allowVideos: true,
                                      );
                                  if (picked.isNotEmpty) {
                                    setDlg(() => media.addAll(picked));
                                  }
                                },
                              ),
                              Text(
                                '${media.length} file(s) attached',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _mutedBronze,
                                ),
                              ),
                            ],
                          ),
                          pickedThumbs(media, setDlg),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          return Dialog(
            backgroundColor: _ivoryBg,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: _cardBorder),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: dialogWidth,
                maxHeight: maxDialogHeight,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 14, 12, 12),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(18),
                      ),
                      border: Border(bottom: BorderSide(color: _cardBorder)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: _champagneSurface,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.scale_outlined,
                                size: 18,
                                color: _antiqueGold,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Record Bench Consumption · ${order.orderNumber}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: _deepUmber,
                                    ),
                                  ),
                                  Text(
                                    '${order.metal.isNotEmpty ? order.metal : 'Metal TBD'}'
                                    '${order.purity.isNotEmpty ? ' · ${order.purity}' : ''}'
                                    '${order.hsnCode.isNotEmpty ? ' · HSN ${order.hsnCode}' : ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: _mutedBronze,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Close',
                              onPressed: submitting
                                  ? null
                                  : () => Navigator.pop(ctx),
                              icon: const Icon(Icons.close_rounded, size: 20),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _StatusPill(
                              label:
                                  'Issued: ${order.issuedWeightGrams.toStringAsFixed(3)} g',
                              bg: _softChampagne,
                              fg: _deepUmber,
                            ),
                            _StatusPill(
                              label:
                                  'Consumed: ${order.consumedWeightGrams.toStringAsFixed(3)} g',
                              bg: _softChampagne,
                              fg: _deepUmber,
                            ),
                            _StatusPill(
                              label:
                                  'On Bench: ${order.remainingWeightGrams.toStringAsFixed(3)} g',
                              bg: _champagneSurface,
                              fg: _antiqueGold,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(14),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final innerW = math.max(
                            160.0,
                            constraints.maxWidth - 28,
                          );
                          final isWideDesktop = innerW >= 820;
                          if (isWideDesktop) {
                            final colW = (innerW - 14) / 2;
                            final fieldHalfW = (colW - 38) / 2;
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: buildLeftColumn(fieldHalfW)),
                                const SizedBox(width: 14),
                                Expanded(child: buildRightColumn(fieldHalfW)),
                              ],
                            );
                          }
                          final twoCol = innerW >= 460;
                          final halfW = twoCol ? (innerW - 38) / 2 : innerW - 28;
                          return Column(
                            children: [
                              buildLeftColumn(halfW),
                              const SizedBox(height: 12),
                              buildRightColumn(halfW),
                            ],
                          );
                        },
                      ),
                    ),
                  ),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(18),
                      ),
                      border: Border(top: BorderSide(color: _cardBorder)),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        if (missingReturnProof)
                          const Text(
                            'Upload return proof below the return fields to continue.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFB91C1C),
                            ),
                          ),
                        TextButton(
                          onPressed: submitting
                              ? null
                              : () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                consumptionType == 'full_complete'
                                ? const Color(0xFF067647)
                                : _antiqueGold,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                          ),
                          onPressed: submitting || missingReturnProof
                              ? null
                              : () async {
                                  if (itemCtrl.text.trim().isEmpty ||
                                      gross <= 0) {
                                    _showToast(
                                      context,
                                      'Enter finished ornament name and gross weight (> 0).',
                                      isError: true,
                                    );
                                    return;
                                  }
                                  if (hasAnyReturn &&
                                      returnProofMedia.isEmpty) {
                                    _showToast(
                                      context,
                                      'Upload return proof photo or video directly below the return fields when returning unused metal or stones.',
                                      isError: true,
                                    );
                                    return;
                                  }
                                  final returnedMetal = numVal(
                                    metalReturnedCtrl,
                                  );
                                  final totalAccounted =
                                      netWeight + returnedMetal;
                                  if (totalAccounted >
                                      order.remainingWeightGrams + 0.001) {
                                    _showToast(
                                      context,
                                      'Consumed + returned (${totalAccounted.toStringAsFixed(3)} g) exceeds remaining bench gold (${order.remainingWeightGrams.toStringAsFixed(3)} g).',
                                      isError: true,
                                    );
                                    return;
                                  }
                                  setDlg(() => submitting = true);
                                  try {
                                    final imgUrls = <String>[];
                                    final vidUrls = <String>[];
                                    for (final item in [
                                      ...returnProofMedia,
                                      ...media,
                                    ]) {
                                      final url =
                                          await BinaryMediaService.uploadBytes(
                                            item.bytes,
                                            item.name,
                                            contentType: item.contentType,
                                            isVideo: item.isVideo,
                                          );
                                      if (url.isEmpty) continue;
                                      if (item.isVideo) {
                                        vidUrls.add(url);
                                      } else {
                                        imgUrls.add(url);
                                      }
                                    }

                                    final model = WorkshopConsumptionModel(
                                      id: 'cons-${DateTime.now().millisecondsSinceEpoch}',
                                      workshopOrderId: order.id,
                                      workshopOrderNumber: order.orderNumber,
                                      customerName: '',
                                      customerOrderId: order.customerOrderId,
                                      kaarigarId: order.kaarigarId,
                                      kaarigarName:
                                          artisan?.name ?? order.kaarigarName,
                                      consumedAt: DateTime.now(),
                                      consumedByName:
                                          artisan?.name ?? order.kaarigarName,
                                      consumptionType: consumptionType,
                                      itemName: itemCtrl.text.trim(),
                                      metal: order.metal,
                                      itemCategory: categoryCtrl.text.trim(),
                                      design: designCtrl.text.trim(),
                                      purity: order.purity,
                                      hsnCode: hsnCtrl.text.trim(),
                                      grossWeightGrams: gross,
                                      tareWeight1Grams: tare1,
                                      tareWeight2Grams: tare2,
                                      stoneName: stoneNameCtrl.text.trim(),
                                      stoneCountUsed:
                                          int.tryParse(
                                            stoneUsedCtrl.text.trim(),
                                          ) ??
                                          0,
                                      stoneWeightGrams: numVal(stoneWeightCtrl),
                                      stoneCountReturned: stoneRetCount,
                                      stoneWeightReturnedGrams: stoneRetWeight,
                                      wastagePercent: double.parse(
                                        wastagePct.toStringAsFixed(2),
                                      ),
                                      makingChargeKind: 'per_gram',
                                      makingChargeValue: ratePerGram,
                                      labourPayable: double.parse(
                                        estLabour.toStringAsFixed(2),
                                      ),
                                      metalReturnedGrams: metalReturned,
                                      notes: notesCtrl.text.trim(),
                                      images: imgUrls,
                                      videos: vidUrls,
                                    );

                                    final ok =
                                        await erp.submitWorkshopConsumption(
                                          workshopOrderId: order.id,
                                          kaarigarId: order.kaarigarId,
                                          consumedByName:
                                              artisan?.name ??
                                              order.kaarigarName,
                                          consumptionType: consumptionType,
                                          items: [model],
                                          asKaarigar: true,
                                        );
                                    if (!ctx.mounted) return;
                                    if (ok) {
                                      Navigator.pop(ctx);
                                      _showToast(
                                        context,
                                        consumptionType == 'full_complete'
                                            ? 'Final craft logged for ${order.orderNumber}'
                                            : 'Partial progress logged for ${order.orderNumber}',
                                      );
                                    } else {
                                      setDlg(() => submitting = false);
                                      _showToast(
                                        context,
                                        erp.lastError ??
                                            'Failed to submit consumption',
                                        isError: true,
                                      );
                                    }
                                  } catch (e) {
                                    if (!ctx.mounted) return;
                                    setDlg(() => submitting = false);
                                    _showToast(
                                      context,
                                      'Error submitting consumption: $e',
                                      isError: true,
                                    );
                                  }
                                },
                          child: submitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  consumptionType == 'full_complete'
                                      ? 'Submit Final Completion'
                                      : 'Save Partial Progress',
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openMarkCompleteDialog(
    BuildContext context,
    ErpStore erp,
    WorkshopOrderModel order,
    ErpKaarigarModel? artisan,
    ErpKaarigarVisibility vis,
  ) async {
    final noteCtrl = TextEditingController();
    final List<PickedMediaItem> proofMedia = [];
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text('Mark Complete & Handover · ${order.orderNumber}'),
          content: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.min(520, MediaQuery.sizeOf(ctx).width - 24),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _champagneSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Issued: ${order.issuedWeightGrams.toStringAsFixed(3)} g  |  '
                          'Consumed: ${order.consumedWeightGrams.toStringAsFixed(3)} g',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Returned: ${order.returnedWeightGrams.toStringAsFixed(3)} g  |  '
                          'Remaining on Bench: ${order.remainingWeightGrams.toStringAsFixed(3)} g',
                          style: const TextStyle(
                            fontSize: 12,
                            color: _mutedBronze,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Confirm final jewellery delivery back to the showroom counter. If you still have net/return weights to enter, use "Log Final Weights" first.',
                    style: TextStyle(fontSize: 13, color: _deepUmber),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Final Handover Note / Packet Reference',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.photo_camera_outlined, size: 17),
                        label: const Text('Add Final Proof Photo/Video'),
                        onPressed: () async {
                          final picked = await UniversalMediaPicker.pick(
                            allowMultiple: true,
                            allowImages: true,
                            allowVideos: true,
                          );
                          if (picked.isNotEmpty) {
                            setDlg(() => proofMedia.addAll(picked));
                          }
                        },
                      ),
                      if (proofMedia.isNotEmpty)
                        Text(
                          '${proofMedia.length} selected',
                          style: const TextStyle(
                            fontSize: 12,
                            color: _mutedBronze,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting
                  ? null
                  : () {
                      Navigator.pop(ctx);
                      _openConsumptionDialog(
                        context,
                        erp,
                        order,
                        artisan,
                        vis,
                        defaultType: 'full_complete',
                      );
                    },
              child: const Text('Log Final Weights'),
            ),
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF067647),
              ),
              onPressed: submitting
                  ? null
                  : () async {
                      setDlg(() => submitting = true);
                      try {
                        final uploadedImages = List<String>.from(order.images);
                        final uploadedVideos = List<String>.from(order.videos);
                        for (final item in proofMedia) {
                          final url = await BinaryMediaService.uploadBytes(
                            item.bytes,
                            item.name,
                            contentType: item.contentType,
                            isVideo: item.isVideo,
                          );
                          if (url.isEmpty) continue;
                          if (item.isVideo) {
                            uploadedVideos.add(url);
                          } else {
                            uploadedImages.add(url);
                          }
                        }
                        final mergedNotes = [
                          if (order.notes.trim().isNotEmpty) order.notes.trim(),
                          if (noteCtrl.text.trim().isNotEmpty)
                            'Final Handover: ${noteCtrl.text.trim()}',
                        ].join(' | ');
                        final ok = await erp.updateWorkshopOrderStatus(
                          orderId: order.id,
                          status: WorkshopOrderStatus.delivered,
                          notes: mergedNotes.isEmpty ? null : mergedNotes,
                          images: uploadedImages,
                          videos: uploadedVideos,
                          asKaarigar: true,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (ok) {
                          _showToast(
                            context,
                            '${order.orderNumber} marked Delivered / Complete',
                          );
                        } else {
                          _showToast(
                            context,
                            erp.lastError ?? 'Could not complete order',
                            isError: true,
                          );
                        }
                      } catch (e) {
                        if (!ctx.mounted) return;
                        setDlg(() => submitting = false);
                        _showToast(context, 'Upload failed: $e', isError: true);
                      }
                    },
              child: submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Mark Delivered'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFlagNoteDialog(
    BuildContext context,
    ErpStore erp,
    WorkshopOrderModel order,
  ) async {
    final ctrl = TextEditingController();
    bool flagRework = order.notes.contains('[Rework');
    bool saving = false;

    const templates = [
      'Need More Gold',
      'Stone Shortage',
      'Clarify Design CAD',
      'Reschedule Delivery Date',
      'Casting Defect / Rework',
    ];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text('Bench Note / Clarification · ${order.orderNumber}'),
          content: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.min(500, MediaQuery.sizeOf(ctx).width - 24),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: templates
                        .map(
                          (tpl) => ActionChip(
                            label: Text(
                              tpl,
                              style: const TextStyle(fontSize: 12),
                            ),
                            backgroundColor: _champagneSurface,
                            side: const BorderSide(color: _cardBorder),
                            onPressed: () {
                              ctrl.text = ctrl.text.trim().isEmpty
                                  ? tpl
                                  : '${ctrl.text.trim()} · $tpl';
                            },
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: ctrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Message for Store Owner *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Mark Status as Redesigning / Rework'),
                    value: flagRework,
                    onChanged: (v) => setDlg(() => flagRework = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _antiqueGold),
              onPressed: saving
                  ? null
                  : () async {
                      if (ctrl.text.trim().isEmpty) return;
                      setDlg(() => saving = true);
                      final prefix = flagRework
                          ? '[Rework / Redesigning]'
                          : '[Artisan Flag]';
                      final merged = [
                        if (order.notes.trim().isNotEmpty) order.notes.trim(),
                        '$prefix ${ctrl.text.trim()}',
                      ].join('\n');
                      final targetStatus = flagRework
                          ? WorkshopOrderStatus.inProgress
                          : WorkshopOrderStatus.fromName(order.status);
                      final ok = await erp.updateWorkshopOrderStatus(
                        orderId: order.id,
                        status: targetStatus,
                        notes: merged,
                        asKaarigar: true,
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (ok) {
                        _showToast(
                          context,
                          'Bench clarification sent to store owner',
                        );
                      } else {
                        _showToast(
                          context,
                          erp.lastError ?? 'Failed to send bench note',
                          isError: true,
                        );
                      }
                    },
              child: const Text('Send to Owner'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dueBadge(WorkshopOrderModel order) {
    final target = order.revisedDate ?? order.dueDate;
    if (target == null) return const SizedBox.shrink();
    final today = DateTime.now();
    final dayDiff = DateTime(target.year, target.month, target.day)
        .difference(DateTime(today.year, today.month, today.day))
        .inDays;

    if (order.isCompleted) {
      return _StatusPill(
        label: 'Done ${_formatShortDate(target)}',
        bg: const Color(0xFFECFDF3),
        fg: const Color(0xFF067647),
      );
    }
    if (dayDiff < 0) {
      return _StatusPill(
        label: '${dayDiff.abs()}d Overdue',
        bg: const Color(0xFFFBF0F2),
        fg: const Color(0xFFB42318),
      );
    }
    if (dayDiff == 0) {
      return const _StatusPill(
        label: 'Due Today',
        bg: Color(0xFFFEF3C7),
        fg: Color(0xFFB45309),
      );
    }
    return _StatusPill(
      label: order.revisedDate != null
          ? 'Revised ${dayDiff}d'
          : 'Due ${dayDiff}d',
      bg: _champagneSurface,
      fg: _deepUmber,
    );
  }
}

class _AtelierSummaryHeader extends StatelessWidget {
  const _AtelierSummaryHeader({
    required this.artisan,
    required this.orders,
    required this.vis,
  });

  final ErpKaarigarModel? artisan;
  final List<WorkshopOrderModel> orders;
  final ErpKaarigarVisibility vis;

  @override
  Widget build(BuildContext context) {
    final issuedGold = orders.fold<double>(
      0,
      (s, o) => s + o.issuedWeightGrams,
    );
    final inProductionCount = orders.where((o) {
      final st = WorkshopOrderStatus.fromName(o.status);
      return st == WorkshopOrderStatus.inProgress ||
          st == WorkshopOrderStatus.partiallyDelivered ||
          st == WorkshopOrderStatus.redesigning ||
          o.notes.contains('[Rework');
    }).length;
    final overdueCount = orders.where((o) => o.isOverdue).length;
    final completedCount = orders.where((o) => o.isCompleted).length;
    final activeCount = orders.length - completedCount;

    final tiles = <_KpiTile>[
      _KpiTile(
        label: 'Active Bench',
        value: '$activeCount',
        icon: Icons.handyman_outlined,
      ),
      _KpiTile(
        label: 'In Production',
        value: '$inProductionCount',
        icon: Icons.precision_manufacturing_outlined,
        tint: inProductionCount > 0 ? const Color(0xFFFFFBEB) : Colors.white,
        valueColor:
            inProductionCount > 0 ? const Color(0xFFB45309) : _deepUmber,
      ),
      _KpiTile(
        label: 'Overdue Lots',
        value: '$overdueCount',
        icon: Icons.warning_amber_rounded,
        tint: overdueCount > 0 ? const Color(0xFFFBF0F2) : Colors.white,
        valueColor: overdueCount > 0 ? const Color(0xFFB42318) : _deepUmber,
      ),
      _KpiTile(
        label: 'Completed',
        value: '$completedCount',
        icon: Icons.verified_outlined,
        tint: const Color(0xFFECFDF3),
        valueColor: const Color(0xFF067647),
      ),
      _KpiTile(
        label: 'Issued Gold',
        value: '${issuedGold.toStringAsFixed(2)} g',
        icon: Icons.scale_outlined,
      ),
      if (vis.payments && artisan != null)
        _KpiTile(
          label: 'Pending Dues',
          value: 'INR ${artisan!.pendingDues.toStringAsFixed(0)}',
          icon: Icons.currency_rupee_rounded,
          tint: artisan!.pendingDues > 0
              ? const Color(0xFFFEF3C7)
              : Colors.white,
          valueColor: artisan!.pendingDues > 0
              ? const Color(0xFFB45309)
              : _deepUmber,
        ),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.white, _champagneSurface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: _antiqueGold,
                    child: Text(
                      (artisan?.name.trim().isNotEmpty == true
                              ? artisan!.name.trim()[0]
                              : 'K')
                          .toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          artisan?.name ?? 'Artisan Bench Overview',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _deepUmber,
                          ),
                        ),
                        Text(
                          artisan != null && artisan!.specialty.isNotEmpty
                              ? '${artisan!.specialty} · Wastage Allowance ${artisan!.wastageAllowancePct.toStringAsFixed(1)}%'
                              : 'Live Metal Issue & Craft Settlement',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: _mutedBronze,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (artisan != null && vis.payments)
                _StatusPill(
                  label:
                      'Labour Rate: INR ${artisan!.ratePerGram.toStringAsFixed(0)} / g',
                  bg: Colors.white,
                  fg: _deepUmber,
                ),
            ],
          ),
          const SizedBox(height: 12),
          _KpiRowStrip(tiles: tiles),
        ],
      ),
    );
  }
}

class _KpiRowStrip extends StatelessWidget {
  const _KpiRowStrip({required this.tiles});

  final List<_KpiTile> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 780) {
          return Row(
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: tiles[i]),
              ],
            ],
          );
        }
        final tileWidth = constraints.maxWidth >= 520
            ? (constraints.maxWidth - 20) / 3
            : (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: tiles
              .map((t) => SizedBox(width: tileWidth, child: t))
              .toList(),
        );
      },
    );
  }
}

class _AtelierTableShell extends StatelessWidget {
  const _AtelierTableShell({
    required this.columns,
    required this.rows,
    required this.isEmpty,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.minWidth,
  });

  final List<DataColumn> columns;
  final List<DataRow> rows;
  final bool isEmpty;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptySubtitle;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    if (isEmpty) {
      return _EmptyAtelierState(
        icon: emptyIcon,
        title: emptyTitle,
        subtitle: emptySubtitle,
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth > minWidth
                    ? constraints.maxWidth
                    : minWidth,
              ),
              child: DataTable(
                headingRowColor: const WidgetStatePropertyAll(_champagneSurface),
                headingRowHeight: 44,
                dataRowMinHeight: 56,
                dataRowMaxHeight: 92,
                columnSpacing: 18,
                horizontalMargin: 16,
                headingTextStyle: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: _deepUmber,
                ),
                dataTextStyle: const TextStyle(
                  fontSize: 12.5,
                  color: _deepUmber,
                ),
                columns: columns,
                rows: rows,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.icon,
    this.tint = Colors.white,
    this.valueColor = _deepUmber,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _cardBorder),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: _antiqueGold),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: _mutedBronze),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: valueColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.bg,
    required this.fg,
  });

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _PermissionNoticeCard extends StatelessWidget {
  const _PermissionNoticeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: _antiqueGold),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: _deepUmber,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 13, color: _mutedBronze),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _EmptyAtelierState extends StatelessWidget {
  const _EmptyAtelierState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 38, color: _antiqueGold),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: _deepUmber,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 13, color: _mutedBronze),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF0F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF0A4AA)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            message,
            style: const TextStyle(fontSize: 13, color: Color(0xFFB42318)),
          ),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

String _formatShortDate(DateTime dt) {
  final l = dt.toLocal();
  final d = l.day.toString().padLeft(2, '0');
  final m = l.month.toString().padLeft(2, '0');
  return '$d/$m/${l.year}';
}

void _showToast(BuildContext context, String message, {bool isError = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: isError
          ? const Color(0xFFB42318)
          : const Color(0xFF141A1A),
    ),
  );
}
