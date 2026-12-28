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
