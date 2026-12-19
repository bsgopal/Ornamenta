import 'package:flutter/material.dart';

enum StaffRole {
  owner('Store Owner', 'Full unrestricted executive & financial access', Icons.shield_outlined),
  accountant('Accountant', 'Access to Sales, Bullion Ledger, GST & Invoices', Icons.account_balance_outlined),
  salesStaff('Sales Staff', 'Create orders, check inventory stock, walk-in sales', Icons.point_of_sale_outlined),
  workshopManager('Workshop Manager', 'Assign Kaarigars, track craft stages, weight audit', Icons.handyman_outlined);

  const StaffRole(this.label, this.description, this.icon);

  final String label;
  final String description;
  final IconData icon;

  String get displayName => label;

  static StaffRole fromName(String? name) {
    for (final role in StaffRole.values) {
      if (role.name == name) return role;
    }
    return StaffRole.salesStaff;
  }
}

class StaffMember {
  final String id;
  final String name;
  final String email;
  final String phone;
  final StaffRole role;
  final String branch;
  final bool isActive;
  final DateTime createdAt;
  final DateTime? lastActiveAt;

  const StaffMember({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    this.branch = 'Main Showroom',
    this.isActive = true,
    required this.createdAt,
    this.lastActiveAt,
  });

  StaffMember copyWith({
    String? name,
    String? email,
    String? phone,
    StaffRole? role,
    String? branch,
    bool? isActive,
    DateTime? lastActiveAt,
  }) {
    return StaffMember(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      branch: branch ?? this.branch,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'role': role.name,
        'branch': branch,
        'isActive': isActive,
        'createdAt': createdAt.toIso8601String(),
        'lastActiveAt': lastActiveAt?.toIso8601String(),
      };

  factory StaffMember.fromJson(Map<String, Object?> json) => StaffMember(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        email: json['email'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        role: StaffRole.fromName(json['role'] as String?),
        branch: json['branch'] as String? ?? 'Main Showroom',
        isActive: json['isActive'] as bool? ?? true,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
        lastActiveAt: DateTime.tryParse(json['lastActiveAt'] as String? ?? ''),
      );
}
