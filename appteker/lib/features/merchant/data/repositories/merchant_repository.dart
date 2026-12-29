import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'package:aheeapp/data/database/app_database.dart';
import 'package:aheeapp/data/database/database_constants.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';

class MerchantRepository {
  final AppDatabase _appDatabase;

  MerchantRepository(this._appDatabase);

  // --- Products ---

  Future<List<MerchantProduct>> getProducts(String userId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableMerchantProducts,
      where: '${DatabaseConstants.colUserId} = ?',
      whereArgs: [userId],
      orderBy:
          '${DatabaseConstants.colStockQty} ASC, ${DatabaseConstants.colName} ASC',
    );
    return rows.map(_mapToProduct).toList();
  }

  Future<void> upsertProduct(String userId, MerchantProduct item) async {
    final db = await _appDatabase.database;
    await db.insert(
      DatabaseConstants.tableMerchantProducts,
      _productToMap(userId, item),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> adjustProductStock(
    String userId,
    String productId,
    int delta,
  ) async {
    final db = await _appDatabase.database;
    await db.rawUpdate(
      '''
      UPDATE ${DatabaseConstants.tableMerchantProducts}
      SET ${DatabaseConstants.colStockQty} = MAX(0, ${DatabaseConstants.colStockQty} + ?),
          ${DatabaseConstants.colUpdatedAt} = ?
      WHERE ${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?
      ''',
      [delta, DateTime.now().toIso8601String(), productId, userId],
    );
  }

  Future<void> deleteProduct(String userId, String productId) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tableMerchantProducts,
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [productId, userId],
    );
  }

  // --- Parties (Customers & Suppliers) ---

  Future<List<MerchantParty>> getParties(String userId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableMerchantParties,
      where: '${DatabaseConstants.colUserId} = ?',
      whereArgs: [userId],
      orderBy:
          '${DatabaseConstants.colBalance} DESC, ${DatabaseConstants.colName} ASC',
    );
    return rows.map(_mapToParty).toList();
  }

  Future<void> upsertParty(String userId, MerchantParty party) async {
    final db = await _appDatabase.database;
    await db.insert(
      DatabaseConstants.tableMerchantParties,
      _partyToMap(userId, party),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> recordPartyPayment(
    String userId,
    String partyId,
    double amount,
  ) async {
    if (amount <= 0) return;
    final db = await _appDatabase.database;
    await db.rawUpdate(
      '''
      UPDATE ${DatabaseConstants.tableMerchantParties}
      SET ${DatabaseConstants.colBalance} = MAX(0, ${DatabaseConstants.colBalance} - ?),
          ${DatabaseConstants.colUpdatedAt} = ?
      WHERE ${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?
      ''',
      [amount, DateTime.now().toIso8601String(), partyId, userId],
    );
  }

  Future<void> deleteParty(String userId, String partyId) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tableMerchantParties,
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [partyId, userId],
    );
  }

  // --- Invoices ---

  Future<List<MerchantInvoice>> getInvoices(String userId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableMerchantInvoices,
      where: '${DatabaseConstants.colUserId} = ?',
      whereArgs: [userId],
      orderBy: '${DatabaseConstants.colCreatedAt} DESC',
    );
    return rows.map(_mapToInvoice).toList();
  }

  Future<void> upsertInvoiceRaw(String userId, MerchantInvoice invoice) async {
    final db = await _appDatabase.database;
    await db.insert(
      DatabaseConstants.tableMerchantInvoices,
      _invoiceToMap(userId, invoice),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> recordInvoice(
    String userId,
    MerchantInvoice invoice, {
    bool updateStock = true,
    bool updatePartyBalance = true,
  }) async {
    final db = await _appDatabase.database;
    final nowIso = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.insert(
        DatabaseConstants.tableMerchantInvoices,
        _invoiceToMap(userId, invoice),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      if (updateStock) {
        for (final line in invoice.items) {
          final pid = line.productId;
          if (pid == null || pid.isEmpty || line.qty <= 0) continue;
          if (invoice.invoiceType == MerchantInvoiceType.sale) {
            await txn.rawUpdate(
              '''
              UPDATE ${DatabaseConstants.tableMerchantProducts}
              SET ${DatabaseConstants.colStockQty} = MAX(0, ${DatabaseConstants.colStockQty} - ?),
                  ${DatabaseConstants.colUpdatedAt} = ?
              WHERE ${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?
              ''',
              [line.qty, nowIso, pid, userId],
            );
          } else {
            await txn.rawUpdate(
              '''
              UPDATE ${DatabaseConstants.tableMerchantProducts}
              SET ${DatabaseConstants.colStockQty} = ${DatabaseConstants.colStockQty} + ?,
                  ${DatabaseConstants.colUpdatedAt} = ?
              WHERE ${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?
              ''',
              [line.qty, nowIso, pid, userId],
            );
          }
        }
      }

      if (updatePartyBalance &&
          invoice.remainingAmount > 0 &&
          invoice.partyId != null &&
          invoice.partyId!.isNotEmpty) {
        await txn.rawUpdate(
          '''
          UPDATE ${DatabaseConstants.tableMerchantParties}
          SET ${DatabaseConstants.colBalance} = ${DatabaseConstants.colBalance} + ?,
              ${DatabaseConstants.colUpdatedAt} = ?
          WHERE ${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?
          ''',
          [invoice.remainingAmount, nowIso, invoice.partyId, userId],
        );
      }
    });
  }

  Future<void> deleteInvoice(String userId, String invoiceId) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tableMerchantInvoices,
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [invoiceId, userId],
    );
  }

  // --- Expenses ---

  Future<List<MerchantExpense>> getExpenses(String userId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableMerchantExpenses,
      where: '${DatabaseConstants.colUserId} = ?',
      whereArgs: [userId],
      orderBy: '${DatabaseConstants.colSpentAt} DESC',
    );
    return rows.map(_mapToExpense).toList();
  }

  Future<void> upsertExpense(String userId, MerchantExpense expense) async {
    final db = await _appDatabase.database;
    await db.insert(
      DatabaseConstants.tableMerchantExpenses,
      _expenseToMap(userId, expense),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteExpense(String userId, String expenseId) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tableMerchantExpenses,
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [expenseId, userId],
    );
  }

  Future<void> deleteAllForUser(String userId) async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      await txn.delete(
        DatabaseConstants.tableMerchantInvoices,
        where: '${DatabaseConstants.colUserId} = ?',
        whereArgs: [userId],
      );
      await txn.delete(
        DatabaseConstants.tableMerchantExpenses,
        where: '${DatabaseConstants.colUserId} = ?',
        whereArgs: [userId],
      );
      await txn.delete(
        DatabaseConstants.tableMerchantParties,
        where: '${DatabaseConstants.colUserId} = ?',
        whereArgs: [userId],
      );
      await txn.delete(
        DatabaseConstants.tableMerchantProducts,
        where: '${DatabaseConstants.colUserId} = ?',
        whereArgs: [userId],
      );
    });
  }

  // --- Mappers ---

  Map<String, dynamic> _productToMap(String userId, MerchantProduct item) => {
        DatabaseConstants.colId: item.id,
        DatabaseConstants.colUserId: userId,
        DatabaseConstants.colName: item.name,
        DatabaseConstants.colCategory: item.category,
        DatabaseConstants.colUnit: item.unit,
        DatabaseConstants.colBarcode: item.barcode,
        DatabaseConstants.colCostPrice: item.costPrice,
        DatabaseConstants.colSellPrice: item.sellPrice,
        DatabaseConstants.colWholesalePrice: item.wholesalePrice,
        DatabaseConstants.colStockQty: item.stockQty,
        DatabaseConstants.colMinStockAlert: item.minStockAlert,
        DatabaseConstants.colSupplierName: item.supplierName,
        DatabaseConstants.colNotes: item.notes,
        DatabaseConstants.colCreatedAt: item.createdAt.toIso8601String(),
        DatabaseConstants.colUpdatedAt: item.updatedAt.toIso8601String(),
      };

  MerchantProduct _mapToProduct(Map<String, dynamic> row) {
    final now = DateTime.now();
    return MerchantProduct(
      id: row[DatabaseConstants.colId] as String,
      name: row[DatabaseConstants.colName] as String? ?? '',
      category: row[DatabaseConstants.colCategory] as String? ?? 'عام',
      unit: row[DatabaseConstants.colUnit] as String? ?? 'حبة',
      barcode: row[DatabaseConstants.colBarcode] as String? ?? '',
      costPrice: (row[DatabaseConstants.colCostPrice] as num?)?.toDouble() ?? 0,
      sellPrice: (row[DatabaseConstants.colSellPrice] as num?)?.toDouble() ?? 0,
      wholesalePrice:
          (row[DatabaseConstants.colWholesalePrice] as num?)?.toDouble() ?? 0,
      stockQty: (row[DatabaseConstants.colStockQty] as num?)?.toInt() ?? 0,
      minStockAlert:
          (row[DatabaseConstants.colMinStockAlert] as num?)?.toInt() ?? 5,
      supplierName: row[DatabaseConstants.colSupplierName] as String? ?? '',
      notes: row[DatabaseConstants.colNotes] as String? ?? '',
      createdAt:
          DateTime.tryParse(row[DatabaseConstants.colCreatedAt] as String? ?? '') ??
              now,
      updatedAt:
          DateTime.tryParse(row[DatabaseConstants.colUpdatedAt] as String? ?? '') ??
              now,
    );
  }

  Map<String, dynamic> _partyToMap(String userId, MerchantParty party) => {
        DatabaseConstants.colId: party.id,
        DatabaseConstants.colUserId: userId,
        DatabaseConstants.colName: party.name,
        DatabaseConstants.colPhone: party.phone,
        DatabaseConstants.colPartyType: party.partyType.id,
        DatabaseConstants.colBalance: party.balance,
        DatabaseConstants.colDueDate: party.dueDate?.toIso8601String(),
        DatabaseConstants.colNotes: party.notes,
        DatabaseConstants.colCreatedAt: party.createdAt.toIso8601String(),
        DatabaseConstants.colUpdatedAt: party.updatedAt.toIso8601String(),
      };

  MerchantParty _mapToParty(Map<String, dynamic> row) {
    final now = DateTime.now();
    final rawDue = row[DatabaseConstants.colDueDate] as String?;
    return MerchantParty(
      id: row[DatabaseConstants.colId] as String,
      name: row[DatabaseConstants.colName] as String? ?? '',
      phone: row[DatabaseConstants.colPhone] as String? ?? '',
      partyType:
          MerchantPartyType.fromId(row[DatabaseConstants.colPartyType] as String?),
      balance: (row[DatabaseConstants.colBalance] as num?)?.toDouble() ?? 0,
      dueDate: rawDue != null ? DateTime.tryParse(rawDue) : null,
      notes: row[DatabaseConstants.colNotes] as String? ?? '',
      createdAt:
          DateTime.tryParse(row[DatabaseConstants.colCreatedAt] as String? ?? '') ??
              now,
      updatedAt:
          DateTime.tryParse(row[DatabaseConstants.colUpdatedAt] as String? ?? '') ??
              now,
    );
  }

  Map<String, dynamic> _invoiceToMap(String userId, MerchantInvoice inv) => {
        DatabaseConstants.colId: inv.id,
        DatabaseConstants.colUserId: userId,
        DatabaseConstants.colInvoiceType: inv.invoiceType.id,
        DatabaseConstants.colPaymentType: inv.paymentType.id,
        DatabaseConstants.colPartyId: inv.partyId,
        DatabaseConstants.colPartyName: inv.partyName,
        DatabaseConstants.colItemsJson:
            jsonEncode(inv.items.map((e) => e.toJson()).toList()),
        DatabaseConstants.colTotalAmount: inv.totalAmount,
        DatabaseConstants.colTotalCost: inv.totalCost,
        DatabaseConstants.colPaidAmount: inv.paidAmount,
        DatabaseConstants.colRemainingAmount: inv.remainingAmount,
        DatabaseConstants.colProfitAmount: inv.profitAmount,
        DatabaseConstants.colNotes: inv.notes,
        DatabaseConstants.colCreatedAt: inv.createdAt.toIso8601String(),
      };

  MerchantInvoice _mapToInvoice(Map<String, dynamic> row) {
    final rawJson = row[DatabaseConstants.colItemsJson] as String? ?? '[]';
    List<MerchantInvoiceLine> items = const [];
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is List) {
        items = decoded
            .whereType<Map>()
            .map((m) =>
                MerchantInvoiceLine.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (_) {}
    return MerchantInvoice(
      id: row[DatabaseConstants.colId] as String,
      invoiceType: MerchantInvoiceType.fromId(
        row[DatabaseConstants.colInvoiceType] as String?,
      ),
      paymentType: MerchantPaymentType.fromId(
        row[DatabaseConstants.colPaymentType] as String?,
      ),
      partyId: row[DatabaseConstants.colPartyId] as String?,
      partyName: row[DatabaseConstants.colPartyName] as String? ?? '',
      items: items,
      totalAmount:
          (row[DatabaseConstants.colTotalAmount] as num?)?.toDouble() ?? 0,
      totalCost:
          (row[DatabaseConstants.colTotalCost] as num?)?.toDouble() ?? 0,
      paidAmount:
          (row[DatabaseConstants.colPaidAmount] as num?)?.toDouble() ?? 0,
      remainingAmount:
          (row[DatabaseConstants.colRemainingAmount] as num?)?.toDouble() ?? 0,
      profitAmount:
          (row[DatabaseConstants.colProfitAmount] as num?)?.toDouble() ?? 0,
      notes: row[DatabaseConstants.colNotes] as String? ?? '',
      createdAt:
          DateTime.tryParse(row[DatabaseConstants.colCreatedAt] as String? ?? '') ??
              DateTime.now(),
    );
  }

  Map<String, dynamic> _expenseToMap(String userId, MerchantExpense e) => {
        DatabaseConstants.colId: e.id,
        DatabaseConstants.colUserId: userId,
        DatabaseConstants.colTitle: e.title,
        DatabaseConstants.colCategory: e.category,
        DatabaseConstants.colAmount: e.amount,
        DatabaseConstants.colNotes: e.notes,
        DatabaseConstants.colSpentAt: e.spentAt.toIso8601String(),
        DatabaseConstants.colCreatedAt: e.createdAt.toIso8601String(),
      };

  MerchantExpense _mapToExpense(Map<String, dynamic> row) {
    final now = DateTime.now();
    return MerchantExpense(
      id: row[DatabaseConstants.colId] as String,
      title: row[DatabaseConstants.colTitle] as String? ?? '',
      category: row[DatabaseConstants.colCategory] as String? ?? 'عام',
      amount: (row[DatabaseConstants.colAmount] as num?)?.toDouble() ?? 0,
      notes: row[DatabaseConstants.colNotes] as String? ?? '',
      spentAt:
          DateTime.tryParse(row[DatabaseConstants.colSpentAt] as String? ?? '') ??
              now,
      createdAt:
          DateTime.tryParse(row[DatabaseConstants.colCreatedAt] as String? ?? '') ??
              now,
    );
  }
}
