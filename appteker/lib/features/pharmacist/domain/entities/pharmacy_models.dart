import 'package:uuid/uuid.dart';

class PharmacyDrugItem {
  final String id;
  final String tradeName;
  final String genericName;
  final String batchNumber;
  final int stockCount;
  final int minStockAlert;
  final DateTime expiryDate;
  final bool requiresPrescription;
  final String supplier;
  final String barcode;

  const PharmacyDrugItem({
    required this.id,
    required this.tradeName,
    required this.genericName,
    required this.batchNumber,
    required this.stockCount,
    required this.minStockAlert,
    required this.expiryDate,
    required this.requiresPrescription,
    required this.supplier,
    this.barcode = '',
  });

  int get daysRemaining {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final exp = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    return exp.difference(today).inDays;
  }

  bool get isExpired => daysRemaining < 0;
  bool get isExpiringSoon => daysRemaining >= 0 && daysRemaining <= 30;
  bool get isLowStock => stockCount <= minStockAlert;

  String get formattedExpiry =>
      '${expiryDate.year}-${expiryDate.month.toString().padLeft(2, '0')}-${expiryDate.day.toString().padLeft(2, '0')}';

  PharmacyDrugItem copyWith({
    String? tradeName,
    String? genericName,
    String? batchNumber,
    int? stockCount,
    int? minStockAlert,
    DateTime? expiryDate,
    bool? requiresPrescription,
    String? supplier,
    String? barcode,
  }) {
    return PharmacyDrugItem(
      id: id,
      tradeName: tradeName ?? this.tradeName,
      genericName: genericName ?? this.genericName,
      batchNumber: batchNumber ?? this.batchNumber,
      stockCount: stockCount ?? this.stockCount,
      minStockAlert: minStockAlert ?? this.minStockAlert,
      expiryDate: expiryDate ?? this.expiryDate,
      requiresPrescription: requiresPrescription ?? this.requiresPrescription,
      supplier: supplier ?? this.supplier,
      barcode: barcode ?? this.barcode,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tradeName': tradeName,
        'genericName': genericName,
        'batchNumber': batchNumber,
        'stockCount': stockCount,
        'minStockAlert': minStockAlert,
        'expiryDate': expiryDate.toIso8601String(),
        'requiresPrescription': requiresPrescription,
        'supplier': supplier,
        'barcode': barcode,
      };

  factory PharmacyDrugItem.fromJson(Map<String, dynamic> json) {
    return PharmacyDrugItem(
      id: json['id'] as String? ?? const Uuid().v4(),
      tradeName: json['tradeName'] as String? ?? '',
      genericName: json['genericName'] as String? ?? '',
      batchNumber: json['batchNumber'] as String? ?? '',
      stockCount: (json['stockCount'] as num?)?.toInt() ?? 0,
      minStockAlert: (json['minStockAlert'] as num?)?.toInt() ?? 5,
      expiryDate: DateTime.tryParse(json['expiryDate'] as String? ?? '') ??
          DateTime.now().add(const Duration(days: 180)),
      requiresPrescription: json['requiresPrescription'] as bool? ?? false,
      supplier: json['supplier'] as String? ?? '',
      barcode: json['barcode'] as String? ?? '',
    );
  }
}

class DispenseRecord {
  final String id;
  final String patientName;
  final String drugName;
  final String dosageInstruction;
  final int durationDays;
  final DateTime dispensedAt;

