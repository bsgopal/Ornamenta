import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/models/order.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/ui_messages.dart';

/// Packing & Shipping Screen for sequential online-order fulfillment.
class OwnerPackingShippingScreen extends StatefulWidget {
  const OwnerPackingShippingScreen({super.key});

  @override
  State<OwnerPackingShippingScreen> createState() =>
      _OwnerPackingShippingScreenState();
}

class _OwnerPackingShippingScreenState
    extends State<OwnerPackingShippingScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final store = context.read<CommerceStore>();
      store.fetchLiveOrders(isOwner: true, force: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();

    // Get orders ready for packing (confirmed but not packed)
    final readyToPack = store.allOrders
        .where((o) => o.status == OrderStatus.confirmed)
        .toList();
    final packedOrders = store.allOrders
        .where((o) => o.status == OrderStatus.packed)
        .toList();
    final shippedOrders = store.allOrders
        .where((o) => o.status == OrderStatus.shipped)
        .toList();
    final outForDeliveryOrders = store.allOrders
        .where((o) => o.status == OrderStatus.outForDelivery)
        .toList();

    final tabs = [
      _TabData(
        'Ready to Pack',
        readyToPack.length,
        Icons.inventory_2_outlined,
        const Color(0xFF3B82F6),
      ),
      _TabData(
        'Packed',
        packedOrders.length,
        Icons.local_shipping_outlined,
        const Color(0xFF7C3AED),
      ),
      _TabData(
        'Shipped',
        shippedOrders.length,
        Icons.move_to_inbox_outlined,
        const Color(0xFF06B6D4),
      ),
      _TabData(
        'Out for Delivery',
        outForDeliveryOrders.length,
        Icons.moving_outlined,
        const Color(0xFFF59E0B),
      ),
    ];

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBarWidget(
          title: 'Packing & Shipping',
          centerTitle: false,
          bottom: TabBar(
            isScrollable: true,
            tabs: tabs
                .map(
                  (t) => Tab(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(t.icon, size: 16),
                        const SizedBox(width: 6),
                        Text(t.label),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${t.count}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.print),
              onPressed: _printPackingSummary,
              tooltip: 'Print Packing Summary',
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: TabBarView(
          children: tabs.map((tab) {
            final orders = switch (tab.label) {
              'Ready to Pack' => readyToPack,
              'Packed' => packedOrders,
              'Shipped' => shippedOrders,
              'Out for Delivery' => outForDeliveryOrders,
              _ => <Order>[],
            };
            return _OrderListView(
              orders: orders,
              currentStatus: _getStatusForTab(tab.label),
              onAction: _handleOrderAction,
            );
          }).toList(),
        ),
      ),
    );
  }

  OrderStatus _getStatusForTab(String tab) => switch (tab) {
    'Ready to Pack' => OrderStatus.confirmed,
    'Packed' => OrderStatus.packed,
    'Shipped' => OrderStatus.shipped,
    'Out for Delivery' => OrderStatus.outForDelivery,
    _ => OrderStatus.placed,
  };

  void _handleOrderAction(Order order, String action) async {
    if (action == 'pack') {
      await _showPackingDialog(order);
    } else if (action == 'ship') {
      await _advanceOrderStatus(order, OrderStatus.shipped);
    } else if (action == 'out_for_delivery') {
      await _advanceOrderStatus(order, OrderStatus.outForDelivery);
    } else if (action == 'deliver') {
      await _advanceOrderStatus(order, OrderStatus.delivered);
    } else if (action == 'print_bill') {
      await _printAmazonStyleBill(order);
    } else if (action == 'print_label') {
      await _printShippingLabel(order);
    }
  }

  Future<void> _advanceOrderStatus(Order order, OrderStatus target) async {
    final store = context.read<CommerceStore>();
    try {
      final updated = await store.updateOrderStatusFromOwner(order.id, target);
      if (!mounted) return;
      _showMessage(
        updated
            ? 'Order ${target.label.toLowerCase()}.'
            : store.lastSyncError ??
                  UiMessages.actionFailed('update this order'),
      );
    } catch (error) {
      UiMessages.report('Order fulfillment', error);
      if (mounted) {
        _showMessage(UiMessages.actionFailed('update this order'));
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showPackingDialog(Order order) async {
    final store = context.read<CommerceStore>();
    final boxes = <_PackingBox>[];
    bool saving = false;

    // Auto-create boxes based on items
    for (final item in order.items) {
      for (int i = 0; i < item.quantity; i++) {
        boxes.add(
          _PackingBox(
            id: 'box-${DateTime.now().millisecondsSinceEpoch}-$i',
            orderItemId: item.productId,
            itemName: item.name,
            quantity: 1,
            weightGrams:
                double.tryParse(
                  item.grossWeight ?? item.netGoldWeight ?? '0',
                ) ??
                0,
            huid: item.huid,
            images: item.images,
          ),
        );
      }
    }

    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text('Pack Order: ${order.id}'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${order.customerName} · ${order.items.length} item(s)',
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Packing Boxes',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  ...boxes.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final box = entry.value;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Text(
                                box.itemName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(child: Text('Qty: ${box.quantity}')),
                            Expanded(
                              child: Text(
                                '${box.weightGrams.toStringAsFixed(2)}g',
                              ),
                            ),
                            if (box.huid != null)
                              Expanded(
                                child: Text(
                                  'HUID: ${box.huid}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.print, size: 16),
                                label: const Text('Label'),
                                onPressed: () => _printBoxLabel(box, order),
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.red,
                              ),
                              onPressed: () =>
                                  setDlg(() => boxes.removeAt(idx)),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('Add Box'),
                        onPressed: () {
                          setDlg(
                            () => boxes.add(
                              _PackingBox(
                                id: 'box-${DateTime.now().millisecondsSinceEpoch}',
                                orderItemId:
                                    'custom-${DateTime.now().millisecondsSinceEpoch}',
                                itemName: 'Custom Item',
                                quantity: 1,
                                weightGrams: 0,
                              ),
                            ),
                          );
                        },
                      ),
                      const Spacer(),
                      Text(
                        'Total: ${boxes.length} boxes · ${boxes.fold<double>(0, (sum, b) => sum + b.weightGrams).toStringAsFixed(2)}g',
                      ),
                    ],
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
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() => saving = true);
                      try {
                        final success = await store.updateOrderStatusFromOwner(
                          order.id,
                          OrderStatus.packed,
                        );
                        if (!ctx.mounted) return;
                        if (success) {
                          Navigator.pop(ctx);
                          _showMessage('Order packed successfully.');
                        } else {
                          _showMessage(
                            store.lastSyncError ??
                                UiMessages.actionFailed('pack this order'),
                          );
                        }
                      } catch (e) {
                        if (!ctx.mounted) return;
                        UiMessages.report('Order packing', e);
                        _showMessage(
                          UiMessages.actionFailed('pack this order'),
                        );
                      } finally {
                        if (ctx.mounted) setDlg(() => saving = false);
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Confirm Packed'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _printAmazonStyleBill(Order order) async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          // Header
          pw.Container(
            padding: const pw.EdgeInsets.all(20),
            decoration: const pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(width: 2)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'ORNAMENTA',
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.deepOrange,
                      ),
                    ),
                    pw.Text(
                      'Wholesale Jewellery B2B',
                      style: pw.TextStyle(fontSize: 12, color: PdfColors.grey),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Tax Invoice / Bill',
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Order: ${order.id}',
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Date: ${DateFormat('dd/MM/yyyy').format(order.placedAt)}',
                      style: pw.TextStyle(fontSize: 12),
                    ),
                    pw.Text(
                      'Status: ${order.status.label}',
                      style: pw.TextStyle(fontSize: 12, color: PdfColors.blue),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Customer & Seller Info
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 16),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Bill To:',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey,
                        ),
                      ),
                      pw.Text(
                        order.customerName,
                        style: pw.TextStyle(
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        order.deliveryAddress,
                        style: pw.TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'Sold By:',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey,
                        ),
                      ),
                      pw.Text(
                        order.ownerName,
                        style: pw.TextStyle(
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'Ornamenta - Wholesale Jewellery B2B',
                        style: pw.TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Items Table
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(3),
              1: const pw.FlexColumnWidth(1),
              2: const pw.FlexColumnWidth(1),
              3: const pw.FlexColumnWidth(1.5),
              4: const pw.FlexColumnWidth(1.5),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                children: ['Item', 'Qty', 'Rate', 'Gross Wt', 'Amount']
                    .map(
                      (h) => pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          h,
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              ...order.items.map(
                (item) => pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        item.name,
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        '${item.quantity}',
                        style: const pw.TextStyle(fontSize: 10),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        '₹${item.unitPrice.toStringAsFixed(2)}',
                        style: const pw.TextStyle(fontSize: 10),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        '${item.grossWeight ?? item.netGoldWeight ?? '0'}g',
                        style: const pw.TextStyle(fontSize: 10),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        '₹${item.lineTotal.toStringAsFixed(2)}',
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                        ),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                  ],
                ),
              ),
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(
                      'TOTAL',
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(
                      '${order.itemCount}',
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 10,
                      ),
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text('', style: const pw.TextStyle(fontSize: 10)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text('', style: const pw.TextStyle(fontSize: 10)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(
                      '₹${order.total.toStringAsFixed(2)}',
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 12,
                      ),
                      textAlign: pw.TextAlign.right,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Summary
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 16),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.end,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    _summaryRow(
                      'Subtotal',
                      '₹${order.subtotal.toStringAsFixed(2)}',
                    ),
                    if (order.couponDiscount > 0)
                      _summaryRow(
                        'Discount',
                        '-₹${order.couponDiscount.toStringAsFixed(2)}',
                      ),
                    _summaryRow(
                      'Tax (18%)',
                      '₹${order.tax.toStringAsFixed(2)}',
                    ),
                    _summaryRow(
                      'Shipping',
                      order.isFreeShipping
                          ? 'FREE'
                          : '₹${order.shipping.toStringAsFixed(2)}',
                    ),
                    pw.Divider(),
                    _summaryRow(
                      'TOTAL',
                      '₹${order.total.toStringAsFixed(2)}',
                      isTotal: true,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Footer
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 24),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Terms & Conditions:',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
                pw.Text(
                  '1. Goods once sold will not be taken back.',
                  style: pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  '2. Subject to Mumbai jurisdiction.',
                  style: pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  '3. Payment due as per agreed terms.',
                  style: pw.TextStyle(fontSize: 9),
                ),
                pw.SizedBox(height: 16),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      children: [
                        pw.Text(
                          'Authorized Signatory',
                          style: pw.TextStyle(fontSize: 9),
                        ),
                        pw.SizedBox(height: 24),
                        pw.Container(
                          width: 120,
                          height: 1,
                          color: PdfColors.black,
                        ),
                      ],
                    ),
                    pw.Column(
                      children: [
                        pw.Text(
                          'Received By',
                          style: pw.TextStyle(fontSize: 9),
                        ),
                        pw.SizedBox(height: 24),
                        pw.Container(
                          width: 120,
                          height: 1,
                          color: PdfColors.black,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  static pw.Widget _summaryRow(
    String label,
    String value, {
    bool isTotal = false,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: isTotal ? 12 : 10,
            fontWeight: isTotal ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
        pw.SizedBox(width: 24),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: isTotal ? 12 : 10,
            fontWeight: isTotal ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ],
    ),
  );

  Future<void> _printBoxLabel(_PackingBox box, Order order) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(100, 150, marginAll: 10),
        build: (context) => pw.Center(
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                'ORNAMENTA',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text('Order: ${order.id}', style: pw.TextStyle(fontSize: 10)),
              pw.Text('Box: ${box.id}', style: pw.TextStyle(fontSize: 10)),
              pw.Text(
                'Item: ${box.itemName}',
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                'Qty: ${box.quantity}',
                style: pw.TextStyle(fontSize: 12),
              ),
              pw.Text(
                'Wt: ${box.weightGrams.toStringAsFixed(2)}g',
                style: pw.TextStyle(fontSize: 12),
              ),
              if (box.huid != null)
                pw.Text('HUID: ${box.huid}', style: pw.TextStyle(fontSize: 9)),
              pw.SizedBox(height: 8),
              pw.BarcodeWidget(
                barcode: pw.Barcode.code128(),
                data: order.id,
                width: 80,
                height: 30,
              ),
            ],
          ),
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  Future<void> _printShippingLabel(Order order) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(100, 150, marginAll: 10),
        build: (context) => pw.Center(
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                'SHIPPING LABEL',
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text('Order: ${order.id}', style: pw.TextStyle(fontSize: 10)),
              pw.Text(
                'To: ${order.customerName}',
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.Text(order.deliveryAddress, style: pw.TextStyle(fontSize: 9)),
              pw.SizedBox(height: 8),
              pw.BarcodeWidget(
                barcode: pw.Barcode.code128(),
                data: order.id,
                width: 80,
                height: 30,
              ),
              pw.Text(
                'Ornamenta - Wholesale Jewellery B2B',
                style: pw.TextStyle(fontSize: 8),
              ),
            ],
          ),
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  Future<void> _printPackingSummary() async {
    final store = context.read<CommerceStore>();
    final readyToPack = store.allOrders
        .where((o) => o.status == OrderStatus.confirmed)
        .toList();
    final packed = store.allOrders
        .where((o) => o.status == OrderStatus.packed)
        .toList();

    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Text(
            'Packing Summary - ${DateFormat('dd/MM/yyyy').format(DateTime.now())}',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Ready to Pack: ${readyToPack.length} orders',
            style: pw.TextStyle(fontSize: 12),
          ),
          pw.Text(
            'Packed: ${packed.length} orders',
            style: pw.TextStyle(fontSize: 12),
          ),
          pw.SizedBox(height: 16),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300),
            columnWidths: {
              0: const pw.FlexColumnWidth(2),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(1),
              3: const pw.FlexColumnWidth(1),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                children: ['Order', 'Customer', 'Items', 'Total']
                    .map(
                      (h) => pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          h,
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                    )
                    .toList(),
              ),
              ...[...readyToPack, ...packed].map(
                (o) => pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        o.id,
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        o.customerName,
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        '${o.itemCount}',
                        style: const pw.TextStyle(fontSize: 9),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        '₹${o.total.toStringAsFixed(2)}',
                        style: const pw.TextStyle(fontSize: 9),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }
}

class _TabData {
  final String label;
  final int count;
  final IconData icon;
  final Color color;

  const _TabData(this.label, this.count, this.icon, this.color);
}

class _OrderListView extends StatelessWidget {
  final List<Order> orders;
  final OrderStatus currentStatus;
  final void Function(Order, String) onAction;

  const _OrderListView({
    required this.orders,
    required this.currentStatus,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inventory_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              'No orders in this stage',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      itemBuilder: (context, index) {
        final order = orders[index];
        return _PackingOrderCard(
          order: order,
          currentStatus: currentStatus,
          onAction: onAction,
        );
      },
    );
  }
}

class _PackingOrderCard extends StatelessWidget {
  final Order order;
  final OrderStatus currentStatus;
  final void Function(Order, String) onAction;

  const _PackingOrderCard({
    required this.order,
    required this.currentStatus,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.id,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: scheme.primary,
                        ),
                      ),
                      Text(
                        order.customerName,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹${order.total.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${order.itemCount} items',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: order.items
                  .take(3)
                  .map(
                    (item) => Chip(
                      label: Text(
                        '${item.name} ×${item.quantity}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  )
                  .toList(),
            ),
            if (order.items.length > 3)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '+${order.items.length - 3} more',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (currentStatus == OrderStatus.confirmed) ...[
                  OutlinedButton.icon(
                    icon: const Icon(Icons.print, size: 18),
                    label: const Text('Print Bill'),
                    onPressed: () => onAction(order, 'print_bill'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    icon: const Icon(Icons.inventory_2_outlined, size: 18),
                    label: const Text('Pack Order'),
                    onPressed: () => onAction(order, 'pack'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF3B82F6),
                    ),
                  ),
                ],
                if (currentStatus == OrderStatus.packed) ...[
                  OutlinedButton.icon(
                    icon: const Icon(Icons.local_shipping_outlined, size: 18),
                    label: const Text('Print Label'),
                    onPressed: () => onAction(order, 'print_label'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    icon: const Icon(Icons.local_shipping_outlined, size: 18),
                    label: const Text('Ship'),
                    onPressed: () => onAction(order, 'ship'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                    ),
                  ),
                ],
                if (currentStatus == OrderStatus.shipped) ...[
                  OutlinedButton.icon(
                    icon: const Icon(Icons.print, size: 18),
                    label: const Text('Print Bill'),
                    onPressed: () => onAction(order, 'print_bill'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    icon: const Icon(Icons.moving_outlined, size: 18),
                    label: const Text('Out for Delivery'),
                    onPressed: () => onAction(order, 'out_for_delivery'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF59E0B),
                    ),
                  ),
                ],
                if (currentStatus == OrderStatus.outForDelivery) ...[
                  FilledButton.icon(
                    icon: const Icon(Icons.done_all, size: 18),
                    label: const Text('Deliver'),
                    onPressed: () => onAction(order, 'deliver'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PackingBox {
  final String id;
  final String orderItemId;
  final String itemName;
  final int quantity;
  final double weightGrams;
  final String? huid;
  final List<String> images;

  _PackingBox({
    required this.id,
    required this.orderItemId,
    required this.itemName,
    required this.quantity,
    required this.weightGrams,
    this.huid,
    this.images = const [],
  });

  _PackingBox copyWith({
    String? itemName,
    int? quantity,
    double? weightGrams,
    String? huid,
    List<String>? images,
  }) => _PackingBox(
    id: id,
    orderItemId: orderItemId,
    itemName: itemName ?? this.itemName,
    quantity: quantity ?? this.quantity,
    weightGrams: weightGrams ?? this.weightGrams,
    huid: huid ?? this.huid,
    images: images ?? this.images,
  );
}
