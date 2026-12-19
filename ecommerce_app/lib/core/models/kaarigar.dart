import 'package:flutter/material.dart';

/// What an individual kaarigar is allowed to see in their portal. Owners can
/// flip these per artisan so a bench worker only sees the jobs issued to them.
class KaarigarVisibility {
  final bool orders;
  final bool payments;
  final bool designs;
  final bool delivery;

  const KaarigarVisibility({
    this.orders = true,
    this.payments = true,
    this.designs = true,
    this.delivery = false,
  });

  KaarigarVisibility copyWith({
    bool? orders,
    bool? payments,
    bool? designs,
    bool? delivery,
  }) {
    return KaarigarVisibility(
      orders: orders ?? this.orders,
      payments: payments ?? this.payments,
      designs: designs ?? this.designs,
      delivery: delivery ?? this.delivery,
    );
  }

  Map<String, Object?> toJson() => {
    'orders': orders,
    'payments': payments,
    'designs': designs,
    'delivery': delivery,
  };

  factory KaarigarVisibility.fromJson(Map<String, Object?> json) =>
      KaarigarVisibility(
        orders: json['orders'] as bool? ?? true,
        payments: json['payments'] as bool? ?? true,
        designs: json['designs'] as bool? ?? true,
        delivery: json['delivery'] as bool? ?? false,
      );
}

class Kaarigar {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String address;
  final String specialization;
  final int experienceYears;
  final bool isActive;
  final String notes;
  final String password;
  final KaarigarVisibility visibility;
  final DateTime createdAt;

  const Kaarigar({
    required this.id,
    required this.name,
    required this.phone,
    this.email = '',
    this.address = '',
    this.specialization = 'General bench work',
    this.experienceYears = 0,
    this.isActive = true,
    this.notes = '',
    this.password = '',
    required this.createdAt,
    this.visibility = const KaarigarVisibility(),
  });

  Kaarigar copyWith({
    String? name,
    String? phone,
    String? email,
    String? address,
    String? specialization,
    int? experienceYears,
    bool? isActive,
    String? notes,
    String? password,
    KaarigarVisibility? visibility,
  }) {
    return Kaarigar(
      id: id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      specialization: specialization ?? this.specialization,
      experienceYears: experienceYears ?? this.experienceYears,
      isActive: isActive ?? this.isActive,
      notes: notes ?? this.notes,
      password: password ?? this.password,
      createdAt: createdAt,
      visibility: visibility ?? this.visibility,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'email': email,
    'address': address,
    'specialization': specialization,
    'experienceYears': experienceYears,
    'isActive': isActive,
    'notes': notes,
    'password': password,
    'visibility': visibility.toJson(),
    'createdAt': createdAt.toIso8601String(),
  };

  factory Kaarigar.fromJson(Map<String, Object?> json) => Kaarigar(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    email: json['email'] as String? ?? '',
    address: json['address'] as String? ?? '',
    specialization: json['specialization'] as String? ?? 'General bench work',
    experienceYears: (json['experienceYears'] as num?)?.toInt() ?? 0,
    isActive: json['isActive'] as bool? ?? true,
    notes: json['notes'] as String? ?? '',
    password: json['password'] as String? ?? '',
    visibility: KaarigarVisibility.fromJson(
      Map<String, Object?>.from(json['visibility'] as Map? ?? const {}),
    ),
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
  );
}

/// Craft stage of a job issued to a kaarigar. The report panel buckets jobs by
/// these statuses, so they are a closed set rather than free text.
enum KaarigarOrderStatus {
  issued('Issued', 'Job sent to the bench', Icons.assignment_outlined),
  partiallyDelivered(
    'Partially delivered',
    'Some pieces returned',
    Icons.pie_chart_outline,
  ),
  fullyDelivered(
    'Fully delivered',
    'Complete — awaiting payment',
    Icons.task_alt,
  ),
  cancelled('Cancelled', 'Job cancelled', Icons.cancel_outlined),
  redesigning(
    'Redesigning',
    'Back on the bench for rework',
    Icons.auto_fix_high,
  ),
  damaged(
    'Damage',
    'Damage reported during crafting',
    Icons.report_gmailerrorred,
  );

