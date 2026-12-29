import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

const Color merchantAccent = Color(0xFFD97706);

enum MerchantPartyType {
  customer,
  supplier;

  String get id => switch (this) {
        MerchantPartyType.customer => 'customer',
        MerchantPartyType.supplier => 'supplier',
      };

  String get label => switch (this) {
        MerchantPartyType.customer => 'عميل (لنا عنده)',
        MerchantPartyType.supplier => 'مورد (علينا له)',
      };

  String get shortLabel => switch (this) {
        MerchantPartyType.customer => 'عميل',
        MerchantPartyType.supplier => 'مورد',
      };

  static MerchantPartyType fromId(String? raw) => switch (raw) {
        'supplier' => MerchantPartyType.supplier,
        _ => MerchantPartyType.customer,
      };
}

enum MerchantInvoiceType {
  sale,
  purchase;

  String get id => switch (this) {
        MerchantInvoiceType.sale => 'sale',
        MerchantInvoiceType.purchase => 'purchase',
      };

  String get label => switch (this) {
        MerchantInvoiceType.sale => 'فاتورة بيع',
        MerchantInvoiceType.purchase => 'فاتورة شراء / توريد',
      };

  static MerchantInvoiceType fromId(String? raw) => switch (raw) {
        'purchase' => MerchantInvoiceType.purchase,
        _ => MerchantInvoiceType.sale,
      };
}

enum MerchantPaymentType {
  cash,
  credit;

  String get id => switch (this) {
        MerchantPaymentType.cash => 'cash',
        MerchantPaymentType.credit => 'credit',
      };

  String get label => switch (this) {
        MerchantPaymentType.cash => 'نقدي',
        MerchantPaymentType.credit => 'آجل / دين',
      };

  static MerchantPaymentType fromId(String? raw) => switch (raw) {
        'credit' => MerchantPaymentType.credit,
        _ => MerchantPaymentType.cash,
      };
}

