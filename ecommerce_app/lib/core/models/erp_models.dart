import 'dart:convert';

import 'package:flutter/material.dart';

/// Delivery Option Model for managing shipping/delivery methods
class DeliveryOptionModel {
  const DeliveryOptionModel({
    required this.id,
    required this.name,
    required this.description,
    required this.daysMin,
    required this.daysMax,
    required this.baseFee,
    required this.freeShippingThreshold,
    this.isActive = true,
    this.isDefault = false,
    this.sortOrder = 0,
    this.iconName = 'local_shipping',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String description;
  final int daysMin;
  final int daysMax;
  final double baseFee;
  final double freeShippingThreshold;
  final bool isActive;
  final bool isDefault;
  final int sortOrder;
  final String iconName;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get etaLabel {
    if (daysMin == daysMax) {
      return daysMin == 0 ? 'Today' : '$daysMin day${daysMin > 1 ? 's' : ''}';
    }
    return '$daysMin-$daysMax business days';
  }

  String get feeLabel {
    if (baseFee <= 0) return 'Free';
    return '₹${baseFee.toStringAsFixed(0)}';
  }

  factory DeliveryOptionModel.fromJson(Map<String, dynamic> j) => DeliveryOptionModel(
    id: (j['id'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    description: (j['description'] ?? '').toString(),
    daysMin: (j['daysMin'] as num?)?.toInt() ?? 0,
    daysMax: (j['daysMax'] as num?)?.toInt() ?? 0,
    baseFee: (j['baseFee'] as num?)?.toDouble() ?? 0,
    freeShippingThreshold: (j['freeShippingThreshold'] as num?)?.toDouble() ?? 0,
    isActive: (j['isActive'] as bool?) ?? true,
    isDefault: (j['isDefault'] as bool?) ?? false,
    sortOrder: (j['sortOrder'] as num?)?.toInt() ?? 0,
    iconName: (j['iconName'] ?? 'local_shipping').toString(),
    createdAt: DateTime.tryParse((j['createdAt'] ?? '').toString()),
    updatedAt: DateTime.tryParse((j['updatedAt'] ?? '').toString()),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'daysMin': daysMin,
    'daysMax': daysMax,
    'baseFee': baseFee,
    'freeShippingThreshold': freeShippingThreshold,
    'isActive': isActive,
    'isDefault': isDefault,
    'sortOrder': sortOrder,
    'iconName': iconName,
    'createdAt': createdAt?.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
  };

  DeliveryOptionModel copyWith({
    String? id,
    String? name,
    String? description,
    int? daysMin,
    int? daysMax,
    double? baseFee,
    double? freeShippingThreshold,
    bool? isActive,
    bool? isDefault,
    int? sortOrder,
    String? iconName,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DeliveryOptionModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      daysMin: daysMin ?? this.daysMin,
      daysMax: daysMax ?? this.daysMax,
      baseFee: baseFee ?? this.baseFee,
      freeShippingThreshold: freeShippingThreshold ?? this.freeShippingThreshold,
      isActive: isActive ?? this.isActive,
      isDefault: isDefault ?? this.isDefault,
      sortOrder: sortOrder ?? this.sortOrder,
      iconName: iconName ?? this.iconName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class StorefrontCardDisplayConfig {
  const StorefrontCardDisplayConfig({
    this.showBrand = true,
    this.showDesign = true,
    this.showMetalPurity = true,
    this.showNetWeight = true,
    this.showGrossWeight = false,
    this.showStones = true,
    this.showWastage = false,
    this.showMakingCharge = false,
    this.showSku = false,
    this.showPrice = true,
    this.showRating = true,
    this.showQuickAdd = true,
  });

  /// Nothing at all — what the publish dialog opens with the first time, so
  /// every line on the storefront card is a decision the shop owner makes
  /// rather than a value the library picked for them.
  static const StorefrontCardDisplayConfig none = StorefrontCardDisplayConfig(
    showBrand: false,
    showDesign: false,
    showMetalPurity: false,
    showNetWeight: false,
    showGrossWeight: false,
    showStones: false,
    showWastage: false,
    showMakingCharge: false,
    showSku: false,
    showPrice: false,
    showRating: false,
    showQuickAdd: false,
  );

  /// True while the stored value is still the library default, i.e. the owner
  /// has never confirmed a choice. The publish dialog then opens blank
  /// instead of presenting a pre-ticked set as if it had been decided.
  bool get isPristine =>
      _signature == const StorefrontCardDisplayConfig()._signature;

  String get _signature =>
      '$showBrand|$showDesign|$showMetalPurity|$showNetWeight|'
      '$showGrossWeight|$showStones|$showWastage|$showMakingCharge|'
      '$showSku|$showPrice|$showRating|$showQuickAdd';

  final bool showBrand;
  final bool showDesign;
  final bool showMetalPurity;
  final bool showNetWeight;
  final bool showGrossWeight;
  final bool showStones;
  final bool showWastage;
  final bool showMakingCharge;
  final bool showSku;
  final bool showPrice;
  final bool showRating;
  final bool showQuickAdd;

  factory StorefrontCardDisplayConfig.fromJson(Map<String, dynamic>? j) {
    if (j == null || j.isEmpty) return const StorefrontCardDisplayConfig();
    bool b(String key, bool def) {
      final v = j[key];
      if (v is bool) return v;
      if (v is String) return v.toLowerCase() == 'true';
      return def;
    }

    return StorefrontCardDisplayConfig(
      showBrand: b('showBrand', true),
      showDesign: b('showDesign', true),
      showMetalPurity: b('showMetalPurity', true),
      showNetWeight: b('showNetWeight', true),
      showGrossWeight: b('showGrossWeight', false),
      showStones: b('showStones', true),
      showWastage: b('showWastage', false),
      showMakingCharge: b('showMakingCharge', false),
      showSku: b('showSku', false),
      showPrice: b('showPrice', true),
      showRating: b('showRating', true),
      showQuickAdd: b('showQuickAdd', true),
    );
  }

  Map<String, dynamic> toJson() => {
    'showBrand': showBrand,
    'showDesign': showDesign,
    'showMetalPurity': showMetalPurity,
    'showNetWeight': showNetWeight,
    'showGrossWeight': showGrossWeight,
    'showStones': showStones,
    'showWastage': showWastage,
    'showMakingCharge': showMakingCharge,
    'showSku': showSku,
    'showPrice': showPrice,
    'showRating': showRating,
    'showQuickAdd': showQuickAdd,
  };

  StorefrontCardDisplayConfig copyWith({
    bool? showBrand,
    bool? showDesign,
    bool? showMetalPurity,
    bool? showNetWeight,
    bool? showGrossWeight,
    bool? showStones,
    bool? showWastage,
    bool? showMakingCharge,
    bool? showSku,
    bool? showPrice,
    bool? showRating,
    bool? showQuickAdd,
  }) => StorefrontCardDisplayConfig(
    showBrand: showBrand ?? this.showBrand,
    showDesign: showDesign ?? this.showDesign,
    showMetalPurity: showMetalPurity ?? this.showMetalPurity,
    showNetWeight: showNetWeight ?? this.showNetWeight,
    showGrossWeight: showGrossWeight ?? this.showGrossWeight,
    showStones: showStones ?? this.showStones,
    showWastage: showWastage ?? this.showWastage,
    showMakingCharge: showMakingCharge ?? this.showMakingCharge,
    showSku: showSku ?? this.showSku,
    showPrice: showPrice ?? this.showPrice,
    showRating: showRating ?? this.showRating,
    showQuickAdd: showQuickAdd ?? this.showQuickAdd,
  );
}

class CompanySettingsModel {
  const CompanySettingsModel({
    this.companyName = '',
    this.tagline = '',
    this.logoUrl = '',
    this.address = '',
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.gstin = '',
    this.panNo = '',
    this.bisRegNo = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.bankName = '',
    this.accountNo = '',
    this.ifsc = '',
    this.upiId = '',
    this.signatoryLabel = '',
    this.termsAndConditions = '',
    this.cardDisplayConfig = const StorefrontCardDisplayConfig(),
  });

  final String companyName;
  final String tagline;
  final String logoUrl;
  final String address;
  final String city;
  final String state;
  final String pincode;
  final String gstin;
  final String panNo;
  final String bisRegNo;
  final String phone;
  final String email;
  final String website;
  final String bankName;
  final String accountNo;
  final String ifsc;
  final String upiId;
  final String signatoryLabel;
  final String termsAndConditions;
  final StorefrontCardDisplayConfig cardDisplayConfig;

  bool get isEmpty =>
      companyName.trim().isEmpty &&
      gstin.trim().isEmpty &&
      address.trim().isEmpty;

  CompanySettingsModel copyWith({
    StorefrontCardDisplayConfig? cardDisplayConfig,
  }) => CompanySettingsModel(
    companyName: companyName,
    tagline: tagline,
    logoUrl: logoUrl,
    address: address,
    city: city,
    state: state,
    pincode: pincode,
    gstin: gstin,
    panNo: panNo,
    bisRegNo: bisRegNo,
    phone: phone,
    email: email,
    website: website,
    bankName: bankName,
    accountNo: accountNo,
    ifsc: ifsc,
    upiId: upiId,
    signatoryLabel: signatoryLabel,
    termsAndConditions: termsAndConditions,
    cardDisplayConfig: cardDisplayConfig ?? this.cardDisplayConfig,
  );

  factory CompanySettingsModel.fromJson(Map<String, dynamic> j) =>
      CompanySettingsModel(
        companyName: (j['companyName'] ?? '').toString(),
        tagline: (j['tagline'] ?? '').toString(),
        logoUrl: (j['logoUrl'] ?? '').toString(),
        address: (j['address'] ?? '').toString(),
        city: (j['city'] ?? '').toString(),
        state: (j['state'] ?? '').toString(),
        pincode: (j['pincode'] ?? '').toString(),
        gstin: (j['gstin'] ?? '').toString(),
        panNo: (j['panNo'] ?? '').toString(),
        bisRegNo: (j['bisRegNo'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        email: (j['email'] ?? '').toString(),
        website: (j['website'] ?? '').toString(),
        bankName: (j['bankName'] ?? '').toString(),
        accountNo: (j['accountNo'] ?? '').toString(),
        ifsc: (j['ifsc'] ?? '').toString(),
        upiId: (j['upiId'] ?? '').toString(),
        signatoryLabel: (j['signatoryLabel'] ?? '').toString(),
        termsAndConditions: (j['termsAndConditions'] ?? '').toString(),
        cardDisplayConfig: StorefrontCardDisplayConfig.fromJson(
          j['cardDisplayConfig'] is Map
              ? Map<String, dynamic>.from(j['cardDisplayConfig'] as Map)
              : null,
        ),
      );

  Map<String, dynamic> toJson() => {
    'companyName': companyName,
    'tagline': tagline,
    'logoUrl': logoUrl,
    'address': address,
    'city': city,
    'state': state,
    'pincode': pincode,
    'gstin': gstin,
    'panNo': panNo,
    'bisRegNo': bisRegNo,
    'phone': phone,
    'email': email,
    'website': website,
    'bankName': bankName,
    'accountNo': accountNo,
    'ifsc': ifsc,
    'upiId': upiId,
    'signatoryLabel': signatoryLabel,
    'termsAndConditions': termsAndConditions,
    'cardDisplayConfig': cardDisplayConfig.toJson(),
  };
}

class SkuBatchConfigModel {
  const SkuBatchConfigModel({
    this.skuFormatMode = 'alphanumeric',
    this.seqMode = 'numeric',
    this.pattern = '{METAL}-{ITEM}-{SEQ}',
    this.delimiter = '-',
    this.seqDigits = 4,
    this.startSeq = 1,
    this.scope = 'per_metal_item',
    this.batchFormatMode = 'alphanumeric',
    this.batchSeqMode = 'numeric',
    this.batchPattern = '{PREFIX}-{YY}{MM}{DD}-{SEQ}',
    this.batchPrefix = 'BAT',
    this.batchDelimiter = '-',
    this.batchSeqDigits = 3,
    this.batchStartSeq = 1,
    this.batchResetScope = 'daily',
    this.customerOrderPattern = '{PREFIX}-{YYYY}-{RAND}',
    this.customerOrderPrefix = 'ORD',
    this.customOrderPattern = '{PREFIX}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}',
    this.customOrderPrefix = 'CORD',
    this.kaarigarOrderPattern = '{PREFIX}-{KAARIGARID}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}',
    this.kaarigarOrderPrefix = 'WO',
    this.erpOrderPattern = '{PREFIX}-{YY}{MM}{DD}-{SEQ}',
    this.erpOrderPrefix = 'ERP',
    this.erpOrderSeqDigits = 4,
    this.erpOrderStartSeq = 1,
    this.erpOrderResetScope = 'daily',
  });

  final String skuFormatMode;
  final String seqMode;
  final String pattern;
  final String delimiter;
  final int seqDigits;
  final int startSeq;
  final String scope;
  final String batchFormatMode;
  final String batchSeqMode;
  final String batchPattern;
  final String batchPrefix;
  final String batchDelimiter;
  final int batchSeqDigits;
  final int batchStartSeq;
  final String batchResetScope;
  final String customerOrderPattern;
  final String customerOrderPrefix;
  final String customOrderPattern;
  final String customOrderPrefix;
  final String kaarigarOrderPattern;
  final String kaarigarOrderPrefix;
  final String erpOrderPattern;
  final String erpOrderPrefix;
  final int erpOrderSeqDigits;
  final int erpOrderStartSeq;
  final String erpOrderResetScope;

  factory SkuBatchConfigModel.fromJson(Map<String, dynamic> j) =>
      SkuBatchConfigModel(
        skuFormatMode: (j['skuFormatMode'] ?? 'alphanumeric').toString(),
        seqMode: (j['seqMode'] ?? 'numeric').toString(),
        pattern: (j['pattern'] ?? '{METAL}-{ITEM}-{SEQ}').toString(),
        delimiter: (j['delimiter'] ?? '-').toString(),
        seqDigits: (j['seqDigits'] as num?)?.toInt() ?? 4,
        startSeq: (j['startSeq'] as num?)?.toInt() ?? 1,
        scope: (j['scope'] ?? 'per_metal_item').toString(),
        batchFormatMode: (j['batchFormatMode'] ?? 'alphanumeric').toString(),
        batchSeqMode: (j['batchSeqMode'] ?? 'numeric').toString(),
        batchPattern: (j['batchPattern'] ?? '{PREFIX}-{YY}{MM}{DD}-{SEQ}')
            .toString(),
        batchPrefix: (j['batchPrefix'] ?? 'BAT').toString(),
        batchDelimiter: (j['batchDelimiter'] ?? '-').toString(),
        batchSeqDigits: (j['batchSeqDigits'] as num?)?.toInt() ?? 3,
        batchStartSeq: (j['batchStartSeq'] as num?)?.toInt() ?? 1,
        batchResetScope: (j['batchResetScope'] ?? 'daily').toString(),
        customerOrderPattern:
            (j['customerOrderPattern'] ?? '{PREFIX}-{YYYY}-{RAND}').toString(),
        customerOrderPrefix: (j['customerOrderPrefix'] ?? 'ORD').toString(),
        customOrderPattern:
            (j['customOrderPattern'] ??
                    '{PREFIX}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}')
                .toString(),
        customOrderPrefix: (j['customOrderPrefix'] ?? 'CORD').toString(),
        kaarigarOrderPattern:
            (j['kaarigarOrderPattern'] ??
                    '{PREFIX}-{KAARIGARID}-{CUSTID}-{YYYY}{MM}{DD}{HH}{mm}{ss}-{RAND}')
                .toString(),
        kaarigarOrderPrefix: (j['kaarigarOrderPrefix'] ?? 'WO').toString(),
        erpOrderPattern: (j['erpOrderPattern'] ?? '{PREFIX}-{YY}{MM}{DD}-{SEQ}')
            .toString(),
        erpOrderPrefix: (j['erpOrderPrefix'] ?? 'ERP').toString(),
        erpOrderSeqDigits: (j['erpOrderSeqDigits'] as num?)?.toInt() ?? 4,
        erpOrderStartSeq: (j['erpOrderStartSeq'] as num?)?.toInt() ?? 1,
        erpOrderResetScope: (j['erpOrderResetScope'] ?? 'daily').toString(),
      );

  Map<String, dynamic> toJson() => {
    'skuFormatMode': skuFormatMode,
    'seqMode': seqMode,
    'pattern': pattern,
    'delimiter': delimiter,
    'seqDigits': seqDigits,
    'startSeq': startSeq,
    'scope': scope,
    'batchFormatMode': batchFormatMode,
    'batchSeqMode': batchSeqMode,
    'batchPattern': batchPattern,
    'batchPrefix': batchPrefix,
    'batchDelimiter': batchDelimiter,
    'batchSeqDigits': batchSeqDigits,
    'batchStartSeq': batchStartSeq,
    'batchResetScope': batchResetScope,
    'customerOrderPattern': customerOrderPattern,
    'customerOrderPrefix': customerOrderPrefix,
    'customOrderPattern': customOrderPattern,
    'customOrderPrefix': customOrderPrefix,
    'kaarigarOrderPattern': kaarigarOrderPattern,
    'kaarigarOrderPrefix': kaarigarOrderPrefix,
    'erpOrderPattern': erpOrderPattern,
    'erpOrderPrefix': erpOrderPrefix,
    'erpOrderSeqDigits': erpOrderSeqDigits,
    'erpOrderStartSeq': erpOrderStartSeq,
    'erpOrderResetScope': erpOrderResetScope,
  };
}

class StockBatchSessionModel {
  const StockBatchSessionModel({
    required this.id,
    required this.batchNumber,
    this.batchLabel = '',
    this.sourceMode = 'normal',
    this.status = 'open',
    this.floorName = '',
    this.createdByName = '',
    required this.startedAt,
    this.closedAt,
    this.itemCount = 0,
    this.totalGrossGrams = 0,
    this.totalNetGrams = 0,
  });

  final String id;
  final String batchNumber;
  final String batchLabel;
  final String sourceMode;
  final String status;
  final String floorName;
  final String createdByName;
  final DateTime startedAt;
  final DateTime? closedAt;
  final int itemCount;
  final double totalGrossGrams;
  final double totalNetGrams;

  factory StockBatchSessionModel.fromJson(Map<String, dynamic> j) =>
      StockBatchSessionModel(
        id: (j['id'] ?? '').toString(),
        batchNumber: (j['batchNumber'] ?? '').toString(),
        batchLabel: (j['batchLabel'] ?? '').toString(),
        sourceMode: (j['sourceMode'] ?? 'normal').toString(),
        status: (j['status'] ?? 'open').toString(),
        floorName: (j['floorName'] ?? '').toString(),
        createdByName: (j['createdByName'] ?? '').toString(),
        startedAt:
            DateTime.tryParse((j['startedAt'] ?? '').toString()) ??
            DateTime.now(),
        closedAt: DateTime.tryParse((j['closedAt'] ?? '').toString()),
        itemCount: (j['itemCount'] as num?)?.toInt() ?? 0,
        totalGrossGrams: (j['totalGrossGrams'] as num?)?.toDouble() ?? 0,
        totalNetGrams: (j['totalNetGrams'] as num?)?.toDouble() ?? 0,
      );
}

class InvoiceTemplateConfigModel {
  const InvoiceTemplateConfigModel({
    required this.docType,
    this.title = '',
    this.accentTheme = '#222222',
    this.paperFormat = 'A4',
    this.showLogo = true,
    this.showGstin = true,
    this.showTerms = true,
    this.showTare = true,
    this.showStoneRate = true,
    this.showWaMc = true,
    this.showHuid = true,
    this.showDues = true,
  });

  final String docType;
  final String title;
  final String accentTheme;
  final String paperFormat;
  final bool showLogo;
  final bool showGstin;
  final bool showTerms;
  final bool showTare;
  final bool showStoneRate;
  final bool showWaMc;
  final bool showHuid;
  final bool showDues;

  factory InvoiceTemplateConfigModel.fromJson(Map<String, dynamic> j) =>
      InvoiceTemplateConfigModel(
        docType: (j['docType'] ?? 'billing').toString(),
        title: (j['title'] ?? '').toString(),
        accentTheme: (j['accentTheme'] ?? '#222222').toString(),
        paperFormat: (j['paperFormat'] ?? 'A4').toString(),
        showLogo: j['showLogo'] != false,
        showGstin: j['showGstin'] != false,
        showTerms: j['showTerms'] != false,
        showTare: j['showTare'] != false,
        showStoneRate: j['showStoneRate'] != false,
        showWaMc: j['showWaMc'] != false,
        showHuid: j['showHuid'] != false,
        showDues: j['showDues'] != false,
      );

  Map<String, dynamic> toJson() => {
    'docType': docType,
    'title': title,
    'accentTheme': accentTheme,
    'paperFormat': paperFormat,
    'showLogo': showLogo,
    'showGstin': showGstin,
    'showTerms': showTerms,
    'showTare': showTare,
    'showStoneRate': showStoneRate,
    'showWaMc': showWaMc,
    'showHuid': showHuid,
    'showDues': showDues,
  };
}

class StaffPermissionProfileModel {
  const StaffPermissionProfileModel({
    required this.userId,
    required this.userName,
    required this.phone,
    this.email = '',
    this.roleLabel = 'Sales Staff',
    this.branchFloor = '',
    this.isActive = true,
    this.permissions = const {},
  });

  final String userId;
  final String userName;
  final String phone;
  final String email;
  final String roleLabel;
  final String branchFloor;
  final bool isActive;
  final Map<String, Map<String, bool>> permissions;

  bool can(String screen, String action) {
    final s = permissions[screen];
    if (s == null) return false;
    return s[action] == true;
  }

  factory StaffPermissionProfileModel.fromJson(Map<String, dynamic> j) {
    final raw = j['permissions'];
    final map = <String, Map<String, bool>>{};
    if (raw is Map) {
      for (final entry in raw.entries) {
        if (entry.value is Map) {
          map[entry.key.toString()] = (entry.value as Map).map(
            (k, v) => MapEntry(k.toString(), v == true),
          );
        }
      }
    }
    return StaffPermissionProfileModel(
      userId: (j['userId'] ?? '').toString(),
      userName: (j['userName'] ?? '').toString(),
      phone: (j['phone'] ?? '').toString(),
      email: (j['email'] ?? '').toString(),
      roleLabel: (j['roleLabel'] ?? 'Sales Staff').toString(),
      branchFloor: (j['branchFloor'] ?? '').toString(),
      isActive: j['isActive'] != false,
      permissions: map,
    );
  }
}

class GoldRateMatrixEntry {
  const GoldRateMatrixEntry({
    required this.id,
    required this.metal,
    required this.karat,
    required this.ratePerGram,
    this.ratePer10g = 0,
    this.source = 'manual',
    required this.effectiveAt,
  });

  final String id;
  final String metal;
  final String karat;
  final double ratePerGram;
  final double ratePer10g;
  final String source;
  final DateTime effectiveAt;

  factory GoldRateMatrixEntry.fromJson(Map<String, dynamic> j) {
    final rpg =
        (j['ratePerGram'] as num?)?.toDouble() ??
        (((j['ratePerGramMinor'] as num?)?.toDouble() ?? 0) / 100.0);
    return GoldRateMatrixEntry(
      id: (j['id'] ?? '').toString(),
      metal: (j['metal'] ?? '').toString(),
      karat: (j['karat'] ?? '').toString(),
      ratePerGram: rpg,
      ratePer10g: (j['ratePer10g'] as num?)?.toDouble() ?? rpg * 10,
      source: (j['source'] ?? 'manual').toString(),
      effectiveAt:
          DateTime.tryParse((j['effectiveAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

class ErpKaarigarVisibility {
  const ErpKaarigarVisibility({
    this.orders = true,
    this.payments = true,
    this.designs = true,
    this.delivery = false,
  });

  final bool orders;
  final bool payments;
  final bool designs;
  final bool delivery;

  ErpKaarigarVisibility copyWith({
    bool? orders,
    bool? payments,
    bool? designs,
    bool? delivery,
  }) => ErpKaarigarVisibility(
    orders: orders ?? this.orders,
    payments: payments ?? this.payments,
    designs: designs ?? this.designs,
    delivery: delivery ?? this.delivery,
  );

  Map<String, dynamic> toJson() => {
    'orders': orders,
    'payments': payments,
    'designs': designs,
    'delivery': delivery,
  };

  factory ErpKaarigarVisibility.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const ErpKaarigarVisibility();
    return ErpKaarigarVisibility(
      orders: j['orders'] as bool? ?? true,
      payments: j['payments'] as bool? ?? true,
      designs: j['designs'] as bool? ?? true,
      delivery: j['delivery'] as bool? ?? false,
    );
  }
}

class ErpKaarigarModel {
  const ErpKaarigarModel({
    required this.id,
    this.userId = '',
    required this.name,
    required this.phone,
    this.email = '',
    this.workshopName = '',
    this.specialty = '',
    this.wastageAllowancePct = 2.0,
    this.ratePerGram = 0,
    this.pendingDues = 0,
    this.isActive = true,
    this.visibility = const ErpKaarigarVisibility(),
  });

  final String id;
  final String userId;
  final String name;
  final String phone;
  final String email;
  final String workshopName;
  final String specialty;
  final double wastageAllowancePct;
  final double ratePerGram;
  final double pendingDues;
  final bool isActive;
  final ErpKaarigarVisibility visibility;

  factory ErpKaarigarModel.fromJson(Map<String, dynamic> j) => ErpKaarigarModel(
    id: (j['id'] ?? '').toString(),
    userId: (j['userId'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    phone: (j['phone'] ?? '').toString(),
    email: (j['email'] ?? '').toString(),
    workshopName: (j['workshopName'] ?? '').toString(),
    specialty: (j['specialty'] ?? '').toString(),
    wastageAllowancePct: (j['wastageAllowancePct'] as num?)?.toDouble() ?? 2.0,
    ratePerGram: ((j['ratePerGramMinor'] as num?)?.toDouble() ?? 0) / 100.0,
    pendingDues: ((j['pendingDuesMinor'] as num?)?.toDouble() ?? 0) / 100.0,
    isActive: j['isActive'] != false,
    visibility: ErpKaarigarVisibility.fromJson(
      j['visibility'] is Map
          ? Map<String, dynamic>.from(j['visibility'] as Map)
          : null,
    ),
  );
}

class WorkshopMaterialModel {
  const WorkshopMaterialModel({
    this.id = '',
    required this.kind,
    required this.materialName,
    this.purity = '',
    this.qtyCount = 1,
    required this.weightGrams,
    this.unit = 'grams',
    this.ratePerUnit = 0,
    this.notes = '',
  });

  final String id;
  final String kind; // metal_bar | biscuit | raw_stone
  final String materialName;
  final String purity;
  final int qtyCount;
  final double weightGrams;
  final String unit;
  final double ratePerUnit;
  final String notes;

  factory WorkshopMaterialModel.fromJson(Map<String, dynamic> j) =>
      WorkshopMaterialModel(
        id: (j['id'] ?? '').toString(),
        kind: (j['kind'] ?? 'metal_bar').toString(),
        materialName: (j['materialName'] ?? '').toString(),
        purity: (j['purity'] ?? '').toString(),
        qtyCount: (j['qtyCount'] as num?)?.toInt() ?? 1,
        weightGrams: (j['weightGrams'] as num?)?.toDouble() ?? 0,
        unit: (j['unit'] ?? 'grams').toString(),
        ratePerUnit: (j['ratePerUnit'] as num?)?.toDouble() ?? 0,
        notes: (j['notes'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
    'kind': kind,
    'materialName': materialName,
    'purity': purity,
    'qtyCount': qtyCount,
    'weightGrams': weightGrams,
    'unit': unit,
    'ratePerUnit': ratePerUnit,
    'notes': notes,
  };
}

class WorkshopConsumptionModel {
  const WorkshopConsumptionModel({
    required this.id,
    required this.workshopOrderId,
    required this.workshopOrderNumber,
    this.customerName = '',
    this.customerOrderId,
    this.kaarigarId = '',
    this.kaarigarName = '',
    required this.consumedAt,
    this.consumedByName = '',
    this.consumptionType = 'partial',
    required this.itemName,
    required this.metal,
    this.itemCategory = '',
    this.design = '',
    this.purity = '',
    this.hsnCode = '',
    this.grossWeightGrams = 0,
    this.tareWeight1Grams = 0,
    this.tareWeight2Grams = 0,
    this.stoneMasterId = '',
    this.stoneName = '',
    this.stoneCountUsed = 0,
    this.stoneWeightGrams = 0,
    this.stoneRate = 0,
    this.stoneCountReturned = 0,
    this.stoneWeightReturnedGrams = 0,
    this.netWeightGrams = 0,
    this.wastagePercent = 0,
    this.makingChargeKind = 'per_gram',
    this.makingChargeValue = 0,
    this.labourPayable = 0,
    this.metalReturnedGrams = 0,
    this.pushedToStockProductId,
    this.notes = '',
    this.images = const [],
    this.videos = const [],
  });

  final String id;
  final String workshopOrderId;
  final String workshopOrderNumber;
  final String customerName;
  final String? customerOrderId;
  final String kaarigarId;
  final String kaarigarName;
  final DateTime consumedAt;
  final String consumedByName;
  final String consumptionType;
  final String itemName;
  final String metal;
  final String itemCategory;
  final String design;
  final String purity;
  final String hsnCode;
  final double grossWeightGrams;
  final double tareWeight1Grams;
  final double tareWeight2Grams;
  final String stoneMasterId;
  final String stoneName;
  final int stoneCountUsed;
  final double stoneWeightGrams;
  final double stoneRate;
  final int stoneCountReturned;
  final double stoneWeightReturnedGrams;
  final double netWeightGrams;
  final double wastagePercent;
  final String makingChargeKind;
  final double makingChargeValue;
  final double labourPayable;
  final double metalReturnedGrams;
  final String? pushedToStockProductId;
  final String notes;
  final List<String> images;
  final List<String> videos;

  factory WorkshopConsumptionModel.fromJson(Map<String, dynamic> j) =>
      WorkshopConsumptionModel(
        id: (j['id'] ?? '').toString(),
        workshopOrderId: (j['workshopOrderId'] ?? '').toString(),
        workshopOrderNumber: (j['workshopOrderNumber'] ?? '').toString(),
        customerName: (j['customerName'] ?? '').toString(),
        customerOrderId: j['customerOrderId']?.toString(),
        kaarigarId: (j['kaarigarId'] ?? '').toString(),
        kaarigarName: (j['kaarigarName'] ?? '').toString(),
        consumedAt:
            DateTime.tryParse((j['consumedAt'] ?? '').toString()) ??
            DateTime.now(),
        consumedByName: (j['consumedByName'] ?? '').toString(),
        consumptionType: (j['consumptionType'] ?? 'partial').toString(),
        itemName: (j['itemName'] ?? '').toString(),
        metal: (j['metal'] ?? '').toString(),
        itemCategory: (j['itemCategory'] ?? '').toString(),
        design: (j['design'] ?? '').toString(),
        purity: (j['purity'] ?? '').toString(),
        hsnCode: (j['hsnCode'] ?? '').toString(),
        grossWeightGrams: (j['grossWeightGrams'] as num?)?.toDouble() ?? 0,
        tareWeight1Grams: (j['tareWeight1Grams'] as num?)?.toDouble() ?? 0,
        tareWeight2Grams: (j['tareWeight2Grams'] as num?)?.toDouble() ?? 0,
        stoneMasterId: (j['stoneMasterId'] ?? '').toString(),
        stoneName: (j['stoneName'] ?? '').toString(),
        stoneCountUsed: (j['stoneCountUsed'] as num?)?.toInt() ?? 0,
        stoneWeightGrams: (j['stoneWeightGrams'] as num?)?.toDouble() ?? 0,
        stoneRate: (j['stoneRate'] as num?)?.toDouble() ?? 0,
        stoneCountReturned: (j['stoneCountReturned'] as num?)?.toInt() ?? 0,
        stoneWeightReturnedGrams:
            (j['stoneWeightReturnedGrams'] as num?)?.toDouble() ?? 0,
        netWeightGrams: (j['netWeightGrams'] as num?)?.toDouble() ?? 0,
        wastagePercent: (j['wastagePercent'] as num?)?.toDouble() ?? 0,
        makingChargeKind: (j['makingChargeKind'] ?? 'per_gram').toString(),
        makingChargeValue: (j['makingChargeValue'] as num?)?.toDouble() ?? 0,
        labourPayable: (j['labourPayable'] as num?)?.toDouble() ?? 0,
        metalReturnedGrams: (j['metalReturnedGrams'] as num?)?.toDouble() ?? 0,
        pushedToStockProductId: j['pushedToStockProductId']?.toString(),
        notes: (j['notes'] ?? '').toString(),
        images: (j['images'] as List? ?? const []).map((e) => e.toString()).toList(),
        videos: (j['videos'] as List? ?? const []).map((e) => e.toString()).toList(),
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'workshopOrderId': workshopOrderId,
    'workshopOrderNumber': workshopOrderNumber,
    'customerName': customerName,
    'customerOrderId': customerOrderId,
    'kaarigarId': kaarigarId,
    'kaarigarName': kaarigarName,
    'consumedAt': consumedAt.toIso8601String(),
    'consumedByName': consumedByName,
    'consumptionType': consumptionType,
    'itemName': itemName,
    'metal': metal,
    'itemCategory': itemCategory,
    'design': design,
    'purity': purity,
    'hsnCode': hsnCode,
    'grossWeightGrams': grossWeightGrams,
    'tareWeight1Grams': tareWeight1Grams,
    'tareWeight2Grams': tareWeight2Grams,
    'stoneMasterId': stoneMasterId,
    'stoneName': stoneName,
    'stoneCountUsed': stoneCountUsed,
    'stoneWeightGrams': stoneWeightGrams,
    'stoneRate': stoneRate,
    'stoneCountReturned': stoneCountReturned,
    'stoneWeightReturnedGrams': stoneWeightReturnedGrams,
    'netWeightGrams': netWeightGrams,
    'wastagePercent': wastagePercent,
    'makingChargeKind': makingChargeKind,
    'makingChargeValue': makingChargeValue,
    'labourPayable': labourPayable,
    'metalReturnedGrams': metalReturnedGrams,
    'pushedToStockProductId': pushedToStockProductId,
    'notes': notes,
    if (images.isNotEmpty) 'images': images,
    if (videos.isNotEmpty) 'videos': videos,
  };

  WorkshopConsumptionModel copyWith({
    String? id,
    String? workshopOrderId,
    String? workshopOrderNumber,
    String? customerName,
    String? customerOrderId,
    String? kaarigarId,
    String? kaarigarName,
    DateTime? consumedAt,
    String? consumedByName,
    String? consumptionType,
    String? itemName,
    String? metal,
    String? itemCategory,
    String? design,
    String? purity,
    String? hsnCode,
    double? grossWeightGrams,
    double? tareWeight1Grams,
    double? tareWeight2Grams,
    String? stoneMasterId,
    String? stoneName,
    int? stoneCountUsed,
    double? stoneWeightGrams,
    double? stoneRate,
    int? stoneCountReturned,
    double? stoneWeightReturnedGrams,
    double? netWeightGrams,
    double? wastagePercent,
    String? makingChargeKind,
    double? makingChargeValue,
    double? labourPayable,
    double? metalReturnedGrams,
    String? pushedToStockProductId,
    String? notes,
    List<String>? images,
    List<String>? videos,
  }) {
    return WorkshopConsumptionModel(
      id: id ?? this.id,
      workshopOrderId: workshopOrderId ?? this.workshopOrderId,
      workshopOrderNumber: workshopOrderNumber ?? this.workshopOrderNumber,
      customerName: customerName ?? this.customerName,
      customerOrderId: customerOrderId ?? this.customerOrderId,
      kaarigarId: kaarigarId ?? this.kaarigarId,
      kaarigarName: kaarigarName ?? this.kaarigarName,
      consumedAt: consumedAt ?? this.consumedAt,
      consumedByName: consumedByName ?? this.consumedByName,
      consumptionType: consumptionType ?? this.consumptionType,
      itemName: itemName ?? this.itemName,
      metal: metal ?? this.metal,
      itemCategory: itemCategory ?? this.itemCategory,
      design: design ?? this.design,
      purity: purity ?? this.purity,
      hsnCode: hsnCode ?? this.hsnCode,
      grossWeightGrams: grossWeightGrams ?? this.grossWeightGrams,
      tareWeight1Grams: tareWeight1Grams ?? this.tareWeight1Grams,
      tareWeight2Grams: tareWeight2Grams ?? this.tareWeight2Grams,
      stoneMasterId: stoneMasterId ?? this.stoneMasterId,
      stoneName: stoneName ?? this.stoneName,
      stoneCountUsed: stoneCountUsed ?? this.stoneCountUsed,
      stoneWeightGrams: stoneWeightGrams ?? this.stoneWeightGrams,
      stoneRate: stoneRate ?? this.stoneRate,
      stoneCountReturned: stoneCountReturned ?? this.stoneCountReturned,
      stoneWeightReturnedGrams: stoneWeightReturnedGrams ?? this.stoneWeightReturnedGrams,
      netWeightGrams: netWeightGrams ?? this.netWeightGrams,
      wastagePercent: wastagePercent ?? this.wastagePercent,
      makingChargeKind: makingChargeKind ?? this.makingChargeKind,
      makingChargeValue: makingChargeValue ?? this.makingChargeValue,
      labourPayable: labourPayable ?? this.labourPayable,
      metalReturnedGrams: metalReturnedGrams ?? this.metalReturnedGrams,
      pushedToStockProductId: pushedToStockProductId ?? this.pushedToStockProductId,
      notes: notes ?? this.notes,
      images: images ?? this.images,
      videos: videos ?? this.videos,
    );
  }
}

class WorkshopOrderModel {
  const WorkshopOrderModel({
    required this.id,
    required this.orderNumber,
    this.customerOrderId,
    this.customerName = '',
    required this.kaarigarId,
    this.kaarigarName = '',
    this.status = 'issued',
    this.metal = '',
    this.purity = '',
    this.hsnCode = '',
    this.issuedWeightGrams = 0,
    this.consumedWeightGrams = 0,
    this.returnedWeightGrams = 0,
    required this.issuedAt,
    this.dueDate,
    this.revisedDate,
    this.completedAt,
    this.notes = '',
    this.materials = const [],
    this.unstockedCount = 0,
    this.totalConsumedCount = 0,
    this.images = const [],
    this.videos = const [],
    this.kaarigarCanEdit = false,
    this.kaarigarCanDelete = false,
    this.customOrderId,
    this.customerOrderNumber = '',
    this.customOrderNumber = '',
    this.erpOrderNumber = '',
  });

  final String id;
  final String orderNumber;
  final String? customerOrderId;
  final String? customOrderId;
  final String customerOrderNumber;
  final String customOrderNumber;
  final String erpOrderNumber;
  final String customerName;
  final String kaarigarId;
  final String kaarigarName;
  final String status;
  final String metal;
  final String purity;
  final String hsnCode;
  final double issuedWeightGrams;
  final double consumedWeightGrams;
  final double returnedWeightGrams;
  final DateTime issuedAt;
  final DateTime? dueDate;
  final DateTime? revisedDate;
  final DateTime? completedAt;
  final String notes;
  final List<WorkshopMaterialModel> materials;
  final int unstockedCount;
  final int totalConsumedCount;
  final List<String> images;
  final List<String> videos;
  final bool kaarigarCanEdit;
  final bool kaarigarCanDelete;
  DateTime? get effectiveDueDate => revisedDate ?? dueDate;
  double get remainingWeightGrams =>
      (issuedWeightGrams - consumedWeightGrams - returnedWeightGrams)
          .clamp(0.0, double.infinity);
  bool get isCompleted =>
      status == 'delivered' ||
      status == 'consumed' ||
      status == 'settled' ||
      status == 'fully_delivered';
  bool get isOverdue {
    final due = effectiveDueDate;
    if (due == null || isCompleted || status == 'cancelled') return false;
    return due.isBefore(DateTime.now());
  }

  factory WorkshopOrderModel.fromJson(
    Map<String, dynamic> j,
  ) => WorkshopOrderModel(
    id: (j['id'] ?? j['Id'] ?? '').toString(),
    orderNumber: (j['orderNumber'] ?? j['OrderNumber'] ?? '').toString(),
    customerOrderId: (j['customerOrderId'] ?? j['CustomerOrderId'])?.toString(),
    customerName: (j['customerName'] ?? j['CustomerName'] ?? '').toString(),
    kaarigarId: (j['kaarigarId'] ?? j['KaarigarId'] ?? '').toString(),
    kaarigarName: (j['kaarigarName'] ?? j['KaarigarName'] ?? '').toString(),
    status: (j['status'] ?? j['Status'] ?? 'issued').toString(),
    metal: (j['metal'] ?? '').toString(),
    purity: (j['purity'] ?? '').toString(),
    hsnCode: (j['hsnCode'] ?? '').toString(),
    issuedWeightGrams: (j['issuedWeightGrams'] as num?)?.toDouble() ?? 0,
    consumedWeightGrams: (j['consumedWeightGrams'] as num?)?.toDouble() ?? 0,
    returnedWeightGrams: (j['returnedWeightGrams'] as num?)?.toDouble() ?? 0,
    issuedAt:
        DateTime.tryParse((j['issuedAt'] ?? '').toString()) ?? DateTime.now(),
    dueDate: DateTime.tryParse((j['dueDate'] ?? '').toString()),
    revisedDate: DateTime.tryParse((j['revisedDate'] ?? '').toString()),
    completedAt: DateTime.tryParse((j['completedAt'] ?? '').toString()),
    notes: (j['notes'] ?? '').toString(),
    materials: (j['materials'] as List? ?? const [])
        .map(
          (e) => WorkshopMaterialModel.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList(),
    unstockedCount: (j['unstockedCount'] as num?)?.toInt() ?? 0,
    totalConsumedCount: (j['totalConsumedCount'] as num?)?.toInt() ?? 0,
    images: (j['images'] as List? ?? const []).cast<String>(),
    videos: (j['videos'] as List? ?? const []).cast<String>(),
    kaarigarCanEdit: (j['kaarigarCanEdit'] as bool?) ?? false,
    kaarigarCanDelete: (j['kaarigarCanDelete'] as bool?) ?? false,
    customOrderId: (j['customOrderId'] ?? j['CustomOrderId'])?.toString(),
    customerOrderNumber:
        (j['customerOrderNumber'] ?? j['CustomerOrderNumber'] ?? '').toString(),
    customOrderNumber:
        (j['customOrderNumber'] ?? j['CustomOrderNumber'] ?? '').toString(),
    erpOrderNumber:
        (j['erpOrderNumber'] ?? j['ErpOrderNumber'] ?? '').toString(),
  );
}

class UnstockedWorkshopOrderModel {
  const UnstockedWorkshopOrderModel({
    required this.workshopOrderId,
    required this.orderNumber,
    this.customerOrderId,
    this.customerName = '',
    this.kaarigarName = '',
    this.status = '',
    this.unstockedItems = const [],
  });

  final String workshopOrderId;
  final String orderNumber;
  final String? customerOrderId;
  final String customerName;
  final String kaarigarName;
  final String status;
  final List<WorkshopConsumptionModel> unstockedItems;

  factory UnstockedWorkshopOrderModel.fromJson(Map<String, dynamic> j) =>
      UnstockedWorkshopOrderModel(
        workshopOrderId: (j['workshopOrderId'] ?? '').toString(),
        orderNumber: (j['orderNumber'] ?? '').toString(),
        customerOrderId: j['customerOrderId']?.toString(),
        customerName: (j['customerName'] ?? '').toString(),
        kaarigarName: (j['kaarigarName'] ?? '').toString(),
        status: (j['status'] ?? '').toString(),
        unstockedItems: (j['unstockedItems'] as List? ?? const [])
            .map(
              (e) => WorkshopConsumptionModel.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList(),
      );
}

class KaarigarPaymentModel {
  const KaarigarPaymentModel({
    required this.id,
    required this.kaarigarId,
    this.kaarigarName = '',
    this.workshopOrderId,
    this.workshopOrderNumber = '',
    this.amount = 0,
    this.paymentStatus = 'paid',
    this.paymentMode = 'upi',
    this.referenceNo = '',
    required this.paidAt,
    this.createdByName = '',
    this.notes = '',
  });

  final String id;
  final String kaarigarId;
  final String kaarigarName;
  final String? workshopOrderId;
  final String workshopOrderNumber;
  final double amount;
  final String paymentStatus;
  final String paymentMode;
  final String referenceNo;
  final DateTime paidAt;
  final String createdByName;
  final String notes;

  factory KaarigarPaymentModel.fromJson(Map<String, dynamic> j) =>
      KaarigarPaymentModel(
        id: (j['id'] ?? '').toString(),
        kaarigarId: (j['kaarigarId'] ?? '').toString(),
        kaarigarName: (j['kaarigarName'] ?? '').toString(),
        workshopOrderId: j['workshopOrderId']?.toString(),
        workshopOrderNumber: (j['workshopOrderNumber'] ?? '').toString(),
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        paymentStatus: (j['paymentStatus'] ?? 'paid').toString(),
        paymentMode: (j['paymentMode'] ?? 'upi').toString(),
        referenceNo: (j['referenceNo'] ?? '').toString(),
        paidAt:
            DateTime.tryParse((j['paidAt'] ?? '').toString()) ?? DateTime.now(),
        createdByName: (j['createdByName'] ?? '').toString(),
        notes: (j['notes'] ?? '').toString(),
      );
}

class ErpCustomerModel {
  const ErpCustomerModel({
    required this.id,
    this.userId,
    required this.name,
    this.firmName = '',
    required this.phone,
    this.email = '',
    this.gstin = '',
    this.customerType = 'B2B Retailer',
    this.address = '',
    this.state = '',
    this.pincode = '',
    this.creditLimit = 0,
    this.loyaltyPoints = 0,
  });

  final String id;
  final String? userId;
  final String name;
  final String firmName;
  final String phone;
  final String email;
  final String gstin;
  final String customerType;
  final String address;
  final String state;
  final String pincode;
  final double creditLimit;
  final int loyaltyPoints;

  factory ErpCustomerModel.fromJson(Map<String, dynamic> j) => ErpCustomerModel(
    id: (j['id'] ?? '').toString(),
    userId: j['userId']?.toString(),
    name: (j['name'] ?? '').toString(),
    firmName: (j['firmName'] ?? '').toString(),
    phone: (j['phone'] ?? '').toString(),
    email: (j['email'] ?? '').toString(),
    gstin: (j['gstin'] ?? '').toString(),
    customerType: (j['customerType'] ?? 'B2B Retailer').toString(),
    address: (j['address'] ?? '').toString(),
    state: (j['state'] ?? '').toString(),
    pincode: (j['pincode'] ?? '').toString(),
    creditLimit: (j['creditLimit'] as num?)?.toDouble() ?? 0,
    loyaltyPoints: (j['loyaltyPoints'] as num?)?.toInt() ?? 0,
  );
}

class CustomerPaymentLogModel {
  const CustomerPaymentLogModel({
    required this.id,
    this.orderId,
    this.orderNumber = '',
    this.invoiceNumber = '',
    this.customerId,
    this.customerName = '',
    this.amount = 0,
    this.remainingDue = 0,
    this.paymentType = 'partial_installment',
    this.paymentMode = 'upi',
    this.referenceNo = '',
    this.receiptNo = '',
    this.collectedByName = '',
    required this.paidAt,
    this.notes = '',
  });

  final String id;
  final String? orderId;
  final String orderNumber;
  final String invoiceNumber;
  final String? customerId;
  final String customerName;
  final double amount;
  final double remainingDue;
  final String paymentType;
  final String paymentMode;
  final String referenceNo;
  final String receiptNo;
  final String collectedByName;
  final DateTime paidAt;
  final String notes;

  factory CustomerPaymentLogModel.fromJson(Map<String, dynamic> j) =>
      CustomerPaymentLogModel(
        id: (j['id'] ?? '').toString(),
        orderId: j['orderId']?.toString(),
        orderNumber: (j['orderNumber'] ?? '').toString(),
        invoiceNumber: (j['invoiceNumber'] ?? '').toString(),
        customerId: j['customerId']?.toString(),
        customerName: (j['customerName'] ?? '').toString(),
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        remainingDue: (j['remainingDue'] as num?)?.toDouble() ?? 0,
        paymentType: (j['paymentType'] ?? 'partial_installment').toString(),
        paymentMode: (j['paymentMode'] ?? 'upi').toString(),
        referenceNo: (j['referenceNo'] ?? '').toString(),
        receiptNo: (j['receiptNo'] ?? '').toString(),
        collectedByName: (j['collectedByName'] ?? '').toString(),
        paidAt:
            DateTime.tryParse((j['paidAt'] ?? '').toString()) ?? DateTime.now(),
        notes: (j['notes'] ?? '').toString(),
      );
}

class ErpOrderItemModel {
  const ErpOrderItemModel({
    required this.id,
    required this.productId,
    required this.sku,
    required this.name,
    this.brand = '',
    this.hsnCode = '',
    this.quantity = 1,
    this.unitPrice = 0,
    this.lineNet = 0,
    this.tax = 0,
    this.cancelled = false,
    this.stockStatus = 'available',
    this.metal = '',
    this.purity = '',
    this.netWeightGrams = 0,
    this.grossWeightGrams = 0,
    this.wastagePercent = 0,
    this.makingChargeKind = '',
    this.makingChargeValue = 0,
    this.stoneValue = 0,
    this.deliveredQuantity = 0,
  });

  final String id;
  final String productId;
  final String sku;
  final String name;
  final String brand;
  final String hsnCode;
  final int quantity;
  final double unitPrice;
  final double lineNet;
  final double tax;
  final bool cancelled;
  final String stockStatus;
  final String metal;
  final String purity;
  final double netWeightGrams;
  final double grossWeightGrams;
  final double wastagePercent;
  final String makingChargeKind;
  final double makingChargeValue;
  final double stoneValue;
  final int deliveredQuantity;

  factory ErpOrderItemModel.fromJson(Map<String, dynamic> j) =>
      ErpOrderItemModel(
        id: (j['id'] ?? '').toString(),
        productId: (j['productId'] ?? '').toString(),
        sku: (j['sku'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        brand: (j['brand'] ?? '').toString(),
        hsnCode: (j['hsnCode'] ?? '').toString(),
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
        unitPrice: (j['unitPrice'] as num?)?.toDouble() ?? 0,
        lineNet: (j['lineNet'] as num?)?.toDouble() ?? 0,
        tax: (j['tax'] as num?)?.toDouble() ?? 0,
        cancelled: j['cancelled'] == true,
        stockStatus: (j['stockStatus'] ?? 'available').toString(),
        metal: (j['metal'] ?? '').toString(),
        purity: (j['purity'] ?? '').toString(),
        netWeightGrams: (j['netWeightGrams'] as num?)?.toDouble() ?? 0,
        grossWeightGrams: (j['grossWeightGrams'] as num?)?.toDouble() ?? 0,
        wastagePercent: (j['wastagePercent'] as num?)?.toDouble() ?? 0,
        makingChargeKind: (j['makingChargeKind'] ?? '').toString(),
        makingChargeValue: (j['makingChargeValue'] as num?)?.toDouble() ?? 0,
        stoneValue: (j['stoneValue'] as num?)?.toDouble() ?? 0,
        deliveredQuantity: (j['deliveredQuantity'] as num?)?.toInt() ?? 0,
      );
}

class ErpCustomerOrderModel {
  const ErpCustomerOrderModel({
    required this.id,
    required this.orderNumber,
    required this.customerId,
    required this.customerName,
    this.customerPhone = '',
    this.orderKind = 'reservation',
    this.rateMode = 'fixed_rate',
    this.lockedRatePerGram = 0,
    this.rateLockedAt,
    this.billedRatePerGram = 0,
    this.status = 'placed',
    this.paymentStatus = 'pending',
    this.subtotal = 0,
    this.tax = 0,
    this.total = 0,
    this.paidAmount = 0,
    this.balanceDue = 0,
    this.oldGoldDeduction = 0,
    this.dueSinceDate,
    this.dueDays = 0,
    this.dueDate,
    this.holdExpiresAt,
    this.billedAt,
    this.invoiceNumber = '',
    this.allItemsReceived = true,
    required this.placedAt,
    this.customSpec = const {},
    this.items = const [],
    this.payments = const [],
    this.expectedDeliveryDate,
    this.revisedDeliveryDate,
    this.deliveryStatus = 'pending',
    this.deliveredQuantity = 0,
    this.totalQuantity = 0,
    this.linkedWorkshopOrderNumbers = '',
    this.erpOrderNumber = '',
  });

  final String id;
  final String orderNumber;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String orderKind;
  final String rateMode;
  final double lockedRatePerGram;
  final DateTime? rateLockedAt;
  final double billedRatePerGram;
  final String status;
  final String paymentStatus;
  final double subtotal;
  final double tax;
  final double total;
  final double paidAmount;
  final double balanceDue;
  final double oldGoldDeduction;
  final DateTime? dueSinceDate;
  final int dueDays;
  final DateTime? dueDate;
  final DateTime? holdExpiresAt;
  final DateTime? billedAt;
  final String invoiceNumber;
  final bool allItemsReceived;
  final DateTime placedAt;
  final Map<String, dynamic> customSpec;
  final List<ErpOrderItemModel> items;
  final List<CustomerPaymentLogModel> payments;
  final DateTime? expectedDeliveryDate;
  final DateTime? revisedDeliveryDate;
  final String deliveryStatus;
  final int deliveredQuantity;
  final int totalQuantity;
  final String linkedWorkshopOrderNumbers;
  final String erpOrderNumber;

  DateTime? get effectiveDeliveryDate =>
      revisedDeliveryDate ?? expectedDeliveryDate;

  factory ErpCustomerOrderModel.fromJson(
    Map<String, dynamic> j,
  ) => ErpCustomerOrderModel(
    id: (j['id'] ?? '').toString(),
    orderNumber: (j['orderNumber'] ?? '').toString(),
    customerId: (j['customerId'] ?? '').toString(),
    customerName: (j['customerName'] ?? '').toString(),
    customerPhone: (j['customerPhone'] ?? '').toString(),
    orderKind: (j['orderKind'] ?? 'reservation').toString(),
    rateMode: (j['rateMode'] ?? 'fixed_rate').toString(),
    lockedRatePerGram: (j['lockedRatePerGram'] as num?)?.toDouble() ?? 0,
    rateLockedAt: DateTime.tryParse((j['rateLockedAt'] ?? '').toString()),
    billedRatePerGram: (j['billedRatePerGram'] as num?)?.toDouble() ?? 0,
    status: (j['status'] ?? 'placed').toString(),
    paymentStatus: (j['paymentStatus'] ?? 'pending').toString(),
    subtotal: (j['subtotal'] as num?)?.toDouble() ?? 0,
    tax: (j['tax'] as num?)?.toDouble() ?? 0,
    total: (j['total'] as num?)?.toDouble() ?? 0,
    paidAmount: (j['paidAmount'] as num?)?.toDouble() ?? 0,
    balanceDue: (j['balanceDue'] as num?)?.toDouble() ?? 0,
    oldGoldDeduction: (j['oldGoldDeduction'] as num?)?.toDouble() ?? 0,
    dueSinceDate: DateTime.tryParse((j['dueSinceDate'] ?? '').toString()),
    dueDays: (j['dueDays'] as num?)?.toInt() ?? 0,
    dueDate: DateTime.tryParse((j['dueDate'] ?? '').toString()),
    holdExpiresAt: DateTime.tryParse((j['holdExpiresAt'] ?? '').toString()),
    billedAt: DateTime.tryParse((j['billedAt'] ?? '').toString()),
    invoiceNumber: (j['invoiceNumber'] ?? '').toString(),
    allItemsReceived: j['allItemsReceived'] != false,
    placedAt:
        DateTime.tryParse((j['placedAt'] ?? '').toString()) ?? DateTime.now(),
    customSpec: j['customSpec'] is Map
        ? Map<String, dynamic>.from(j['customSpec'] as Map)
        : (j['customSpec'] is String
              ? (jsonDecode(j['customSpec'] as String) as Map<String, dynamic>)
              : const {}),
    items: (j['items'] as List? ?? const [])
        .map(
          (e) =>
              ErpOrderItemModel.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
    payments: (j['payments'] as List? ?? const [])
        .map(
          (e) => CustomerPaymentLogModel.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList(),
    expectedDeliveryDate: DateTime.tryParse(
      (j['expectedDeliveryDate'] ?? '').toString(),
    ),
    revisedDeliveryDate: DateTime.tryParse(
      (j['revisedDeliveryDate'] ?? '').toString(),
    ),
    deliveryStatus: (j['deliveryStatus'] ?? 'pending').toString(),
    deliveredQuantity: (j['deliveredQuantity'] as num?)?.toInt() ?? 0,
    totalQuantity: (j['totalQuantity'] as num?)?.toInt() ?? 0,
    linkedWorkshopOrderNumbers:
        (j['linkedWorkshopOrderNumbers'] ?? '').toString(),
    erpOrderNumber: (j['erpOrderNumber'] ?? '').toString(),
  );
}

class SalesReturnModel {
  const SalesReturnModel({
    required this.id,
    required this.returnNumber,
    this.invoiceNumber = '',
    this.orderId,
    this.productId,
    this.sku = '',
    required this.itemName,
    this.customerId,
    this.customerName = '',
    this.disposition = 'restock',
    this.refundMode = 'upi',
    this.refundAmount = 0,
    this.reason = '',
    this.returnedByName = '',
    required this.returnedAt,
  });

  final String id;
  final String returnNumber;
  final String invoiceNumber;
  final String? orderId;
  final String? productId;
  final String sku;
  final String itemName;
  final String? customerId;
  final String customerName;
  final String disposition;
  final String refundMode;
  final double refundAmount;
  final String reason;
  final String returnedByName;
  final DateTime returnedAt;

  factory SalesReturnModel.fromJson(Map<String, dynamic> j) => SalesReturnModel(
    id: (j['id'] ?? '').toString(),
    returnNumber: (j['returnNumber'] ?? '').toString(),
    invoiceNumber: (j['invoiceNumber'] ?? '').toString(),
    orderId: j['orderId']?.toString(),
    productId: j['productId']?.toString(),
    sku: (j['sku'] ?? '').toString(),
    itemName: (j['itemName'] ?? '').toString(),
    customerId: j['customerId']?.toString(),
    customerName: (j['customerName'] ?? '').toString(),
    disposition: (j['disposition'] ?? 'restock').toString(),
    refundMode: (j['refundMode'] ?? 'upi').toString(),
    refundAmount: (j['refundAmount'] as num?)?.toDouble() ?? 0,
    reason: (j['reason'] ?? '').toString(),
    returnedByName: (j['returnedByName'] ?? '').toString(),
    returnedAt:
        DateTime.tryParse((j['returnedAt'] ?? '').toString()) ?? DateTime.now(),
  );
}

class CustomInvoiceModel {
  const CustomInvoiceModel({
    required this.id,
    required this.invoiceNumber,
    required this.docType,
    this.sourceId = '',
    required this.customerOrPartyName,
    this.partyPhone = '',
    this.partyGstin = '',
    this.partyAddress = '',
    this.payload = const {},
    this.total = 0,
    this.paid = 0,
    this.due = 0,
    this.createdByName = '',
    required this.createdAt,
  });

  final String id;
  final String invoiceNumber;
  final String docType;
  final String sourceId;
  final String customerOrPartyName;
  final String partyPhone;
  final String partyGstin;
  final String partyAddress;
  final Map<String, dynamic> payload;
  final double total;
  final double paid;
  final double due;
  final String createdByName;
  final DateTime createdAt;

  factory CustomInvoiceModel.fromJson(Map<String, dynamic> j) =>
      CustomInvoiceModel(
        id: (j['id'] ?? '').toString(),
        invoiceNumber: (j['invoiceNumber'] ?? '').toString(),
        docType: (j['docType'] ?? 'billing').toString(),
        sourceId: (j['sourceId'] ?? '').toString(),
        customerOrPartyName: (j['customerOrPartyName'] ?? '').toString(),
        partyPhone: (j['partyPhone'] ?? '').toString(),
        partyGstin: (j['partyGstin'] ?? '').toString(),
        partyAddress: (j['partyAddress'] ?? '').toString(),
        payload: j['payload'] is Map
            ? Map<String, dynamic>.from(j['payload'] as Map)
            : const {},
        total: (j['total'] as num?)?.toDouble() ?? 0,
        paid: (j['paid'] as num?)?.toDouble() ?? 0,
        due: (j['due'] as num?)?.toDouble() ?? 0,
        createdByName: (j['createdByName'] ?? '').toString(),
        createdAt:
            DateTime.tryParse((j['createdAt'] ?? '').toString()) ??
            DateTime.now(),
      );
}

class ErpStockRowModel {
  const ErpStockRowModel({
    required this.id,
    required this.sku,
    required this.name,
    required this.metal,
    required this.purity,
    this.itemName = '',
    this.designName = '',
    this.brandName = '',
    this.categoryName = '',
    this.floorName = '',
    this.stockStatus = 'available',
    this.reservedForCustomerId,
    this.reservedForCustomerName = '',
    this.batchNumber = '',
    this.createdByName = '',
    this.grossWeightGrams = 0,
    this.tare1Grams = 0,
    this.tare2Grams = 0,
    this.stoneCount = 0,
    this.stoneWeightGrams = 0,
    this.stoneValue = 0,
    this.netWeightGrams = 0,
    this.wastagePercent = 0,
    this.makingChargeKind = '',
    this.makingChargeValue = 0,
    this.price = 0,
    this.mrp = 0,
    this.hsnCode = '',
    this.huid = '',
    this.sourceOrderKind = 'normal',
    this.kaarigarName = '',
    this.onHand = 0,
    this.isPublished = false,
    this.backendVersion,
    this.imageMediaId,
    required this.createdAt,
  });

  final String id;
  final String sku;
  final String name;
  final String metal;
  final String purity;
  final String itemName;
  final String designName;
  final String brandName;
  final String categoryName;
  final String floorName;
  final String stockStatus;
  final String? reservedForCustomerId;
  final String reservedForCustomerName;
  final String batchNumber;
  final String createdByName;
  final double grossWeightGrams;
  final double tare1Grams;
  final double tare2Grams;
  final int stoneCount;
  final double stoneWeightGrams;
  final double stoneValue;
  final double netWeightGrams;
  final double wastagePercent;
  final String makingChargeKind;
  final double makingChargeValue;
  final double price;
  final double mrp;
  final String hsnCode;
  final String huid;
  final String sourceOrderKind;
  final String kaarigarName;
  final int onHand;
  final bool isPublished;
  final int? backendVersion;
  final String? imageMediaId;
  final DateTime createdAt;

  factory ErpStockRowModel.fromJson(Map<String, dynamic> j) => ErpStockRowModel(
    id: (j['id'] ?? '').toString(),
    sku: (j['sku'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    metal: (j['metal'] ?? '').toString(),
    purity: (j['purity'] ?? '').toString(),
    itemName: (j['itemName'] ?? '').toString(),
    designName: (j['designName'] ?? '').toString(),
    brandName: (j['brandName'] ?? '').toString(),
    categoryName: (j['categoryName'] ?? '').toString(),
    floorName: (j['floorName'] ?? '').toString(),
    stockStatus: (j['stockStatus'] ?? 'available').toString(),
    reservedForCustomerId: j['reservedForCustomerId']?.toString(),
    reservedForCustomerName: (j['reservedForCustomerName'] ?? '').toString(),
    batchNumber: (j['batchNumber'] ?? '').toString(),
    createdByName: (j['createdByName'] ?? '').toString(),
    grossWeightGrams: (j['grossWeightGrams'] as num?)?.toDouble() ?? 0,
    tare1Grams: (j['tare1Grams'] as num?)?.toDouble() ?? 0,
    tare2Grams: (j['tare2Grams'] as num?)?.toDouble() ?? 0,
    stoneCount: (j['stoneCount'] as num?)?.toInt() ?? 0,
    stoneWeightGrams: (j['stoneWeightGrams'] as num?)?.toDouble() ?? 0,
    stoneValue: (j['stoneValue'] as num?)?.toDouble() ?? 0,
    netWeightGrams: (j['netWeightGrams'] as num?)?.toDouble() ?? 0,
    wastagePercent: (j['wastagePercent'] as num?)?.toDouble() ?? 0,
    makingChargeKind: (j['makingChargeKind'] ?? '').toString(),
    makingChargeValue: (j['makingChargeValue'] as num?)?.toDouble() ?? 0,
    price: (j['price'] as num?)?.toDouble() ?? 0,
    mrp: (j['mrp'] as num?)?.toDouble() ?? 0,
    hsnCode: (j['hsnCode'] ?? '').toString(),
    huid: (j['huid'] ?? '').toString(),
    sourceOrderKind: (j['sourceOrderKind'] ?? 'normal').toString(),
    kaarigarName: (j['kaarigarName'] ?? '').toString(),
    onHand: (j['onHand'] as num?)?.toInt() ?? 0,
    isPublished: j['isPublished'] == true,
    backendVersion: (j['version'] as num?)?.toInt(),
    imageMediaId: j['imageMediaId']?.toString(),
    createdAt:
        DateTime.tryParse((j['createdAt'] ?? '').toString()) ?? DateTime.now(),
  );

  ErpStockRowModel copyWith({
    String? stockStatus,
    int? onHand,
    bool? isPublished,
    int? backendVersion,
    String? imageMediaId,
  }) => ErpStockRowModel(
    id: id,
    sku: sku,
    name: name,
    metal: metal,
    purity: purity,
    itemName: itemName,
    designName: designName,
    brandName: brandName,
    categoryName: categoryName,
    floorName: floorName,
    stockStatus: stockStatus ?? this.stockStatus,
    reservedForCustomerId: reservedForCustomerId,
    reservedForCustomerName: reservedForCustomerName,
    batchNumber: batchNumber,
    createdByName: createdByName,
    grossWeightGrams: grossWeightGrams,
    tare1Grams: tare1Grams,
    tare2Grams: tare2Grams,
    stoneCount: stoneCount,
    stoneWeightGrams: stoneWeightGrams,
    stoneValue: stoneValue,
    netWeightGrams: netWeightGrams,
    wastagePercent: wastagePercent,
    makingChargeKind: makingChargeKind,
    makingChargeValue: makingChargeValue,
    price: price,
    mrp: mrp,
    hsnCode: hsnCode,
    huid: huid,
    sourceOrderKind: sourceOrderKind,
    kaarigarName: kaarigarName,
    onHand: onHand ?? this.onHand,
    isPublished: isPublished ?? this.isPublished,
    backendVersion: backendVersion ?? this.backendVersion,
    imageMediaId: imageMediaId ?? this.imageMediaId,
    createdAt: createdAt,
  );
}

// ============================================================================
// Transport Stock / Shipment Tracking Model
// ============================================================================

enum TransportStockStatus {
  reserved('Reserved', Icons.inventory_outlined, Color(0xFF6B7280)),
  packed('Packed', Icons.inventory_2_outlined, Color(0xFF7C3AED)),
  shipped('Shipped', Icons.local_shipping_outlined, Color(0xFF3B82F6)),
  outForDelivery('Out for Delivery', Icons.moving_outlined, Color(0xFFF59E0B)),
  delivered('Delivered', Icons.done_all, Color(0xFF10B981)),
  returned('Returned', Icons.undo, Color(0xFFEF4444));

  const TransportStockStatus(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

class TransportStockModel {
  const TransportStockModel({
    required this.id,
    required this.transportNumber,
    this.customerOrderId,
    this.customerOrderNumber,
    this.workshopOrderId,
    this.workshopOrderNumber,
    required this.customerName,
    required this.customerPhone,
    required this.customerAddress,
    this.assignedDriverName,
    this.assignedDriverPhone,
    this.vehicleNumber,
    this.transporterName,
    this.status = TransportStockStatus.reserved,
    this.packedAt,
    this.shippedAt,
    this.outForDeliveryAt,
    this.deliveredAt,
    this.returnedAt,
    this.trackingNumber,
    this.ewayBillNumber,
    this.items = const [],
    this.totalWeightGrams = 0,
    this.totalValue = 0,
    this.notes,
    required this.createdAt,
    this.updatedAt,
    this.createdByName,
  });

  final String id;
  final String transportNumber;
  final String? customerOrderId;
  final String? customerOrderNumber;
  final String? workshopOrderId;
  final String? workshopOrderNumber;
  final String customerName;
  final String customerPhone;
  final String customerAddress;
  final String? assignedDriverName;
  final String? assignedDriverPhone;
  final String? vehicleNumber;
  final String? transporterName;
  final TransportStockStatus status;
  final DateTime? packedAt;
  final DateTime? shippedAt;
  final DateTime? outForDeliveryAt;
  final DateTime? deliveredAt;
  final DateTime? returnedAt;
  final String? trackingNumber;
  final String? ewayBillNumber;
  final List<TransportStockItem> items;
  final double totalWeightGrams;
  final double totalValue;
  final String? notes;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? createdByName;

  factory TransportStockModel.fromJson(
    Map<String, dynamic> j,
  ) => TransportStockModel(
    id: (j['id'] ?? '').toString(),
    transportNumber: (j['transportNumber'] ?? '').toString(),
    customerOrderId: j['customerOrderId']?.toString(),
    customerOrderNumber: j['customerOrderNumber']?.toString(),
    workshopOrderId: j['workshopOrderId']?.toString(),
    workshopOrderNumber: j['workshopOrderNumber']?.toString(),
    customerName: (j['customerName'] ?? '').toString(),
    customerPhone: (j['customerPhone'] ?? '').toString(),
    customerAddress: (j['customerAddress'] ?? '').toString(),
    assignedDriverName: j['assignedDriverName']?.toString(),
    assignedDriverPhone: j['assignedDriverPhone']?.toString(),
    vehicleNumber: j['vehicleNumber']?.toString(),
    transporterName: j['transporterName']?.toString(),
    status: TransportStockStatus.values.firstWhere(
      (e) => e.name == (j['status']?.toString() ?? 'reserved'),
      orElse: () => TransportStockStatus.reserved,
    ),
    packedAt: DateTime.tryParse((j['packedAt'] ?? '').toString()),
    shippedAt: DateTime.tryParse((j['shippedAt'] ?? '').toString()),
    outForDeliveryAt: DateTime.tryParse(
      (j['outForDeliveryAt'] ?? '').toString(),
    ),
    deliveredAt: DateTime.tryParse((j['deliveredAt'] ?? '').toString()),
    returnedAt: DateTime.tryParse((j['returnedAt'] ?? '').toString()),
    trackingNumber: j['trackingNumber']?.toString(),
    ewayBillNumber: j['ewayBillNumber']?.toString(),
    items: (j['items'] as List? ?? const [])
        .map(
          (e) =>
              TransportStockItem.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
    totalWeightGrams: (j['totalWeightGrams'] as num?)?.toDouble() ?? 0,
    totalValue: (j['totalValue'] as num?)?.toDouble() ?? 0,
    notes: j['notes']?.toString(),
    createdAt:
        DateTime.tryParse((j['createdAt'] ?? '').toString()) ?? DateTime.now(),
    updatedAt: DateTime.tryParse((j['updatedAt'] ?? '').toString()),
    createdByName: j['createdByName']?.toString(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'transportNumber': transportNumber,
    'customerOrderId': customerOrderId,
    'customerOrderNumber': customerOrderNumber,
    'workshopOrderId': workshopOrderId,
    'workshopOrderNumber': workshopOrderNumber,
    'customerName': customerName,
    'customerPhone': customerPhone,
    'customerAddress': customerAddress,
    'assignedDriverName': assignedDriverName,
    'assignedDriverPhone': assignedDriverPhone,
    'vehicleNumber': vehicleNumber,
    'transporterName': transporterName,
    'status': status.name,
    'packedAt': packedAt?.toIso8601String(),
    'shippedAt': shippedAt?.toIso8601String(),
    'outForDeliveryAt': outForDeliveryAt?.toIso8601String(),
    'deliveredAt': deliveredAt?.toIso8601String(),
    'returnedAt': returnedAt?.toIso8601String(),
    'trackingNumber': trackingNumber,
    'ewayBillNumber': ewayBillNumber,
    'items': items.map((e) => e.toJson()).toList(),
    'totalWeightGrams': totalWeightGrams,
    'totalValue': totalValue,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
    'createdByName': createdByName,
  };
}

class TransportStockItem {
  const TransportStockItem({
    required this.id,
    this.productId,
    required this.name,
    required this.quantity,
    required this.weightGrams,
    required this.value,
    this.images = const [],
    this.huid,
    this.grossWeightGrams,
    this.netWeightGrams,
    this.purity,
    this.metal,
    this.category,
  });

  final String id;
  final String? productId;
  final String name;
  final int quantity;
  final double weightGrams;
  final double value;
  final List<String> images;
  final String? huid;
  final double? grossWeightGrams;
  final double? netWeightGrams;
  final String? purity;
  final String? metal;
  final String? category;

  factory TransportStockItem.fromJson(Map<String, dynamic> j) =>
      TransportStockItem(
        id: (j['id'] ?? '').toString(),
        productId: j['productId']?.toString(),
        name: (j['name'] ?? '').toString(),
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
        weightGrams: (j['weightGrams'] as num?)?.toDouble() ?? 0,
        value: (j['value'] as num?)?.toDouble() ?? 0,
        images: (j['images'] as List? ?? const []).cast<String>(),
        huid: j['huid']?.toString(),
        grossWeightGrams: (j['grossWeightGrams'] as num?)?.toDouble(),
        netWeightGrams: (j['netWeightGrams'] as num?)?.toDouble(),
        purity: j['purity']?.toString(),
        metal: j['metal']?.toString(),
        category: j['category']?.toString(),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'productId': productId,
    'name': name,
    'quantity': quantity,
    'weightGrams': weightGrams,
    'value': value,
    'images': images,
    'huid': huid,
    'grossWeightGrams': grossWeightGrams,
    'netWeightGrams': netWeightGrams,
    'purity': purity,
    'metal': metal,
    'category': category,
  };
}

// ============================================================================
// Custom Order Model (Customer-created custom orders)
// ============================================================================

enum CustomOrderStatus {
  draft('Draft', Icons.edit_outlined, Color(0xFF6B7280)),
  submitted('Submitted', Icons.send_outlined, Color(0xFF3B82F6)),
  underReview('Under Review', Icons.search_outlined, Color(0xFFF59E0B)),
  approved('Approved', Icons.check_circle_outline, Color(0xFF10B981)),
  rejected('Rejected', Icons.cancel_outlined, Color(0xFFEF4444)),
  convertedToShopOrder('Converted', Icons.swap_horiz, Color(0xFF7C3AED));

  const CustomOrderStatus(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;

  /// snake_case as the API writes and validates it
  /// (draft/submitted/under_review/approved/rejected/converted_to_shop_order).
  /// Sending `underReview` was rejected outright, and reading `under_review`
  /// fell through to Draft — so a converted order looked untouched.
  String get wireName =>
      name.replaceAllMapped(RegExp(r'[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

  static CustomOrderStatus parse(Object? raw) {
    final s = (raw ?? 'draft').toString().trim();
    for (final v in CustomOrderStatus.values) {
      if (v.name == s || v.wireName == s) return v;
    }
    return CustomOrderStatus.draft;
  }
}

class CustomOrderModel {
  const CustomOrderModel({
    required this.id,
    required this.customOrderNumber,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.items,
    this.status = CustomOrderStatus.draft,
    this.reviewNotes,
    this.estimatedTotal,
    this.expectedDeliveryDate,
    this.revisedDeliveryDate,
    this.reviewedBy,
    this.reviewedAt,
    this.createdAt,
    this.updatedAt,
    this.assignedShopOrderId,
    this.assignedShopOrderNumber,
    this.erpOrderNumber = '',
  });

  final String id;
  final String customOrderNumber;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final List<CustomOrderItem> items;
  final CustomOrderStatus status;
  final String? reviewNotes;
  final double? estimatedTotal;
  final DateTime? expectedDeliveryDate;
  final DateTime? revisedDeliveryDate;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? assignedShopOrderId;
  final String? assignedShopOrderNumber;
  final String erpOrderNumber;

  DateTime? get effectiveDeliveryDate =>
      revisedDeliveryDate ?? expectedDeliveryDate;

  bool get isConverted =>
      status == CustomOrderStatus.convertedToShopOrder ||
      (assignedShopOrderId ?? '').trim().isNotEmpty;

  factory CustomOrderModel.fromJson(Map<String, dynamic> j) => CustomOrderModel(
    id: (j['id'] ?? '').toString(),
    customOrderNumber: (j['customOrderNumber'] ?? '').toString(),
    customerId: (j['customerId'] ?? '').toString(),
    customerName: (j['customerName'] ?? '').toString(),
    customerPhone: (j['customerPhone'] ?? '').toString(),
    items: (j['items'] as List? ?? const [])
        .map(
          (e) => CustomOrderItem.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
    status: CustomOrderStatus.parse(j['status']),
    reviewNotes: j['reviewNotes']?.toString(),
    estimatedTotal: (j['estimatedTotal'] as num?)?.toDouble(),
    expectedDeliveryDate: DateTime.tryParse(
      (j['expectedDeliveryDate'] ?? '').toString(),
    ),
    revisedDeliveryDate: DateTime.tryParse(
      (j['revisedDeliveryDate'] ?? '').toString(),
    ),
    reviewedBy: j['reviewedBy']?.toString(),
    reviewedAt: DateTime.tryParse((j['reviewedAt'] ?? '').toString()),
    createdAt: DateTime.tryParse((j['createdAt'] ?? '').toString()),
    updatedAt: DateTime.tryParse((j['updatedAt'] ?? '').toString()),
    assignedShopOrderId: j['assignedShopOrderId']?.toString(),
    assignedShopOrderNumber: j['assignedShopOrderNumber']?.toString(),
    erpOrderNumber: (j['erpOrderNumber'] ?? '').toString(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'customOrderNumber': customOrderNumber,
    'customerId': customerId,
    'customerName': customerName,
    'customerPhone': customerPhone,
    'items': items.map((e) => e.toJson()).toList(),
    'status': status.name,
    'reviewNotes': reviewNotes,
    'estimatedTotal': estimatedTotal,
    'expectedDeliveryDate': expectedDeliveryDate?.toIso8601String(),
    'revisedDeliveryDate': revisedDeliveryDate?.toIso8601String(),
    'reviewedBy': reviewedBy,
    'reviewedAt': reviewedAt?.toIso8601String(),
    'createdAt': createdAt?.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
    'assignedShopOrderId': assignedShopOrderId,
    if (assignedShopOrderNumber != null)
      'assignedShopOrderNumber': assignedShopOrderNumber,
  };
}

class DeliveryDueAlertModel {
  const DeliveryDueAlertModel({
    required this.id,
    required this.kind,
    required this.orderId,
    required this.orderNumber,
    required this.partyName,
    required this.dueDate,
    required this.daysUntilDue,
    required this.severity,
    required this.title,
    required this.body,
    required this.route,
  });

  final String id;
  final String kind;
  final String orderId;
  final String orderNumber;
  final String partyName;
  final DateTime dueDate;
  final int daysUntilDue;
  final String severity;
  final String title;
  final String body;
  final String route;

  factory DeliveryDueAlertModel.fromJson(Map<String, dynamic> j) =>
      DeliveryDueAlertModel(
        id: (j['id'] ?? '').toString(),
        kind: (j['kind'] ?? 'workshop').toString(),
        orderId: (j['orderId'] ?? '').toString(),
        orderNumber: (j['orderNumber'] ?? '').toString(),
        partyName: (j['partyName'] ?? '').toString(),
        dueDate:
            DateTime.tryParse((j['dueDate'] ?? '').toString()) ??
            DateTime.now(),
        daysUntilDue: (j['daysUntilDue'] as num?)?.toInt() ?? 0,
        severity: (j['severity'] ?? 'due_soon').toString(),
        title: (j['title'] ?? '').toString(),
        body: (j['body'] ?? '').toString(),
        route: (j['route'] ?? '/owner/workshop').toString(),
      );
}

class CustomOrderItem {
  const CustomOrderItem({
    required this.id,
    required this.itemName,
    this.category,
    this.metal,
    this.purity,
    this.designReference,
    this.designImages = const [],
    this.designVideos = const [],
    this.grossWeightGrams,
    this.grossWeightMinGrams,
    this.grossWeightMaxGrams,
    this.netWeightGrams,
    this.netWeightMinGrams,
    this.netWeightMaxGrams,
    this.stoneDetails,
    this.stoneWeightGrams,
    this.stoneCount,
    this.makingChargeType,
    this.makingChargeValue,
    this.estimatedPrice,
    this.quantity = 1,
    this.notes,
  });

  final String id;
  final String itemName;
  final String? category;
  final String? metal;
  final String? purity;
  final String? designReference;
  final List<String> designImages;
  final List<String> designVideos;
  final double? grossWeightGrams;
  final double? grossWeightMinGrams;
  final double? grossWeightMaxGrams;
  final double? netWeightGrams;
  final double? netWeightMinGrams;
  final double? netWeightMaxGrams;
  final String? stoneDetails;
  final double? stoneWeightGrams;
  final int? stoneCount;
  final String? makingChargeType;
  final double? makingChargeValue;
  final double? estimatedPrice;
  final int quantity;
  final String? notes;

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  static String? formatWeightRange({
    double? min,
    double? max,
    double? single,
  }) {
    if (min != null && max != null) {
      if ((min - max).abs() < 0.001) return '${_fmtNum(min)} g';
      return '${_fmtNum(min)}–${_fmtNum(max)} g';
    }
    if (min != null) return '${_fmtNum(min)}+ g';
    if (max != null) return 'Up to ${_fmtNum(max)} g';
    if (single != null && single > 0) return '${_fmtNum(single)} g';
    return null;
  }

  String? get grossWeightRangeLabel => formatWeightRange(
    min: grossWeightMinGrams,
    max: grossWeightMaxGrams,
    single: grossWeightGrams,
  );

  String? get netWeightRangeLabel => formatWeightRange(
    min: netWeightMinGrams,
    max: netWeightMaxGrams,
    single: netWeightGrams,
  );

  /// Reads a media list from either shape the wire uses: the app's own
  /// `designImages` array, or the backend's `designImagesJson` JSON *string*.
  /// Reading only the array meant every attachment silently vanished on load.
  static List<String> _mediaList(Object? raw) {
    if (raw is List) {
      return raw
          .map((e) => e?.toString() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .map((e) => e?.toString() ?? '')
              .where((e) => e.isNotEmpty)
              .toList();
        }
      } catch (_) {
        // Not JSON — a single bare URL/path is still worth keeping.
      }
      return [raw];
    }
    return const [];
  }

  factory CustomOrderItem.fromJson(Map<String, dynamic> j) => CustomOrderItem(
    id: (j['id'] ?? '').toString(),
    itemName: (j['itemName'] ?? '').toString(),
    category: j['category']?.toString(),
    metal: j['metal']?.toString(),
    purity: j['purity']?.toString(),
    designReference: j['designReference']?.toString(),
    designImages: _mediaList(j['designImages'] ?? j['designImagesJson']),
    designVideos: _mediaList(j['designVideos'] ?? j['designVideosJson']),
    grossWeightGrams: (j['grossWeightGrams'] as num?)?.toDouble(),
    grossWeightMinGrams: (j['grossWeightMinGrams'] as num?)?.toDouble(),
    grossWeightMaxGrams: (j['grossWeightMaxGrams'] as num?)?.toDouble(),
    netWeightGrams: (j['netWeightGrams'] as num?)?.toDouble(),
    netWeightMinGrams: (j['netWeightMinGrams'] as num?)?.toDouble(),
    netWeightMaxGrams: (j['netWeightMaxGrams'] as num?)?.toDouble(),
    stoneDetails: j['stoneDetails']?.toString(),
    stoneWeightGrams: (j['stoneWeightGrams'] as num?)?.toDouble(),
    stoneCount: (j['stoneCount'] as num?)?.toInt(),
    makingChargeType: j['makingChargeType']?.toString(),
    makingChargeValue:
        (j['makingChargeValue'] as num?)?.toDouble() ??
        (j['makingCharges'] as num?)?.toDouble(),
    estimatedPrice:
        (j['estimatedPrice'] as num?)?.toDouble() ??
        (j['estimatedTotal'] as num?)?.toDouble(),
    quantity: (j['quantity'] as num?)?.toInt() ?? 1,
    notes: j['notes']?.toString(),
  );

  /// Backend stores one `making_charges` number. `percent` needs a metal value
  /// we don't carry on the wire, so it stays null and the ERP prices it.
  double? get _makingChargesWire {
    final v = makingChargeValue;
    if (v == null) return null;
    if (makingChargeType == 'per_gram') {
      return (netWeightGrams ?? grossWeightGrams ?? 0) * v;
    }
    if (makingChargeType == 'percent') return null;
    return v;
  }

  /// Emits **both** spellings. The backend reads `designImagesJson` /
  /// `designVideosJson` / `estimatedTotal` / `makingCharges` and ignores the
  /// unknown members; local round-trips keep reading the app-side names.
  Map<String, dynamic> toJson() => {
    'id': id,
    'itemName': itemName,
    'category': category,
    'metal': metal,
    'purity': purity,
    'designReference': designReference,
    'designImages': designImages,
    'designVideos': designVideos,
    'designImagesJson': jsonEncode(designImages),
    'designVideosJson': jsonEncode(designVideos),
    'grossWeightGrams':
        grossWeightGrams ?? grossWeightMaxGrams ?? grossWeightMinGrams,
    'grossWeightMinGrams': grossWeightMinGrams,
    'grossWeightMaxGrams': grossWeightMaxGrams,
    'netWeightGrams': netWeightGrams ?? netWeightMaxGrams ?? netWeightMinGrams,
    'netWeightMinGrams': netWeightMinGrams,
    'netWeightMaxGrams': netWeightMaxGrams,
    'stoneDetails': stoneDetails,
    'stoneWeightGrams': stoneWeightGrams,
    'stoneCount': stoneCount,
    'makingChargeType': makingChargeType,
    'makingChargeValue': makingChargeValue,
    'makingCharges': _makingChargesWire,
    'estimatedPrice': estimatedPrice,
    'estimatedTotal': estimatedPrice,
    'quantity': quantity,
    'notes': notes,
  };

  CustomOrderItem copyWith({
    String? id,
    String? itemName,
    String? category,
    bool clearCategory = false,
    String? metal,
    bool clearMetal = false,
    String? purity,
    bool clearPurity = false,
    String? designReference,
    bool clearDesignReference = false,
    List<String>? designImages,
    List<String>? designVideos,
    double? grossWeightGrams,
    double? grossWeightMinGrams,
    bool clearGrossMin = false,
    double? grossWeightMaxGrams,
    bool clearGrossMax = false,
    double? netWeightGrams,
    double? netWeightMinGrams,
    bool clearNetMin = false,
    double? netWeightMaxGrams,
    bool clearNetMax = false,
    String? stoneDetails,
    bool clearStoneDetails = false,
    double? stoneWeightGrams,
    bool clearStoneWeight = false,
    int? stoneCount,
    bool clearStoneCount = false,
    String? makingChargeType,
    double? makingChargeValue,
    double? estimatedPrice,
    bool clearEstimatedPrice = false,
    int? quantity,
    String? notes,
    bool clearNotes = false,
  }) => CustomOrderItem(
    id: id ?? this.id,
    itemName: itemName ?? this.itemName,
    category: clearCategory ? null : (category ?? this.category),
    metal: clearMetal ? null : (metal ?? this.metal),
    purity: clearPurity ? null : (purity ?? this.purity),
    designReference:
        clearDesignReference ? null : (designReference ?? this.designReference),
    designImages: designImages ?? this.designImages,
    designVideos: designVideos ?? this.designVideos,
    grossWeightGrams: grossWeightGrams ?? this.grossWeightGrams,
    grossWeightMinGrams:
        clearGrossMin ? null : (grossWeightMinGrams ?? this.grossWeightMinGrams),
    grossWeightMaxGrams:
        clearGrossMax ? null : (grossWeightMaxGrams ?? this.grossWeightMaxGrams),
    netWeightGrams: netWeightGrams ?? this.netWeightGrams,
    netWeightMinGrams:
        clearNetMin ? null : (netWeightMinGrams ?? this.netWeightMinGrams),
    netWeightMaxGrams:
        clearNetMax ? null : (netWeightMaxGrams ?? this.netWeightMaxGrams),
    stoneDetails:
        clearStoneDetails ? null : (stoneDetails ?? this.stoneDetails),
    stoneWeightGrams:
        clearStoneWeight ? null : (stoneWeightGrams ?? this.stoneWeightGrams),
    stoneCount: clearStoneCount ? null : (stoneCount ?? this.stoneCount),
    makingChargeType: makingChargeType ?? this.makingChargeType,
    makingChargeValue: makingChargeValue ?? this.makingChargeValue,
    estimatedPrice:
        clearEstimatedPrice ? null : (estimatedPrice ?? this.estimatedPrice),
    quantity: quantity ?? this.quantity,
    notes: clearNotes ? null : (notes ?? this.notes),
  );
}

// ============================================================================
// Enhanced Workshop Order Status Enum
// ============================================================================

enum WorkshopOrderStatus {
  draft('Draft', Icons.description_outlined, Color(0xFF6B7280)),
  issued('Issued', Icons.assignment_outlined, Color(0xFF3B82F6)),
  inProgress('In Progress', Icons.build_outlined, Color(0xFFF59E0B)),
  partiallyDelivered(
    'Partially Delivered',
    Icons.inventory_outlined,
    Color(0xFF7C3AED),
  ),
  redesigning('Redesigning', Icons.autorenew_outlined, Color(0xFF8B5CF6)),
  delivered('Delivered', Icons.done_all, Color(0xFF10B981)),
  cancelled('Cancelled', Icons.cancel_outlined, Color(0xFFEF4444)),
  closed('Closed', Icons.archive_outlined, Color(0xFF9CA3AF));

  const WorkshopOrderStatus(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;

  static WorkshopOrderStatus fromName(String? name) {
    final normalized = (name ?? '').toLowerCase().replaceAll('_', '');
    if (normalized == 'consumed' || normalized == 'fullydelivered') {
      return WorkshopOrderStatus.delivered;
    }
    if (normalized == 'settled' || normalized == 'closed') {
      return WorkshopOrderStatus.closed;
    }
    if (normalized == 'redesigning' || normalized == 'rework') {
      return WorkshopOrderStatus.redesigning;
    }
    for (final status in WorkshopOrderStatus.values) {
      if (status.name.toLowerCase() == normalized) return status;
    }
    return WorkshopOrderStatus.draft;
  }

  String get backendName => switch (this) {
    WorkshopOrderStatus.draft => 'draft',
    WorkshopOrderStatus.issued => 'issued',
    WorkshopOrderStatus.inProgress => 'in_progress',
    WorkshopOrderStatus.partiallyDelivered => 'partially_delivered',
    WorkshopOrderStatus.redesigning => 'redesigning',
    WorkshopOrderStatus.delivered => 'delivered',
    WorkshopOrderStatus.cancelled => 'cancelled',
    WorkshopOrderStatus.closed => 'closed',
  };
}