  const KaarigarOrderStatus(this.label, this.hint, this.icon);

  final String label;
  final String hint;
  final IconData icon;

  Color get color {
    switch (this) {
      case KaarigarOrderStatus.issued:
        return const Color(0xFF2563EB);
      case KaarigarOrderStatus.partiallyDelivered:
        return const Color(0xFFB45309);
      case KaarigarOrderStatus.fullyDelivered:
        return const Color(0xFF15803D);
      case KaarigarOrderStatus.cancelled:
        return const Color(0xFFDC2626);
      case KaarigarOrderStatus.redesigning:
        return const Color(0xFF7C3AED);
      case KaarigarOrderStatus.damaged:
        return const Color(0xFFB91C1C);
    }
  }

  static KaarigarOrderStatus fromName(String? name) {
    for (final status in KaarigarOrderStatus.values) {
      if (status.name == name) return status;
    }
    return KaarigarOrderStatus.issued;
  }
}

class KaarigarOrder {
  final String id;
  final String orderNumber;
  final String kaarigarId;
  final String title;
  final String sampleImageUrl;
  final String stoneDetails;
  final double grossWeightMinGrams;
  final double grossWeightMaxGrams;
  final double netWeightMinGrams;
  final double netWeightMaxGrams;
  final int quantity;
  final KaarigarOrderStatus status;
  final double paidAmount;
  final double pendingAmount;
  final DateTime issuedAt;
  final DateTime? dueDate;
  final String otp;
  final bool otpVerified;
  final String notes;

  const KaarigarOrder({
    required this.id,
    required this.orderNumber,
    required this.kaarigarId,
    required this.title,
    this.sampleImageUrl = '',
    this.stoneDetails = '',
    this.grossWeightMinGrams = 0,
    this.grossWeightMaxGrams = 0,
    this.netWeightMinGrams = 0,
    this.netWeightMaxGrams = 0,
    this.quantity = 1,
    this.status = KaarigarOrderStatus.issued,
    this.paidAmount = 0,
    this.pendingAmount = 0,
    required this.issuedAt,
    this.dueDate,
    this.otp = '',
    this.otpVerified = false,
    this.notes = '',
  });