class MerchantProduct {
  final String id;
  final String name;
  final String category;
  final String unit;
  final String barcode;
  final double costPrice;
  final double sellPrice;
  final double wholesalePrice;
  final int stockQty;
  final int minStockAlert;
  final String supplierName;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const MerchantProduct({
    required this.id,
    required this.name,
    this.category = 'عام',
    this.unit = 'حبة',
    this.barcode = '',
    this.costPrice = 0,
    this.sellPrice = 0,
    this.wholesalePrice = 0,
    this.stockQty = 0,
    this.minStockAlert = 5,
    this.supplierName = '',
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isOutOfStock => stockQty <= 0;
  bool get isLowStock => stockQty <= minStockAlert;
  double get unitProfit => sellPrice - costPrice;
  double get effectiveWholesalePrice =>
      wholesalePrice > 0 ? wholesalePrice : sellPrice;

  MerchantProduct copyWith({
    String? name,
    String? category,
    String? unit,
    String? barcode,
    double? costPrice,
    double? sellPrice,
    double? wholesalePrice,
    int? stockQty,
    int? minStockAlert,
    String? supplierName,
    String? notes,
    DateTime? updatedAt,
  }) {
    return MerchantProduct(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      unit: unit ?? this.unit,
      barcode: barcode ?? this.barcode,
      costPrice: costPrice ?? this.costPrice,
      sellPrice: sellPrice ?? this.sellPrice,
      wholesalePrice: wholesalePrice ?? this.wholesalePrice,
      stockQty: stockQty ?? this.stockQty,
      minStockAlert: minStockAlert ?? this.minStockAlert,
      supplierName: supplierName ?? this.supplierName,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'unit': unit,
        'barcode': barcode,
        'costPrice': costPrice,
        'sellPrice': sellPrice,
        'wholesalePrice': wholesalePrice,
        'stockQty': stockQty,
        'minStockAlert': minStockAlert,
        'supplierName': supplierName,
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory MerchantProduct.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return MerchantProduct(
      id: json['id'] as String? ?? const Uuid().v4(),
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? 'عام',
      unit: json['unit'] as String? ?? 'حبة',
      barcode: json['barcode'] as String? ?? '',
      costPrice: (json['costPrice'] as num?)?.toDouble() ?? 0,
      sellPrice: (json['sellPrice'] as num?)?.toDouble() ?? 0,
      wholesalePrice: (json['wholesalePrice'] as num?)?.toDouble() ?? 0,
      stockQty: (json['stockQty'] as num?)?.toInt() ?? 0,
      minStockAlert: (json['minStockAlert'] as num?)?.toInt() ?? 5,
      supplierName: json['supplierName'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
    );
  }
}

class MerchantParty {
  final String id;
  final String name;
  final String phone;
  final MerchantPartyType partyType;
  final double balance;
  final DateTime? dueDate;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const MerchantParty({
    required this.id,
    required this.name,
    this.phone = '',
    required this.partyType,
    this.balance = 0,
    this.dueDate,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  int? get dueDaysRemaining {
    if (dueDate == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return target.difference(today).inDays;
  }

  bool get isOverdue {
    final days = dueDaysRemaining;
    return balance > 0 && days != null && days < 0;
  }

  bool isDueSoon([int thresholdDays = 3]) {
    final days = dueDaysRemaining;
    return balance > 0 && days != null && days <= thresholdDays;
  }

  MerchantParty copyWith({
    String? name,
    String? phone,
    MerchantPartyType? partyType,
    double? balance,
    DateTime? dueDate,
    bool clearDueDate = false,
    String? notes,
    DateTime? updatedAt,
  }) {
    return MerchantParty(
      id: id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      partyType: partyType ?? this.partyType,
      balance: balance ?? this.balance,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'partyType': partyType.id,
        'balance': balance,
        'dueDate': dueDate?.toIso8601String(),
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory MerchantParty.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return MerchantParty(
      id: json['id'] as String? ?? const Uuid().v4(),
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      partyType: MerchantPartyType.fromId(json['partyType'] as String?),
      balance: (json['balance'] as num?)?.toDouble() ?? 0,
      dueDate: json['dueDate'] != null
          ? DateTime.tryParse(json['dueDate'] as String)
          : null,
      notes: json['notes'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
    );
  }
}

class MerchantInvoiceLine {
  final String? productId;
  final String productName;
  final int qty;
  final double unitPrice;
  final double costPrice;

  const MerchantInvoiceLine({
    this.productId,
    required this.productName,
    required this.qty,
    required this.unitPrice,
    this.costPrice = 0,
  });

  double get subtotal => qty * unitPrice;
  double get totalCost => qty * costPrice;
  double get profit => subtotal - totalCost;

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'productName': productName,
        'qty': qty,
        'unitPrice': unitPrice,
        'costPrice': costPrice,
      };

  factory MerchantInvoiceLine.fromJson(Map<String, dynamic> json) {
    return MerchantInvoiceLine(
      productId: json['productId'] as String?,
      productName: json['productName'] as String? ?? '',
      qty: (json['qty'] as num?)?.toInt() ?? 1,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
      costPrice: (json['costPrice'] as num?)?.toDouble() ?? 0,
    );
  }
}

class MerchantInvoice {
  final String id;
  final MerchantInvoiceType invoiceType;
  final MerchantPaymentType paymentType;
  final String? partyId;
  final String partyName;
  final List<MerchantInvoiceLine> items;
  final double totalAmount;
  final double totalCost;
  final double paidAmount;
  final double remainingAmount;
  final double profitAmount;
  final String notes;
  final DateTime createdAt;

  const MerchantInvoice({
    required this.id,
    required this.invoiceType,
    required this.paymentType,
    this.partyId,
    this.partyName = '',
    required this.items,
    required this.totalAmount,
    required this.totalCost,
    required this.paidAmount,
    required this.remainingAmount,
    required this.profitAmount,
    this.notes = '',
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'invoiceType': invoiceType.id,
        'paymentType': paymentType.id,
        'partyId': partyId,
        'partyName': partyName,
        'items': items.map((i) => i.toJson()).toList(),
        'totalAmount': totalAmount,
        'totalCost': totalCost,
        'paidAmount': paidAmount,
        'remainingAmount': remainingAmount,
        'profitAmount': profitAmount,
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
      };

  factory MerchantInvoice.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((m) => MerchantInvoiceLine.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    return MerchantInvoice(
      id: json['id'] as String? ?? const Uuid().v4(),
      invoiceType: MerchantInvoiceType.fromId(json['invoiceType'] as String?),
      paymentType: MerchantPaymentType.fromId(json['paymentType'] as String?),
      partyId: json['partyId'] as String?,
      partyName: json['partyName'] as String? ?? '',
      items: rawItems,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0,
      totalCost: (json['totalCost'] as num?)?.toDouble() ?? 0,
      paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0,
      remainingAmount: (json['remainingAmount'] as num?)?.toDouble() ?? 0,
      profitAmount: (json['profitAmount'] as num?)?.toDouble() ?? 0,
      notes: json['notes'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class MerchantExpense {
  final String id;
  final String title;
  final String category;
  final double amount;
  final String notes;
  final DateTime spentAt;
  final DateTime createdAt;

  const MerchantExpense({
    required this.id,
    required this.title,
    this.category = 'عام',
    required this.amount,
    this.notes = '',
    required this.spentAt,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'amount': amount,
        'notes': notes,
        'spentAt': spentAt.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory MerchantExpense.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return MerchantExpense(
      id: json['id'] as String? ?? const Uuid().v4(),
      title: json['title'] as String? ?? '',
      category: json['category'] as String? ?? 'عام',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      notes: json['notes'] as String? ?? '',
      spentAt: DateTime.tryParse(json['spentAt'] as String? ?? '') ?? now,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
    );
  }
}
