import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/product_viewing.dart';
import '../../../core/product.dart';
import '../../../core/store/commerce_store.dart';

/// Lets a customer reserve a showroom slot to see one specific product.
class BookViewingDialog extends StatefulWidget {
  final Product product;

  const BookViewingDialog({super.key, required this.product});

  @override
  State<BookViewingDialog> createState() => _BookViewingDialogState();
}

class _BookViewingDialogState extends State<BookViewingDialog> {
  late final List<DateTime> _dates;
  DateTime? _date;
  String? _slot;
  final _note = TextEditingController();
  bool _booked = false;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _dates = [
      for (var i = 1; i <= 6; i++)
        DateTime(today.year, today.month, today.day + i),
    ];
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      title: Text(_booked ? 'Viewing confirmed' : 'Book a viewing'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: _booked
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.event_available,
                      color: scheme.primary,
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${widget.product.name}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_weekdays[_date!.weekday - 1]}, '
                      '${_date!.day} ${_months[_date!.month - 1]} at $_slot',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Our showroom team will confirm on call. You can see '
                      'the booking in your notifications.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.product.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Choose a day and time to see this piece in person.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Day',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final date in _dates)
                          ChoiceChip(
                            label: Text(
                              '${_weekdays[date.weekday - 1]} ${date.day}',
                            ),
                            selected: _date == date,
                            onSelected: (_) => setState(() => _date = date),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Time slot',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final slot in ProductViewing.timeSlots)
                          ChoiceChip(
                            label: Text(slot),
                            selected: _slot == slot,
                            onSelected: (_) => setState(() => _slot = slot),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _note,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Anything we should prepare? (optional)',
                      ),
                    ),
                  ],
                ),
        ),
      ),
      actions: _booked
          ? [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Done'),
              ),
            ]
          : [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: _date == null || _slot == null
                    ? null
                    : () {
                        context.read<CommerceStore>().bookViewing(
                          productId: widget.product.id,
                          productName: widget.product.name,
                          date: _date!,
                          slot: _slot!,
                          note: _note.text.trim(),
                        );
                        setState(() => _booked = true);
                      },
                child: const Text('Confirm slot'),
              ),
            ],
    );
  }
}