  KaarigarOrder copyWith({
    String? title,
    String? sampleImageUrl,
    String? stoneDetails,
    double? grossWeightMinGrams,
    double? grossWeightMaxGrams,
    double? netWeightMinGrams,
    double? netWeightMaxGrams,
    int? quantity,
    KaarigarOrderStatus? status,
    double? paidAmount,
    double? pendingAmount,
    DateTime? dueDate,
    bool? otpVerified,
    String? notes,
  }) {
    return KaarigarOrder(
      id: id,
      orderNumber: orderNumber,
      kaarigarId: kaarigarId,
      title: title ?? this.title,
      sampleImageUrl: sampleImageUrl ?? this.sampleImageUrl,
      stoneDetails: stoneDetails ?? this.stoneDetails,
      grossWeightMinGrams: grossWeightMinGrams ?? this.grossWeightMinGrams,
      grossWeightMaxGrams: grossWeightMaxGrams ?? this.grossWeightMaxGrams,
      netWeightMinGrams: netWeightMinGrams ?? this.netWeightMinGrams,
      netWeightMaxGrams: netWeightMaxGrams ?? this.netWeightMaxGrams,
      quantity: quantity ?? this.quantity,
      status: status ?? this.status,
      paidAmount: paidAmount ?? this.paidAmount,
      pendingAmount: pendingAmount ?? this.pendingAmount,
      issuedAt: issuedAt,
      dueDate: dueDate ?? this.dueDate,
      otp: otp,
      otpVerified: otpVerified ?? this.otpVerified,
      notes: notes ?? this.notes,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'orderNumber': orderNumber,
    'kaarigarId': kaarigarId,
    'title': title,
    'sampleImageUrl': sampleImageUrl,
    'stoneDetails': stoneDetails,
    'grossWeightMinGrams': grossWeightMinGrams,
    'grossWeightMaxGrams': grossWeightMaxGrams,
    'netWeightMinGrams': netWeightMinGrams,
    'netWeightMaxGrams': netWeightMaxGrams,
    'quantity': quantity,
    'status': status.name,
    'paidAmount': paidAmount,
    'pendingAmount': pendingAmount,
    'issuedAt': issuedAt.toIso8601String(),
    'dueDate': dueDate?.toIso8601String(),
    'otp': otp,
    'otpVerified': otpVerified,
    'notes': notes,
  };

  factory KaarigarOrder.fromJson(Map<String, Object?> json) => KaarigarOrder(
    id: json['id'] as String? ?? '',
    orderNumber: json['orderNumber'] as String? ?? '',
    kaarigarId: json['kaarigarId'] as String? ?? '',
    title: json['title'] as String? ?? '',
    sampleImageUrl: json['sampleImageUrl'] as String? ?? '',
    stoneDetails: json['stoneDetails'] as String? ?? '',
    grossWeightMinGrams: (json['grossWeightMinGrams'] as num?)?.toDouble() ?? 0,
    grossWeightMaxGrams: (json['grossWeightMaxGrams'] as num?)?.toDouble() ?? 0,
    netWeightMinGrams: (json['netWeightMinGrams'] as num?)?.toDouble() ?? 0,
    netWeightMaxGrams: (json['netWeightMaxGrams'] as num?)?.toDouble() ?? 0,
    quantity: (json['quantity'] as num?)?.toInt() ?? 1,
    status: KaarigarOrderStatus.fromName(json['status'] as String?),
    paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0,
    pendingAmount: (json['pendingAmount'] as num?)?.toDouble() ?? 0,
    issuedAt:
        DateTime.tryParse(json['issuedAt'] as String? ?? '') ?? DateTime.now(),
    dueDate: DateTime.tryParse(json['dueDate'] as String? ?? ''),
    otp: json['otp'] as String? ?? '',
    otpVerified: json['otpVerified'] as bool? ?? false,
    notes: json['notes'] as String? ?? '',
  );
}

/// Aggregated figures for the kaarigar report panel on one screen.
class KaarigarReport {
  final int issued;
  final int partiallyDelivered;
  final int fullyDelivered;
  final int cancelled;
  final int redesigning;
  final int damaged;
  final int totalOrders;
  final double paid;
  final double pending;

  const KaarigarReport({
    this.issued = 0,
    this.partiallyDelivered = 0,
    this.fullyDelivered = 0,
    this.cancelled = 0,
    this.redesigning = 0,
    this.damaged = 0,
    this.totalOrders = 0,
    this.paid = 0,
    this.pending = 0,
  });

  factory KaarigarReport.fromOrders(Iterable<KaarigarOrder> orders) {
    var issued = 0,
        partial = 0,
        full = 0,
        cancelled = 0,
        redesign = 0,
        damage = 0;
    var paid = 0.0, pending = 0.0;
    var total = 0;
    for (final order in orders) {
      total++;
      paid += order.paidAmount;
      pending += order.pendingAmount;
      switch (order.status) {
        case KaarigarOrderStatus.issued:
          issued++;
        case KaarigarOrderStatus.partiallyDelivered:
          partial++;
        case KaarigarOrderStatus.fullyDelivered:
          full++;
        case KaarigarOrderStatus.cancelled:
          cancelled++;
        case KaarigarOrderStatus.redesigning:
          redesign++;
        case KaarigarOrderStatus.damaged:
          damage++;
      }
    }
    return KaarigarReport(
      issued: issued,
      partiallyDelivered: partial,
      fullyDelivered: full,
      cancelled: cancelled,
      redesigning: redesign,
      damaged: damage,
      totalOrders: total,
      paid: paid,
      pending: pending,
    );
  }
}
