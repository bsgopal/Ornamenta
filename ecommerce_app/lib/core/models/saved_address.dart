import 'package:flutter/foundation.dart';

@immutable
class SavedAddress {
  const SavedAddress({
    required this.id,
    required this.label,
    required this.name,
    required this.phone,
    required this.flat,
    required this.area,
    required this.city,
    required this.state,
    required this.stateCode,
    required this.pincode,
    this.landmark = '',
    this.gstIn,
    this.isDefault = false,
  });

  final String id;
  final String label;
  final String name;
  final String phone;
  final String flat;
  final String area;
  final String city;
  final String state;
  final String stateCode;
  final String pincode;
  final String landmark;
  final String? gstIn;
  final bool isDefault;

  String get formattedAddress => [
    flat,
    area,
    if (landmark.isNotEmpty) landmark,
    city,
    state,
    pincode,
  ].where((part) => part.trim().isNotEmpty).join(', ');

  SavedAddress copyWith({
    String? id,
    String? label,
    String? name,
    String? phone,
    String? flat,
    String? area,
    String? city,
    String? state,
    String? stateCode,
    String? pincode,
    String? landmark,
    String? gstIn,
    bool? isDefault,
  }) => SavedAddress(
    id: id ?? this.id,
    label: label ?? this.label,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    flat: flat ?? this.flat,
    area: area ?? this.area,
    city: city ?? this.city,
    state: state ?? this.state,
    stateCode: stateCode ?? this.stateCode,
    pincode: pincode ?? this.pincode,
    landmark: landmark ?? this.landmark,
    gstIn: gstIn ?? this.gstIn,
    isDefault: isDefault ?? this.isDefault,
  );

  factory SavedAddress.fromJson(Map<String, dynamic> json) => SavedAddress(
    id: json['id']?.toString() ?? '',
    label: json['label']?.toString() ?? 'Address',
    name: json['contactName']?.toString() ?? '',
    phone: json['phone']?.toString() ?? '',
    flat: json['line1']?.toString() ?? '',
    area: json['line2']?.toString() ?? '',
    city: json['city']?.toString() ?? '',
    state: json['state']?.toString() ?? '',
    stateCode: json['stateCode']?.toString() ?? '',
    pincode: json['pincode']?.toString() ?? '',
    gstIn: json['gstIn']?.toString(),
    isDefault: json['isDefault'] == true,
  );

  Map<String, Object?> toJson() => {
    'id': id.isEmpty ? null : id,
    'label': label,
    'contactName': name,
    'phone': phone,
    'line1': flat,
    'line2': [area, landmark].where((part) => part.trim().isNotEmpty).join(', '),
    'city': city,
    'state': state,
    'stateCode': stateCode,
    'pincode': pincode,
    'gstIn': gstIn,
    'isDefault': isDefault,
  };
}
