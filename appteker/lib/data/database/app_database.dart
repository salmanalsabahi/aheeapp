import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'database_constants.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._init();
  static Database? _database;

  AppDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB(DatabaseConstants.databaseName);
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: DatabaseConstants.schemaVersion,
      onCreate: _createDB,
      onConfigure: _onConfigure,
      onUpgrade: _onUpgrade,
      onOpen: _onOpen,
    );
  }

  Future<void> _onConfigure(Database db) async {
    // Enable Foreign Keys for ON DELETE CASCADE to work
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onOpen(Database db) async {
    await _createWorkspaceTables(db);
  }

  Future<void> _createDB(Database db, int version) async {
    // 1. Create Patients Table
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.tablePatients} (
        ${DatabaseConstants.colId} TEXT PRIMARY KEY,
        ${DatabaseConstants.colFullName} TEXT NOT NULL,
        ${DatabaseConstants.colPhone} TEXT,
        ${DatabaseConstants.colGender} TEXT NOT NULL CHECK (${DatabaseConstants.colGender} IN ('male', 'female', 'other')),
        ${DatabaseConstants.colDateOfBirth} TEXT,
        ${DatabaseConstants.colAddress} TEXT,
        ${DatabaseConstants.colNotes} TEXT,
        ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
        ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL
      )
    ''');

    // 2. Create TreatmentPlans Table
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.tableTreatmentPlans} (
        ${DatabaseConstants.colId} TEXT PRIMARY KEY,
        ${DatabaseConstants.colPatientId} TEXT NOT NULL,
        ${DatabaseConstants.colTitle} TEXT NOT NULL,
        ${DatabaseConstants.colDescription} TEXT,
        ${DatabaseConstants.colPlanStartDate} TEXT NOT NULL,
        ${DatabaseConstants.colPlanEndDate} TEXT,
        ${DatabaseConstants.colNotes} TEXT,
        ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
        ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
        FOREIGN KEY (${DatabaseConstants.colPatientId}) REFERENCES ${DatabaseConstants.tablePatients} (${DatabaseConstants.colId}) ON DELETE CASCADE
      )
    ''');

    // 3. Create Treatments Table
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.tableTreatments} (
        ${DatabaseConstants.colId} TEXT PRIMARY KEY,
        ${DatabaseConstants.colPlanId} TEXT NOT NULL,
        ${DatabaseConstants.colName} TEXT NOT NULL,
        ${DatabaseConstants.colDosage} TEXT NOT NULL,
        ${DatabaseConstants.colFrequency} TEXT NOT NULL,
        ${DatabaseConstants.colTreatmentStartDate} TEXT NOT NULL,
        ${DatabaseConstants.colDuration} INTEGER NOT NULL CHECK (${DatabaseConstants.colDuration} > 0),
        ${DatabaseConstants.colDurationUnit} TEXT NOT NULL CHECK (${DatabaseConstants.colDurationUnit} IN ('days', 'weeks', 'months', 'years')),
        ${DatabaseConstants.colStatus} TEXT NOT NULL CHECK (${DatabaseConstants.colStatus} IN ('active', 'paused', 'completed')),
        ${DatabaseConstants.colLastDispensedAt} TEXT,
        ${DatabaseConstants.colNotes} TEXT,
        ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
        ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
        FOREIGN KEY (${DatabaseConstants.colPlanId}) REFERENCES ${DatabaseConstants.tableTreatmentPlans} (${DatabaseConstants.colId}) ON DELETE CASCADE
      )
    ''');

    // 4. Create Users Table (Doctor & Client/Wathaiqi accounts)
    await _createAccountsAndWathaiqiTables(db);

    // 5. Create Pharmacist & Time Management Tables
    await _createWorkspaceTables(db);

    // 6. Create Indexes
    await db.execute('CREATE INDEX idx_plan_patient_id ON ${DatabaseConstants.tableTreatmentPlans}(${DatabaseConstants.colPatientId})');
    await db.execute('CREATE INDEX idx_treatment_plan_id ON ${DatabaseConstants.tableTreatments}(${DatabaseConstants.colPlanId})');
    await db.execute('CREATE INDEX idx_treatment_status ON ${DatabaseConstants.tableTreatments}(${DatabaseConstants.colStatus})');
    await db.execute('CREATE INDEX idx_treatment_start_date ON ${DatabaseConstants.tableTreatments}(${DatabaseConstants.colTreatmentStartDate})');
  }

  Future<void> _createAccountsAndWathaiqiTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseConstants.tableUsers} (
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
      CREATE TABLE IF NOT EXISTS ${DatabaseConstants.tableWathaiqiDocuments} (
        ${DatabaseConstants.colId} TEXT PRIMARY KEY,
        ${DatabaseConstants.colUserId} TEXT NOT NULL,
        ${DatabaseConstants.colTitle} TEXT NOT NULL,
        ${DatabaseConstants.colCategory} TEXT NOT NULL,
        ${DatabaseConstants.colHolder} TEXT NOT NULL,
        ${DatabaseConstants.colDocumentNumber} TEXT,
        ${DatabaseConstants.colIssuer} TEXT,
        ${DatabaseConstants.colExpiryDate} TEXT NOT NULL,
        ${DatabaseConstants.colReminderDays} INTEGER NOT NULL DEFAULT 30,
        ${DatabaseConstants.colEstimatedCost} REAL NOT NULL DEFAULT 0,
        ${DatabaseConstants.colLatePenalty} REAL NOT NULL DEFAULT 0,
        ${DatabaseConstants.colRenewalUrl} TEXT,
        ${DatabaseConstants.colRecurrence} TEXT NOT NULL DEFAULT 'yearly',
        ${DatabaseConstants.colNotes} TEXT,
        ${DatabaseConstants.colChecklistJson} TEXT NOT NULL DEFAULT '[]',
        ${DatabaseConstants.colHistoryJson} TEXT NOT NULL DEFAULT '[]',
        ${DatabaseConstants.colAttachmentPath} TEXT,
        ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
        ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
        FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_users_identifier ON ${DatabaseConstants.tableUsers}(${DatabaseConstants.colIdentifier})',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_wathaiqi_user_id ON ${DatabaseConstants.tableWathaiqiDocuments}(${DatabaseConstants.colUserId})',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_wathaiqi_expiry_date ON ${DatabaseConstants.tableWathaiqiDocuments}(${DatabaseConstants.colExpiryDate})',
    );
  }

  Future<void> _createWorkspaceTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseConstants.tablePharmacyDrugs} (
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
        ${DatabaseConstants.colBarcode} TEXT NOT NULL DEFAULT '',
        ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
        ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
        FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseConstants.tablePharmacyDispenses} (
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
      CREATE TABLE IF NOT EXISTS ${DatabaseConstants.tableTimeTasks} (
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
      CREATE TABLE IF NOT EXISTS ${DatabaseConstants.tableTimeFocusStats} (
        ${DatabaseConstants.colId} TEXT PRIMARY KEY,
        ${DatabaseConstants.colUserId} TEXT NOT NULL,
        ${DatabaseConstants.colStatsDate} TEXT NOT NULL,
        ${DatabaseConstants.colCompletedSessions} INTEGER NOT NULL DEFAULT 0,
        ${DatabaseConstants.colFocusedMinutes} INTEGER NOT NULL DEFAULT 0,
        ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
        FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
      )
    ''');

    await _createRepDropsTable(db);
    await _createMerchantTables(db);

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_pharmacy_drugs_user_exp ON ${DatabaseConstants.tablePharmacyDrugs}(${DatabaseConstants.colUserId}, ${DatabaseConstants.colExpiryDate})',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_pharmacy_dispenses_user_date ON ${DatabaseConstants.tablePharmacyDispenses}(${DatabaseConstants.colUserId}, ${DatabaseConstants.colDispensedAt})',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_time_tasks_user_done ON ${DatabaseConstants.tableTimeTasks}(${DatabaseConstants.colUserId}, ${DatabaseConstants.colIsDone})',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_time_focus_user_date ON ${DatabaseConstants.tableTimeFocusStats}(${DatabaseConstants.colUserId}, ${DatabaseConstants.colStatsDate})',
    );
  }

  Future<void> _createMerchantTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseConstants.tableMerchantProducts} (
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
        ${DatabaseConstants.colBarcode} TEXT NOT NULL DEFAULT '',
        ${DatabaseConstants.colNotes} TEXT NOT NULL DEFAULT '',
        ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
        ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
        FOREIGN KEY (${DatabaseConstants.colUserId}) REFERENCES ${DatabaseConstants.tableUsers} (${DatabaseConstants.colId}) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseConstants.tableMerchantParties} (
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
      CREATE TABLE IF NOT EXISTS ${DatabaseConstants.tableMerchantInvoices} (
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
      CREATE TABLE IF NOT EXISTS ${DatabaseConstants.tableMerchantExpenses} (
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

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_merchant_products_user ON ${DatabaseConstants.tableMerchantProducts}(${DatabaseConstants.colUserId}, ${DatabaseConstants.colStockQty})',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_merchant_parties_user ON ${DatabaseConstants.tableMerchantParties}(${DatabaseConstants.colUserId}, ${DatabaseConstants.colPartyType})',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_merchant_invoices_user_date ON ${DatabaseConstants.tableMerchantInvoices}(${DatabaseConstants.colUserId}, ${DatabaseConstants.colCreatedAt})',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_merchant_expenses_user_date ON ${DatabaseConstants.tableMerchantExpenses}(${DatabaseConstants.colUserId}, ${DatabaseConstants.colSpentAt})',
    );
  }

  Future<void> _createRepDropsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseConstants.tablePharmacyRepDrops} (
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
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_pharmacy_rep_drops_user_date ON ${DatabaseConstants.tablePharmacyRepDrops}(${DatabaseConstants.colUserId}, ${DatabaseConstants.colDroppedAt})',
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE ${DatabaseConstants.tableTreatments} ADD COLUMN ${DatabaseConstants.colLastDispensedAt} TEXT');
    }
    if (oldVersion < 3) {
      await _createAccountsAndWathaiqiTables(db);
    }
    if (oldVersion < 4) {
      await _createWorkspaceTables(db);
    }
    if (oldVersion < 5) {
      await _ensureColumnExists(
        db,
        DatabaseConstants.tableWathaiqiDocuments,
        DatabaseConstants.colAttachmentPath,
        'TEXT',
      );
    }
    if (oldVersion < 6) {
      await _createRepDropsTable(db);
    }
    if (oldVersion < 7) {
      await _createWorkspaceTables(db);
    }
    if (oldVersion < 8) {
      await _createMerchantTables(db);
    }
    if (oldVersion < 9) {
      await _ensureColumnExists(
        db,
        DatabaseConstants.tableMerchantProducts,
        DatabaseConstants.colBarcode,
        "TEXT NOT NULL DEFAULT ''",
      );
      await _ensureColumnExists(
        db,
        DatabaseConstants.tablePharmacyDrugs,
        DatabaseConstants.colBarcode,
        "TEXT NOT NULL DEFAULT ''",
      );
    }
  }

  Future<void> _ensureColumnExists(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final exists = columns.any((row) => row['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> close() async {
    final db = await instance.database;
    db.close();
  }
}
