import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:aheeapp/core/workspaces/workspace_provider.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/data/database/app_database.dart';
import 'package:aheeapp/data/database/database_constants.dart';
import 'package:aheeapp/features/auth/domain/entities/app_user.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/merchant/data/repositories/merchant_repository.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/pharmacist/data/repositories/pharmacist_repository.dart';
import 'package:aheeapp/features/pharmacist/domain/entities/pharmacy_models.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';
import 'package:aheeapp/features/time_management/data/repositories/time_management_repository.dart';
import 'package:aheeapp/features/time_management/domain/entities/time_management_models.dart';

class _InMemoryAppDatabase implements AppDatabase {
  final Database _db;
  _InMemoryAppDatabase(this._db);

  @override
  Future<Database> get database async => _db;

  @override
  Future<void> close() async => _db.close();
}

class _FakeAuthNotifier extends AuthNotifier {
  final AppUser? _user;
  _FakeAuthNotifier(this._user);

  @override
  Future<AppUser?> build() async => _user;
}

Future<Database> _openInMemoryV4Db() async {
  return databaseFactory.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      version: DatabaseConstants.schemaVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE ${DatabaseConstants.tableUsers} (
            ${DatabaseConstants.colId} TEXT PRIMARY KEY,
            ${DatabaseConstants.colFullName} TEXT NOT NULL,
            ${DatabaseConstants.colIdentifier} TEXT NOT NULL UNIQUE,
            ${DatabaseConstants.colPhone} TEXT,
            ${DatabaseConstants.colPasswordHash} TEXT NOT NULL,
            ${DatabaseConstants.colPasswordSalt} TEXT NOT NULL,
            ${DatabaseConstants.colRole} TEXT NOT NULL CHECK (${DatabaseConstants.colRole} IN ('doctor', 'client')),
            ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
            ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.tablePharmacyDrugs} (
            ${DatabaseConstants.colId} TEXT PRIMARY KEY,
            ${DatabaseConstants.colUserId} TEXT NOT NULL,
            ${DatabaseConstants.colTradeName} TEXT NOT NULL,
            ${DatabaseConstants.colGenericName} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colBatchNumber} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colStockCount} INTEGER NOT NULL DEFAULT 0,
            ${DatabaseConstants.colMinStockAlert} INTEGER NOT NULL DEFAULT 5,
            ${DatabaseConstants.colExpiryDate} TEXT NOT NULL,
            ${DatabaseConstants.colRequiresPrescription} INTEGER NOT NULL DEFAULT 0,
            ${DatabaseConstants.colSupplier} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
            ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
            FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.tablePharmacyDispenses} (
            ${DatabaseConstants.colId} TEXT PRIMARY KEY,
            ${DatabaseConstants.colUserId} TEXT NOT NULL,
            ${DatabaseConstants.colPatientName} TEXT NOT NULL,
            ${DatabaseConstants.colDrugName} TEXT NOT NULL,
            ${DatabaseConstants.colDosageInstruction} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colDurationDays} INTEGER NOT NULL DEFAULT 7,
            ${DatabaseConstants.colDispensedAt} TEXT NOT NULL,
            FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.tablePharmacyRepDrops} (
            ${DatabaseConstants.colId} TEXT PRIMARY KEY,
            ${DatabaseConstants.colUserId} TEXT NOT NULL,
            ${DatabaseConstants.colPharmacyName} TEXT NOT NULL,
            ${DatabaseConstants.colPharmacyPhone} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colDrugName} TEXT NOT NULL,
            ${DatabaseConstants.colBatchNumber} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colExpiryDate} TEXT,
            ${DatabaseConstants.colDeliveredQty} INTEGER NOT NULL DEFAULT 0,
            ${DatabaseConstants.colBonusQty} INTEGER NOT NULL DEFAULT 0,
            ${DatabaseConstants.colSoldQty} INTEGER NOT NULL DEFAULT 0,
            ${DatabaseConstants.colReturnedQty} INTEGER NOT NULL DEFAULT 0,
            ${DatabaseConstants.colUnitPrice} REAL NOT NULL DEFAULT 0,
            ${DatabaseConstants.colPaidAmount} REAL NOT NULL DEFAULT 0,
            ${DatabaseConstants.colNotes} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colDroppedAt} TEXT NOT NULL,
            ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
            FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.tableTimeTasks} (
            ${DatabaseConstants.colId} TEXT PRIMARY KEY,
            ${DatabaseConstants.colUserId} TEXT NOT NULL,
            ${DatabaseConstants.colTitle} TEXT NOT NULL,
            ${DatabaseConstants.colScheduledTime} TEXT NOT NULL DEFAULT '09:00',
            ${DatabaseConstants.colDurationMinutes} INTEGER NOT NULL DEFAULT 25,
            ${DatabaseConstants.colPriority} TEXT NOT NULL DEFAULT 'normal',
            ${DatabaseConstants.colCategory} TEXT NOT NULL DEFAULT 'عمل',
            ${DatabaseConstants.colIsDone} INTEGER NOT NULL DEFAULT 0,
            ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
            ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
            FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.tableTimeFocusStats} (
            ${DatabaseConstants.colId} TEXT PRIMARY KEY,
            ${DatabaseConstants.colUserId} TEXT NOT NULL,
            ${DatabaseConstants.colStatsDate} TEXT NOT NULL,
            ${DatabaseConstants.colCompletedSessions} INTEGER NOT NULL DEFAULT 0,
            ${DatabaseConstants.colFocusedMinutes} INTEGER NOT NULL DEFAULT 0,
            ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
            FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.tableMerchantProducts} (
            ${DatabaseConstants.colId} TEXT PRIMARY KEY,
            ${DatabaseConstants.colUserId} TEXT NOT NULL,
            ${DatabaseConstants.colName} TEXT NOT NULL,
            ${DatabaseConstants.colCategory} TEXT NOT NULL DEFAULT 'عام',
            ${DatabaseConstants.colUnit} TEXT NOT NULL DEFAULT 'حبة',
            ${DatabaseConstants.colCostPrice} REAL NOT NULL DEFAULT 0,
            ${DatabaseConstants.colSellPrice} REAL NOT NULL DEFAULT 0,
            ${DatabaseConstants.colWholesalePrice} REAL NOT NULL DEFAULT 0,
            ${DatabaseConstants.colStockQty} INTEGER NOT NULL DEFAULT 0,
            ${DatabaseConstants.colMinStockAlert} INTEGER NOT NULL DEFAULT 5,
            ${DatabaseConstants.colSupplierName} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colNotes} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
            ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
            FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.tableMerchantParties} (
            ${DatabaseConstants.colId} TEXT PRIMARY KEY,
            ${DatabaseConstants.colUserId} TEXT NOT NULL,
            ${DatabaseConstants.colName} TEXT NOT NULL,
            ${DatabaseConstants.colPhone} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colPartyType} TEXT NOT NULL DEFAULT 'customer',
            ${DatabaseConstants.colBalance} REAL NOT NULL DEFAULT 0,
            ${DatabaseConstants.colDueDate} TEXT,
            ${DatabaseConstants.colNotes} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
            ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
            FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.tableMerchantInvoices} (
            ${DatabaseConstants.colId} TEXT PRIMARY KEY,
            ${DatabaseConstants.colUserId} TEXT NOT NULL,
            ${DatabaseConstants.colInvoiceType} TEXT NOT NULL DEFAULT 'sale',
            ${DatabaseConstants.colPaymentType} TEXT NOT NULL DEFAULT 'cash',
            ${DatabaseConstants.colPartyId} TEXT,
            ${DatabaseConstants.colPartyName} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colItemsJson} TEXT NOT NULL DEFAULT '[]',
            ${DatabaseConstants.colTotalAmount} REAL NOT NULL DEFAULT 0,
            ${DatabaseConstants.colTotalCost} REAL NOT NULL DEFAULT 0,
            ${DatabaseConstants.colPaidAmount} REAL NOT NULL DEFAULT 0,
            ${DatabaseConstants.colRemainingAmount} REAL NOT NULL DEFAULT 0,
            ${DatabaseConstants.colProfitAmount} REAL NOT NULL DEFAULT 0,
            ${DatabaseConstants.colNotes} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
            FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.tableMerchantExpenses} (
            ${DatabaseConstants.colId} TEXT PRIMARY KEY,
            ${DatabaseConstants.colUserId} TEXT NOT NULL,
            ${DatabaseConstants.colTitle} TEXT NOT NULL,
            ${DatabaseConstants.colCategory} TEXT NOT NULL DEFAULT 'عام',
            ${DatabaseConstants.colAmount} REAL NOT NULL DEFAULT 0,
            ${DatabaseConstants.colNotes} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colSpentAt} TEXT NOT NULL,
            ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
            FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
          )
        ''');

        await db.insert(DatabaseConstants.tableUsers, {
          DatabaseConstants.colId: 'u1',
          DatabaseConstants.colFullName: 'مستخدم تجريبي',
          DatabaseConstants.colIdentifier: 'test_user',
          DatabaseConstants.colPhone: null,
          DatabaseConstants.colPasswordHash: 'hash',
          DatabaseConstants.colPasswordSalt: 'salt',
          DatabaseConstants.colRole: 'client',
          DatabaseConstants.colCreatedAt: '2026-01-01T00:00:00.000',
          DatabaseConstants.colUpdatedAt: '2026-01-01T00:00:00.000',
        });
      },
    ),
  );
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('PharmacistRepository migrates SharedPreferences and performs FEFO deduction', () async {
    final db = await _openInMemoryV4Db();
    final repo = PharmacistRepository(_InMemoryAppDatabase(db));

    SharedPreferences.setMockInitialValues({
      'pharmacist_v1_u1': jsonEncode({
        'drugs': [
          {
            'id': 'd1',
            'tradeName': 'Panadol Extra',
            'genericName': 'Paracetamol',
            'batchNumber': 'B1',
            'stockCount': 10,
            'minStockAlert': 3,
            'expiryDate': '2027-06-01T00:00:00.000',
            'requiresPrescription': false,
            'supplier': 'GSK',
          },
        ],
        'dispenses': [],
      }),
    });
    final prefs = await SharedPreferences.getInstance();

    await repo.migrateFromPrefsIfNeeded('u1', prefs);
    expect(prefs.getString('pharmacist_v1_u1'), isNull);

    final drugs = await repo.getDrugs('u1');
    expect(drugs.length, 1);
    expect(drugs.single.stockCount, 10);

    await repo.recordDispense(
      'u1',
      DispenseRecord(
        id: 'disp1',
        patientName: 'سالم',
        drugName: 'Panadol Extra',
        dosageInstruction: 'قرص كل 8 ساعات',
        durationDays: 5,
        dispensedAt: DateTime(2026, 12, 27),
      ),
      deductFromStock: true,
    );

    final updatedDrugs = await repo.getDrugs('u1');
    expect(updatedDrugs.single.stockCount, 9);
    expect((await repo.getDispenses('u1')).length, 1);

    await repo.recordRepDrop(
      'u1',
      RepStockDrop(
        id: 'rep1',
        pharmacyName: 'صيدلية الشفاء',
        drugName: 'Panadol Extra',
        deliveredQty: 5,
        bonusQty: 1,
        soldQty: 2,
        returnedQty: 0,
        unitPrice: 1500,
        paidAmount: 2000,
        droppedAt: DateTime(2026, 12, 28),
        updatedAt: DateTime(2026, 12, 28),
      ),
      deductFromWarehouse: true,
    );

    final afterRepDrugs = await repo.getDrugs('u1');
    expect(afterRepDrugs.single.stockCount, 3); // 9 - (5 + 1)
    final drops = await repo.getRepDrops('u1');
    expect(drops.length, 1);
    expect(drops.single.remainingQty, 4); // (5 + 1) - 2
    expect(drops.single.remainingBalance, 1000); // (2 * 1500) - 2000

    await db.close();
  });

  test('TimeManagementRepository migrates tasks/stats and records focus sessions', () async {
    final db = await _openInMemoryV4Db();
    final repo = TimeManagementRepository(_InMemoryAppDatabase(db));

    SharedPreferences.setMockInitialValues({
      'time_mgmt_v1_u1': jsonEncode({
        'statsDate': '2026-12-27',
        'completedSessions': 2,
        'focusedMinutes': 50,
        'tasks': [
          {
            'id': 't1',
            'title': 'مراجعة الفواتير',
            'scheduledTime': '10:00',
            'durationMinutes': 25,
            'priority': 'high',
            'category': 'عمل',
            'isDone': false,
          },
        ],
      }),
    });
    final prefs = await SharedPreferences.getInstance();

    await repo.migrateFromPrefsIfNeeded('u1', prefs);
    expect(prefs.getString('time_mgmt_v1_u1'), isNull);

    final tasks = await repo.getTasks('u1');
    expect(tasks.length, 1);
    expect(tasks.single.priority, TaskPriority.high);

    await repo.recordCompletedSession('u1', '2026-12-27', 25);
    final stats = await repo.getFocusStats('u1', '2026-12-27');
    expect(stats.completedSessions, 3);
    expect(stats.focusedMinutes, 75);

    await db.close();
  });

  test('EnabledWorkspacesNotifier guards last workspace and switches active workspace on disable', () async {
    final user = AppUser(
      id: 'u1',
      fullName: 'أحمد',
      identifier: 'ahmed',
      role: UserRole.client,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authProvider.overrideWith(() => _FakeAuthNotifier(user)),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authProvider.future);
    await container
        .read(enabledWorkspacesProvider.notifier)
        .setWorkspacesForUser('u1', [AppWorkspace.documents, AppWorkspace.timeManagement]);
    await container
        .read(activeWorkspaceProvider.notifier)
        .setWorkspace(AppWorkspace.timeManagement);

    // Disable active workspace -> active falls back to documents
    final disabledActive = await container
        .read(enabledWorkspacesProvider.notifier)
        .toggleWorkspace(AppWorkspace.timeManagement, false);
    expect(disabledActive, isTrue);
    expect(container.read(activeWorkspaceProvider), AppWorkspace.documents);

    // Cannot disable the very last remaining workspace
    final disabledLast = await container
        .read(enabledWorkspacesProvider.notifier)
        .toggleWorkspace(AppWorkspace.documents, false);
    expect(disabledLast, isFalse);
    expect(
      container.read(enabledWorkspacesProvider),
      [AppWorkspace.documents],
    );
  });

  test('MerchantRepository updates stock, credit balance, and payments atomically', () async {
    final db = await _openInMemoryV4Db();
    final repo = MerchantRepository(_InMemoryAppDatabase(db));
    final now = DateTime(2026, 12, 28);

    await repo.upsertProduct(
      'u1',
      MerchantProduct(
        id: 'prod1',
        name: 'أرز بسمتي 10 كجم',
        costPrice: 5000,
        sellPrice: 6500,
        stockQty: 12,
        minStockAlert: 4,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await repo.upsertParty(
      'u1',
      MerchantParty(
        id: 'cust1',
        name: 'بقالة النور',
        phone: '771122334',
        partyType: MerchantPartyType.customer,
        balance: 0,
        createdAt: now,
        updatedAt: now,
      ),
    );

    await repo.recordInvoice(
      'u1',
      MerchantInvoice(
        id: 'inv1',
        invoiceType: MerchantInvoiceType.sale,
        paymentType: MerchantPaymentType.credit,
        partyId: 'cust1',
        partyName: 'بقالة النور',
        items: const [
          MerchantInvoiceLine(
            productId: 'prod1',
            productName: 'أرز بسمتي 10 كجم',
            qty: 3,
            unitPrice: 6500,
            costPrice: 5000,
          ),
        ],
        totalAmount: 19500,
        totalCost: 15000,
        paidAmount: 9500,
        remainingAmount: 10000,
        profitAmount: 4500,
        createdAt: now,
      ),
    );

    final products = await repo.getProducts('u1');
    expect(products.single.stockQty, 9);
    final partiesAfterSale = await repo.getParties('u1');
    expect(partiesAfterSale.single.balance, 10000);

    await repo.recordPartyPayment('u1', 'cust1', 4000);
    final partiesAfterPay = await repo.getParties('u1');
    expect(partiesAfterPay.single.balance, 6000);

    await repo.upsertExpense(
      'u1',
      MerchantExpense(
        id: 'exp1',
        title: 'إيجار المحل',
        amount: 2000,
        spentAt: now,
        createdAt: now,
      ),
    );
    expect((await repo.getExpenses('u1')).single.amount, 2000);

    await db.close();
  });
}
