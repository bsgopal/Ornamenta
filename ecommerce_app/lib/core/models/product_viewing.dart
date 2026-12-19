/// A customer's request to see a specific product at a booked time slot.
///
/// Slots are deliberately a closed set (morning / afternoon / evening) so the
/// showroom team can batch visits without free-text ambiguity.
class ProductViewing {
  static const List<String> timeSlots = [
    '10:00 – 11:00 AM',
    '12:00 – 1:00 PM',
    '3:00 – 4:00 PM',
    '5:00 – 6:00 PM',
  ];

  final String id;
  final String productId;
  final String productName;
  final DateTime date;
  final String slot;
  final String note;
  final DateTime createdAt;

  const ProductViewing({
    required this.id,
    required this.productId,
    required this.productName,
    required this.date,
    required this.slot,
    this.note = '',
    required this.createdAt,
  });

  Map<String, Object?> toJson() => {
    'id': id,
    'productId': productId,
    'productName': productName,
    'date': date.toIso8601String(),
    'slot': slot,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  factory ProductViewing.fromJson(Map<String, Object?> json) => ProductViewing(
    id: json['id'] as String? ?? '',
    productId: json['productId'] as String? ?? '',
    productName: json['productName'] as String? ?? '',
    date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
    slot: json['slot'] as String? ?? timeSlots.first,
    note: json['note'] as String? ?? '',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
  );
}
