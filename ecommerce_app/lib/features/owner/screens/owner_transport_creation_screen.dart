import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';

/// Transport Creation Screen - Create transport records after billing
/// Auto-fills customer details, tracks delivery, includes complete audit trail
class OwnerTransportCreationScreen extends StatefulWidget {
  const OwnerTransportCreationScreen({super.key});

  @override
  State<OwnerTransportCreationScreen> createState() => _OwnerTransportCreationScreenState();
}

class _OwnerTransportCreationScreenState extends State<OwnerTransportCreationScreen> {
  String? _selectedBillingId;
  String? _selectedOrderId;
  ErpCustomerModel? _selectedCustomer;
  String _searchQuery = '';
  bool _creatingTransport = false;
  
  // Transport details
  final _transporterCtrl = TextEditingController();
  final _trackingCtrl = TextEditingController();
  final _ewayBillCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  DateTime? _expectedDeliveryDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final erp = context.read<ErpStore>();
      erp.fetchBillingHistory();
      erp.fetchCustomerOrders();
      erp.fetchTransportStocks();
      erp.fetchErpCustomers(); // Fetch customers for address
    });
  }

  @override
  void dispose() {
    _transporterCtrl.dispose();
    _trackingCtrl.dispose();
    _ewayBillCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  /// Get billing invoices that are eligible for transport creation
  List<CustomInvoiceModel> _getEligibleBillings(ErpStore erp) {
    return erp.billingHistory.where((invoice) {
      // Only billings with customer orders that haven't been transported yet
      final hasCustomerOrder = invoice.sourceId != null && invoice.sourceId!.isNotEmpty;
      if (!hasCustomerOrder) return false;
      
      // Check if transport already exists for this order
      final existingTransport = erp.transportStocks.any(
        (t) => t.customerOrderId == invoice.sourceId,
      );
      
      return !existingTransport; // No transport exists yet
    }).toList();
  }

  /// Get customer order details for selected billing
  ErpCustomerOrderModel? _getSelectedOrder(ErpStore erp) {
    if (_selectedBillingId == null) return null;
    
    final invoice = erp.billingHistory.where(
      (inv) => inv.id == _selectedBillingId,
    ).firstOrNull;
    
    if (invoice == null || invoice.sourceId == null || invoice.sourceId!.isEmpty) return null;
    
    final order = erp.customerOrders.where(
      (order) => order.id == invoice.sourceId,
    ).firstOrNull;
    
    // Also fetch customer details for address
    if (order != null) {
      _selectedCustomer = erp.erpCustomers.where(
        (c) => c.id == order.customerId,
      ).firstOrNull;
    }
    
    return order;
  }

  /// Create transport record
  Future<void> _createTransport(ErpStore erp) async {
    if (_selectedBillingId == null || _selectedOrderId == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a billing invoice')),
      );
      return;
    }

    final order = _getSelectedOrder(erp);
    if (order == null || order.id.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Customer order not found')),
      );
      return;
    }

    final invoice = erp.billingHistory
        .where((inv) => inv.id == _selectedBillingId)
        .firstOrNull;
    final customerAddress = (_selectedCustomer?.address.trim().isNotEmpty ?? false)
        ? _selectedCustomer!.address.trim()
        : ((invoice?.partyAddress.trim().isNotEmpty ?? false)
              ? invoice!.partyAddress.trim()
              : 'Address not available');

    // Get items from the order (or fallback to invoice payload lines for POS bills)
    final transportItems = order.items.isNotEmpty
        ? order.items.map((item) {
            return TransportStockItem(
              id: item.id,
              productId: item.productId,
              name: item.name,
              quantity: item.quantity,
              weightGrams: item.grossWeightGrams,
              value: item.lineNet,
              grossWeightGrams: item.grossWeightGrams,
              netWeightGrams: item.netWeightGrams,
              purity: item.purity,
              metal: item.metal,
            );
          }).toList()
        : ((invoice?.payload['lines'] as List? ?? const [])
              .whereType<Map>()
              .map((line) {
                final m = Map<String, dynamic>.from(line);
                final gross = (m['grossWeightGrams'] as num?)?.toDouble() ?? 0;
                return TransportStockItem(
                  id: (m['productId'] ?? m['sku'] ?? '').toString(),
                  productId: m['productId']?.toString(),
                  name: (m['name'] ?? m['sku'] ?? 'Jewellery Item').toString(),
                  quantity: 1,
                  weightGrams: gross,
                  value: (m['lineTotal'] as num?)?.toDouble() ?? 0,
                  grossWeightGrams: gross,
                  netWeightGrams: (m['netWeightGrams'] as num?)?.toDouble(),
                  purity: m['purity']?.toString(),
                  metal: m['metal']?.toString(),
                );
              })
              .toList());

    // Calculate totals
    final totalWeight = transportItems.fold<double>(0, (sum, item) => sum + (item.grossWeightGrams ?? 0));
    final totalValue = transportItems.fold<double>(0, (sum, item) => sum + item.value);

    setState(() => _creatingTransport = true);
    try {
      final transport = await erp.createTransportStock(
        customerOrderId: order.id,
        customerOrderNumber: order.orderNumber,
        customerName: order.customerName,
        customerPhone: order.customerPhone.trim().isNotEmpty
            ? order.customerPhone.trim()
            : (invoice?.partyPhone.trim() ?? ''),
        customerAddress: customerAddress,
        transporterName: _transporterCtrl.text.trim().isNotEmpty 
            ? _transporterCtrl.text.trim() 
            : 'Standard Courier',
        trackingNumber: _trackingCtrl.text.trim(),
        ewayBillNumber: _ewayBillCtrl.text.trim(),
        items: transportItems,
        totalWeightGrams: totalWeight,
        totalValue: totalValue,
        notes: _notesCtrl.text.trim(),
      );

      if (!mounted) return;

      if (transport != null) {
        // Show success dialog with audit trail
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green.shade600),
                const SizedBox(width: 8),
                const Text('Transport Created Successfully'),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Card(
                      color: Colors.green.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Transport Details:',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            Text('Transport #: ${transport.transportNumber}'),
                            Text('Customer: ${transport.customerName}'),
                            Text('Phone: ${transport.customerPhone}'),
                            Text('Address: ${transport.customerAddress}'),
                            if (transport.trackingNumber != null)
                              Text('Tracking: ${transport.trackingNumber}'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    
                    Card(
                      color: Colors.blue.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Audit Trail Created:',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(Icons.person_outline, size: 16),
                                const SizedBox(width: 4),
                                Text('Created By: ${transport.createdByName ?? "System"}'),
                              ],
                            ),
                            Row(
                              children: [
                                const Icon(Icons.calendar_today_outlined, size: 16),
                                const SizedBox(width: 4),
                                Text('Created At: ${transport.createdAt.toLocal().toString().substring(0, 16)}'),
                              ],
                            ),
                            Row(
                              children: [
                                const Icon(Icons.info_outline, size: 16),
                                const SizedBox(width: 4),
                                Text('Status: ${transport.status.label}'),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    
                    const Text(
                      'Next Steps:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    const Text('1. Share tracking details with customer'),
                    const Text('2. Update status when item is packed'),
                    const Text('3. Update status when shipped'),
                    const Text('4. Mark as delivered when customer receives'),
                    const SizedBox(height: 8),
                    Text(
                      'All status updates will be tracked with your name and timestamp.',
                      style: TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  // Clear form
                  setState(() {
                    _selectedBillingId = null;
                    _selectedOrderId = null;
                    _selectedCustomer = null;
                    _transporterCtrl.clear();
                    _trackingCtrl.clear();
                    _ewayBillCtrl.clear();
                    _notesCtrl.clear();
                    _expectedDeliveryDate = null;
                  });
                },
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Create Another'),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              erp.lastError?.trim().isNotEmpty == true
                  ? erp.lastError!
                  : 'Failed to create transport record',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error creating transport: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _creatingTransport = false);
      }
    }
  }

  Color _getStatusColor(TransportStockStatus status) {
    return status.color;
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final eligibleBillings = _getEligibleBillings(erp);
    final selectedOrder = _getSelectedOrder(erp);
    
    // Filter billings based on search
    final filteredBillings = _searchQuery.isEmpty
        ? eligibleBillings
        : eligibleBillings.where((invoice) {
            final query = _searchQuery.toLowerCase();
            return invoice.invoiceNumber.toLowerCase().contains(query) ||
                   invoice.customerOrPartyName.toLowerCase().contains(query);
          }).toList();

    return Scaffold(
      appBar: AppBarWidget(
        title: 'Transport Creation & Tracking',
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_outlined),
            tooltip: 'Refresh data',
            onPressed: () {
              erp.fetchBillingHistory();
              erp.fetchCustomerOrders();
              erp.fetchTransportStocks();
              erp.fetchErpCustomers();
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left panel - Billing selection
            Expanded(
              flex: 2,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Select Billing Invoice for Transport',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: const InputDecoration(
                          labelText: 'Search by Invoice# or Customer',
                          border: OutlineInputBorder(),
                          isDense: true,
                          prefixIcon: Icon(Icons.search),
                        ),
                        onChanged: (value) => setState(() => _searchQuery = value),
                      ),
                      const SizedBox(height: 16),
                      
                      if (filteredBillings.isEmpty)
                        const Expanded(
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.receipt_outlined, size: 48, color: Colors.grey),
                                SizedBox(height: 16),
                                Text('No billings available for transport'),
                                SizedBox(height: 8),
                                Text(
                                  'Billings must have customer orders and\nno existing transport record',
                                  style: TextStyle(fontSize: 12, color: Colors.grey),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Expanded(
                          child: ListView.builder(
                            itemCount: filteredBillings.length,
                            itemBuilder: (context, index) {
                              final invoice = filteredBillings[index];
                              final isSelected = _selectedBillingId == invoice.id;
                              
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                color: isSelected ? Colors.blue.shade50 : null,
                                child: ListTile(
                                  title: Text(
                                    invoice.invoiceNumber,
                                    style: TextStyle(
                                      fontWeight: isSelected ? FontWeight.w600 : null,
                                    ),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(invoice.customerOrPartyName),
                                      Text(
                                        invoice.createdAt.toLocal().toString().substring(0, 10),
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ],
                                  ),
                                  trailing: Text(
                                    '₹${invoice.total.toStringAsFixed(2)}',
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  onTap: () {
                                    setState(() {
                                      _selectedBillingId = invoice.id;
                                      _selectedOrderId = invoice.sourceId;
                                    });
                                  },
                                  selected: isSelected,
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            
            const SizedBox(width: 16),
            
            // Right panel - Transport creation form
            Expanded(
              flex: 3,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Transport Creation Details',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 12),
                      
                      if (_selectedBillingId == null)
                        const Expanded(
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.local_shipping_outlined, size: 64, color: Colors.grey),
                                SizedBox(height: 16),
                                Text('Select a billing invoice to create transport'),
                                SizedBox(height: 8),
                                Text(
                                  'Customer details will auto-populate',
                                  style: TextStyle(fontSize: 12, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (selectedOrder == null)
                        const Expanded(
                          child: Center(
                            child: Text('Customer order not found for selected billing'),
                          ),
                        )
                      else
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Customer details card (Auto-filled)
                                Card(
                                  color: Colors.blue.shade50,
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(Icons.info_outline, size: 16, color: Colors.blue.shade700),
                                            const SizedBox(width: 8),
                                            const Text(
                                              'Customer & Order Details (Auto-filled)',
                                              style: TextStyle(fontWeight: FontWeight.w600),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        Row(
                                          children: [
                                            const Icon(Icons.person_outline, size: 16),
                                            const SizedBox(width: 8),
                                            Text('Customer: ${selectedOrder.customerName}'),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(Icons.phone_outlined, size: 16),
                                            const SizedBox(width: 8),
                                            Text('Phone: ${selectedOrder.customerPhone}'),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Icon(Icons.location_on_outlined, size: 16),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'Delivery Address: ${_selectedCustomer?.address ?? "No address on file"}',
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (_selectedCustomer != null) ...[
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              const Icon(Icons.map_outlined, size: 16),
                                              const SizedBox(width: 8),
                                              Text('State: ${_selectedCustomer!.state}, PIN: ${_selectedCustomer!.pincode}'),
                                            ],
                                          ),
                                        ],
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(Icons.shopping_bag_outlined, size: 16),
                                            const SizedBox(width: 8),
                                            Text('Order: ${selectedOrder.orderNumber}'),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(Icons.inventory_outlined, size: 16),
                                            const SizedBox(width: 8),
                                            Text('Items: ${selectedOrder.items.length} pieces'),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                
                                // Transport details form
                                const Text(
                                  'Transport Details',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 8),
                                
                                // Transporter name
                                TextField(
                                  controller: _transporterCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Transporter / Courier Service Name',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                    hintText: 'e.g., DTDC, Blue Dart, Local Courier',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                
                                // Tracking details
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _trackingCtrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Tracking Number',
                                          border: OutlineInputBorder(),
                                          isDense: true,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: TextField(
                                        controller: _ewayBillCtrl,
                                        decoration: const InputDecoration(
                                          labelText: 'E-Way Bill (Optional)',
                                          border: OutlineInputBorder(),
                                          isDense: true,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                
                                // Expected delivery date
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      firstDate: DateTime.now(),
                                      lastDate: DateTime.now().add(const Duration(days: 60)),
                                      initialDate: _expectedDeliveryDate ?? DateTime.now().add(const Duration(days: 3)),
                                    );
                                    if (picked != null) {
                                      setState(() => _expectedDeliveryDate = picked);
                                    }
                                  },
                                  icon: const Icon(Icons.calendar_today_outlined, size: 16),
                                  label: Text(
                                    _expectedDeliveryDate == null
                                        ? 'Set Expected Delivery Date'
                                        : 'Expected: ${_expectedDeliveryDate!.toLocal().toString().substring(0, 10)}',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                
                                // Notes
                                TextField(
                                  controller: _notesCtrl,
                                  maxLines: 3,
                                  decoration: const InputDecoration(
                                    labelText: 'Notes / Instructions',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                    alignLabelWithHint: true,
                                    hintText: 'Special handling instructions, delivery preferences, etc.',
                                  ),
                                ),
                                const SizedBox(height: 24),
                                
                                // Items list
                                const Text(
                                  'Items to Transport',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 8),
                                
                                Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey.shade300),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: DataTable(
                                    columnSpacing: 12,
                                    horizontalMargin: 12,
                                    columns: const [
                                      DataColumn(label: Text('SKU', style: TextStyle(fontSize: 12))),
                                      DataColumn(label: Text('Item', style: TextStyle(fontSize: 12))),
                                      DataColumn(label: Text('Metal', style: TextStyle(fontSize: 12))),
                                      DataColumn(label: Text('Weight', style: TextStyle(fontSize: 12))),
                                      DataColumn(label: Text('Qty', style: TextStyle(fontSize: 12))),
                                      DataColumn(label: Text('Value', style: TextStyle(fontSize: 12))),
                                    ],
                                    rows: selectedOrder.items.take(5).map((item) {
                                      return DataRow(
                                        cells: [
                                          DataCell(Text(item.sku, style: const TextStyle(fontSize: 11))),
                                          DataCell(
                                            SizedBox(
                                              width: 120,
                                              child: Text(
                                                item.name,
                                                style: const TextStyle(fontSize: 11),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ),
                                          DataCell(Text('${item.metal} ${item.purity}', style: const TextStyle(fontSize: 11))),
                                          DataCell(Text('${item.grossWeightGrams.toStringAsFixed(2)}g', style: const TextStyle(fontSize: 11))),
                                          DataCell(Text(item.quantity.toString(), style: const TextStyle(fontSize: 11))),
                                          DataCell(Text('₹${item.lineNet.toStringAsFixed(0)}', style: const TextStyle(fontSize: 11))),
                                        ],
                                      );
                                    }).toList(),
                                  ),
                                ),
                                
                                if (selectedOrder.items.length > 5)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      '...and ${selectedOrder.items.length - 5} more items',
                                      style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 12),
                                    ),
                                  ),
                                
                                const SizedBox(height: 24),
                                
                                // Create transport button
                                FilledButton.icon(
                                  onPressed: _creatingTransport
                                      ? null
                                      : () => _createTransport(erp),
                                  icon: _creatingTransport
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : const Icon(Icons.local_shipping_outlined, size: 18),
                                  label: Text(_creatingTransport
                                      ? 'Creating Transport...'
                                      : 'Create Transport Record'),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                                  ),
                                ),
                                
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.amber.shade200),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.info_outline, size: 16, color: Colors.amber.shade700),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Audit Trail: This transport creation will be recorded with '
                                          'your name, timestamp, and all details for complete tracking.',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.amber.shade900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