  const DispenseRecord({
    required this.id,
    required this.patientName,
    required this.drugName,
    required this.dosageInstruction,
    required this.durationDays,
    required this.dispensedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'patientName': patientName,
        'drugName': drugName,
        'dosageInstruction': dosageInstruction,
        'durationDays': durationDays,
        'dispensedAt': dispensedAt.toIso8601String(),
      };

  factory DispenseRecord.fromJson(Map<String, dynamic> json) {
    return DispenseRecord(
      id: json['id'] as String? ?? const Uuid().v4(),
      patientName: json['patientName'] as String? ?? '',
      drugName: json['drugName'] as String? ?? '',
      dosageInstruction: json['dosageInstruction'] as String? ?? '',
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 7,
      dispensedAt: DateTime.tryParse(json['dispensedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

/// Tracks a pharmaceutical distribution rep's stock drop at a pharmacy/client:
/// how much was delivered (+ bonus), sold/dispensed, returned, remaining, and collected.
class RepStockDrop {
  final String id;
  final String pharmacyName;
  final String pharmacyPhone;
  final String drugName;
  final String batchNumber;
  final DateTime? expiryDate;
  final int deliveredQty;
  final int bonusQty;
  final int soldQty;
  final int returnedQty;
  final double unitPrice;
  final double paidAmount;
  final String notes;
  final DateTime droppedAt;
  final DateTime updatedAt;

  const RepStockDrop({
    required this.id,
    required this.pharmacyName,
    this.pharmacyPhone = '',
    required this.drugName,
    this.batchNumber = '',
    this.expiryDate,
    required this.deliveredQty,
    this.bonusQty = 0,
    this.soldQty = 0,
    this.returnedQty = 0,
    this.unitPrice = 0,
    this.paidAmount = 0,
    this.notes = '',
    required this.droppedAt,
    required this.updatedAt,
  });

  int get totalDeliveredWithBonus => deliveredQty + bonusQty;

  int get remainingQty {
    final rem = totalDeliveredWithBonus - soldQty - returnedQty;
    return rem < 0 ? 0 : rem;
  }

  /// Billable sold units (excluding free bonus if desired, capped at deliveredQty,
  /// or full soldQty when deliveredQty == 0).
  int get billableSoldQty =>
      soldQty > deliveredQty ? deliveredQty : soldQty;

  double get totalDeliveredValue => deliveredQty * unitPrice;
  double get soldValue => billableSoldQty * unitPrice;
  double get remainingBalance {
    final diff = soldValue - paidAmount;
    return diff < 0 ? 0 : diff;
  }

  int get sellThroughPercent {
    if (totalDeliveredWithBonus <= 0) return 0;
    final pct = ((soldQty / totalDeliveredWithBonus) * 100).round();
    return pct.clamp(0, 100);
  }

  bool get isSoldOut => remainingQty == 0 && totalDeliveredWithBonus > 0;

  int? get daysToExpiry {
    final exp = expiryDate;
    if (exp == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expDay = DateTime(exp.year, exp.month, exp.day);
    return expDay.difference(today).inDays;
  }

  bool get isExpired => (daysToExpiry ?? 9999) < 0;
  bool isExpiringSoon([int thresholdDays = 30]) {
    final days = daysToExpiry;
    if (days == null) return false;
    return days >= 0 && days <= thresholdDays;
  }

  String get formattedDroppedAt =>
      '${droppedAt.year}-${droppedAt.month.toString().padLeft(2, '0')}-${droppedAt.day.toString().padLeft(2, '0')}';

  String? get formattedExpiry {
    final exp = expiryDate;
    if (exp == null) return null;
    return '${exp.year}-${exp.month.toString().padLeft(2, '0')}-${exp.day.toString().padLeft(2, '0')}';
  }

  RepStockDrop copyWith({
    String? pharmacyName,
    String? pharmacyPhone,
    String? drugName,
    String? batchNumber,
    DateTime? expiryDate,
    bool clearExpiryDate = false,
    int? deliveredQty,
    int? bonusQty,
    int? soldQty,
    int? returnedQty,
    double? unitPrice,
    double? paidAmount,
    String? notes,
    DateTime? droppedAt,
    DateTime? updatedAt,
  }) {
    return RepStockDrop(
      id: id,
      pharmacyName: pharmacyName ?? this.pharmacyName,
      pharmacyPhone: pharmacyPhone ?? this.pharmacyPhone,
      drugName: drugName ?? this.drugName,
      batchNumber: batchNumber ?? this.batchNumber,
      expiryDate: clearExpiryDate ? null : (expiryDate ?? this.expiryDate),
      deliveredQty: deliveredQty ?? this.deliveredQty,
      bonusQty: bonusQty ?? this.bonusQty,
      soldQty: soldQty ?? this.soldQty,
      returnedQty: returnedQty ?? this.returnedQty,
      unitPrice: unitPrice ?? this.unitPrice,
      paidAmount: paidAmount ?? this.paidAmount,
      notes: notes ?? this.notes,
      droppedAt: droppedAt ?? this.droppedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'pharmacyName': pharmacyName,
        'pharmacyPhone': pharmacyPhone,
        'drugName': drugName,
        'batchNumber': batchNumber,
        'expiryDate': expiryDate?.toIso8601String(),
        'deliveredQty': deliveredQty,
        'bonusQty': bonusQty,
        'soldQty': soldQty,
        'returnedQty': returnedQty,
        'unitPrice': unitPrice,
        'paidAmount': paidAmount,
        'notes': notes,
        'droppedAt': droppedAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory RepStockDrop.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return RepStockDrop(
      id: json['id'] as String? ?? const Uuid().v4(),
      pharmacyName: json['pharmacyName'] as String? ?? '',
      pharmacyPhone: json['pharmacyPhone'] as String? ?? '',
      drugName: json['drugName'] as String? ?? '',
      batchNumber: json['batchNumber'] as String? ?? '',
      expiryDate: DateTime.tryParse(json['expiryDate'] as String? ?? ''),
      deliveredQty: (json['deliveredQty'] as num?)?.toInt() ?? 0,
      bonusQty: (json['bonusQty'] as num?)?.toInt() ?? 0,
      soldQty: (json['soldQty'] as num?)?.toInt() ?? 0,
      returnedQty: (json['returnedQty'] as num?)?.toInt() ?? 0,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
      paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0,
      notes: json['notes'] as String? ?? '',
      droppedAt: DateTime.tryParse(json['droppedAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
    );
  }
}
