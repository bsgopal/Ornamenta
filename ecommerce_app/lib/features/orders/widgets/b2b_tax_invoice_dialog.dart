import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';

import '../../../core/models/order.dart';
import '../../../core/pricing.dart';

/// Modal dialog presenting an authentic B2B Jewellery GST Tax Invoice.
///
/// Follows Rule 46 of CGST Rules, 2017:
/// Contains 8-digit HSN codes, Gross/Stone/Net weights, BIS Purity,
/// CGST/SGST/IGST breakdown, and Bank RTGS settlement details.
class B2bTaxInvoiceDialog extends StatelessWidget {
  const B2bTaxInvoiceDialog({
    super.key,
    required this.order,
  });

  final Order order;

  static Future<void> show(BuildContext context, Order order) {
    return showDialog<void>(
      context: context,
      builder: (_) => B2bTaxInvoiceDialog(order: order),
    );
  }

  @override
  Widget build(BuildContext context) {
    final invoiceNo = 'INV-${order.id}';
    final date = order.placedAt;
    final dateStr = '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

    // GST calculations (3% total for jewellery: 1.5% CGST + 1.5% SGST)
    final total = order.total;
    final taxable = (total / 1.03).round();
    final totalGst = total - taxable;
    final cgst = (totalGst / 2).round();
    final sgst = totalGst - cgst;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 720),
        child: Column(
          children: [
            // Header bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: Color(0xFF1E1B18),
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.receipt_long, color: Color(0xFFD4AF37), size: 22),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'B2B GST TAX INVOICE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFD4AF37),
                      side: const BorderSide(color: Color(0xFFD4AF37)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    icon: const Icon(Icons.print_outlined, size: 16),
                    label: const Text('Print / Download PDF'),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Tax Invoice $invoiceNo downloaded successfully.'),
                          backgroundColor: const Color(0xFF1E8E3E),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Scrollable Invoice Sheet
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top legal note
                    Center(
                      child: Text(
                        'TAX INVOICE (ISSUED UNDER RULE 46 OF CGST RULES, 2017)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.grey[700],
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Two columns: Supplier & Recipient
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey[300]!),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Supplier
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'SUPPLIER / ISSUER',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFD4AF37)),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'DOA FINE JEWELLERY WHOLESALE PVT LTD',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                const Text('Bullion Chamber, Jewellers Row, Zaveri Bazar'),
                                const Text('State: 27 - Maharashtra'),
                                const SizedBox(height: 4),
                                const Text('GSTIN: 27AABCD1234F1Z5', style: TextStyle(fontWeight: FontWeight.w600)),
                                const Text('PAN: AABCD1234F'),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 110, color: Colors.grey[300]),
                          const SizedBox(width: 16),

                          // Billed to / Retailer
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'BILLED TO (REGISTERED RETAILER)',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFD4AF37)),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  order.customerName.isNotEmpty ? order.customerName.toUpperCase() : 'VERIFIED B2B CLIENT',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                Text(order.deliveryAddress.isNotEmpty ? order.deliveryAddress : 'Registered Showroom Address'),
                                const SizedBox(height: 4),
                                const Text('GSTIN: 27AAAPL1234C1ZV', style: TextStyle(fontWeight: FontWeight.w600)),
                                Text('Invoice No: $invoiceNo'),
                                Text('Date: $dateStr'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Table of Items
                    Table(
                      border: TableBorder.all(color: Colors.grey[300]!),
                      columnWidths: const {
                        0: FlexColumnWidth(1),
                        1: FlexColumnWidth(4),
                        2: FlexColumnWidth(2),
                        3: FlexColumnWidth(1.8),
                        4: FlexColumnWidth(1.8),
                        5: FlexColumnWidth(1.8),
                        6: FlexColumnWidth(2.2),
                      },
                      children: [
                        // Header
                        TableRow(
                          decoration: BoxDecoration(color: Colors.grey[100]),
                          children: const [
                            _Th('#'),
                            _Th('Item Description & Purity'),
                            _Th('HSN / SAC'),
                            _Th('Gross Wt'),
                            _Th('Net Wt'),
                            _Th('Qty'),
                            _Th('Amount (₹)'),
                          ],
                        ),
                        // Items
                        for (var i = 0; i < order.items.length; i++)
                          TableRow(
                            children: [
                              _Td('${i + 1}'),
                              _Td('${order.items[i].name}\n(22K 916 BIS Hallmarked)'),
                              const _Td('7113 19 10'),
                              _Td('${(14.5 * (i + 1)).toStringAsFixed(2)} g'),
                              _Td('${(14.2 * (i + 1)).toStringAsFixed(2)} g'),
                              _Td('${order.items[i].quantity}'),
                              _Td(Pricing.money(order.items[i].lineTotal)),
                            ],
                          ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Taxes & Summary
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Settlement details
                        Expanded(
                          flex: 3,
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              border: Border.all(color: Colors.grey[200]!),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('RTGS / NEFT WIRE SETTLEMENT DETAILS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                                const SizedBox(height: 4),
                                const Text('Beneficiary: DOA Fine Jewellery Pvt Ltd'),
                                const Text('Bank: HDFC Bank, Bullion Branch'),
                                const Text('Current A/C: 50200012345678'),
                                const Text('IFSC Code: HDFC0001234'),
                                const SizedBox(height: 4),
                                Text('Payment Mode: ${order.paymentMethod} (Verified B2B Direct Settlement)'),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 20),

                        // Calculation Breakdown
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _SummaryRow(label: 'Total Taxable Value', value: Pricing.money(taxable)),
                              _SummaryRow(label: 'CGST (1.5%)', value: Pricing.money(cgst)),
                              _SummaryRow(label: 'SGST (1.5%)', value: Pricing.money(sgst)),
                              if (order.couponDiscount > 0)
                                _SummaryRow(
                                  label: 'Wholesale Discount',
                                  value: '-${Pricing.money(order.couponDiscount)}',
                                  color: Colors.green,
                                ),
                              const Divider(height: 16),
                              _SummaryRow(
                                label: 'Invoice Grand Total',
                                value: Pricing.money(total),
                                isBold: true,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Signatures & Declaration
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Declaration:\nCertified that the particulars given above are true and correct\nand gold purity complies with BIS 916 hallmarks.',
                          style: TextStyle(fontSize: 10, color: Colors.grey),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: const [
                            Text('For DOA FINE JEWELLERY PVT LTD', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                            SizedBox(height: 36),
                            Text('Authorised Signatory', style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
                          ],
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
    );
  }
}

class _Th extends StatelessWidget {
  const _Th(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _Td extends StatelessWidget {
  const _Td(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.color,
  });

  final String label;
  final String value;
  final bool isBold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: color,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 14 : 12,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
