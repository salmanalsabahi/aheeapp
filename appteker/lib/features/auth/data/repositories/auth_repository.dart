import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/data/database/app_database.dart';
import 'package:aheeapp/data/database/database_constants.dart';
import 'package:aheeapp/features/auth/domain/entities/app_user.dart';

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);

  @override
  String toString() => message;
}

/// Manages local user accounts (doctor & client) in SQLite with salted,
/// key-stretched HMAC-SHA256 password hashes and parameterized queries.
class AuthRepository {
  final AppDatabase _appDatabase;
  static const Uuid _uuid = Uuid();
  static const int _hashRounds = 10000;

  AuthRepository(this._appDatabase);

  static String normalizeIdentifier(String raw) {
    return raw.trim().toLowerCase();
  }

  Future<AppUser> registerAccount({
    required String fullName,
    required String identifier,
    String? phone,
    required String password,
    required UserRole role,
  }) async {
    final cleanName = fullName.trim();
    final cleanIdentifier = normalizeIdentifier(identifier);
    final cleanPhone = phone?.trim();

    if (cleanName.length < 2) {
      throw const AuthException('الرجاء إدخال الاسم الكامل (حرفان على الأقل).');
    }
    if (cleanIdentifier.length < 3) {
      throw const AuthException(
        'الرجاء إدخال اسم مستخدم أو بريد إلكتروني صالح (3 أحرف على الأقل).',
      );
    }
    if (password.length < 6) {
      throw const AuthException(
        'كلمة المرور يجب أن تتكون من 6 أحرف أو أرقام على الأقل.',
      );
    }

    final db = await _appDatabase.database;

    final existing = await db.query(
      DatabaseConstants.tableUsers,
      columns: [DatabaseConstants.colId],
      where: '${DatabaseConstants.colIdentifier} = ?',
      whereArgs: [cleanIdentifier],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      throw const AuthException(
        'يوجد حساب مسجّل مسبقًا بنفس البريد أو اسم المستخدم.',
      );
    }

    final now = DateTime.now();
    final id = _uuid.v4();
    final salt = _generateSecureSalt();
    final hash = _derivePasswordHash(password, salt);

    await db.insert(
      DatabaseConstants.tableUsers,
      {
        DatabaseConstants.colId: id,
        DatabaseConstants.colFullName: cleanName,
        DatabaseConstants.colIdentifier: cleanIdentifier,
        DatabaseConstants.colPhone:
            (cleanPhone == null || cleanPhone.isEmpty) ? null : cleanPhone,
        DatabaseConstants.colPasswordHash: hash,
        DatabaseConstants.colPasswordSalt: salt,
        DatabaseConstants.colRole: role.dbValue,
        DatabaseConstants.colCreatedAt: now.toIso8601String(),
        DatabaseConstants.colUpdatedAt: now.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.abort,
    );

    return AppUser(
      id: id,
      fullName: cleanName,
      identifier: cleanIdentifier,
      phone: (cleanPhone == null || cleanPhone.isEmpty) ? null : cleanPhone,
      role: role,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<AppUser> login({
    required String identifier,
    required String password,
  }) async {
    final cleanIdentifier = normalizeIdentifier(identifier);
    if (cleanIdentifier.isEmpty || password.isEmpty) {
      throw const AuthException(
        'الرجاء إدخال البريد/اسم المستخدم وكلمة المرور.',
      );
    }

    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableUsers,
      where: '${DatabaseConstants.colIdentifier} = ?',
      whereArgs: [cleanIdentifier],
      limit: 1,
    );

    if (rows.isEmpty) {
      throw const AuthException(
        'بيانات الدخول غير صحيحة. تأكد من الحساب وكلمة المرور.',
      );
    }

    final row = rows.first;
    final storedSalt = row[DatabaseConstants.colPasswordSalt] as String;
    final storedHash = row[DatabaseConstants.colPasswordHash] as String;
    final computedHash = _derivePasswordHash(password, storedSalt);

    if (!_constantTimeEquals(storedHash, computedHash)) {
      throw const AuthException(
        'بيانات الدخول غير صحيحة. تأكد من الحساب وكلمة المرور.',
      );
    }

    return _mapRowToUser(row);
  }

  Future<AppUser?> getUserById(String id) async {
    if (id.trim().isEmpty) return null;
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableUsers,
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapRowToUser(rows.first);
  }

  Future<int> getRegisteredAccountsCount() async {
    final db = await _appDatabase.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as total FROM ${DatabaseConstants.tableUsers}',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> updateFullName(String userId, String newFullName) async {
    final clean = newFullName.trim();
    if (clean.length < 2) return;
    final db = await _appDatabase.database;
    await db.update(
      DatabaseConstants.tableUsers,
      {
        DatabaseConstants.colFullName: clean,
        DatabaseConstants.colUpdatedAt: DateTime.now().toIso8601String(),
      },
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [userId],
    );
  }

  static bool isQuickProfileIdentifier(String identifier) {
    final clean = identifier.trim().toLowerCase();
    return clean.startsWith('wathaiqi_user') ||
        clean.startsWith('clinic_doctor');
  }

  Future<bool> hasCustomPasswordAccounts() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableUsers,
      columns: [DatabaseConstants.colId],
      where:
          '${DatabaseConstants.colIdentifier} NOT LIKE ? AND ${DatabaseConstants.colIdentifier} NOT LIKE ?',
      whereArgs: ['wathaiqi_user%', 'clinic_doctor%'],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  /// Finds the quick-guest profile for [role], or creates a dedicated local
  /// guest profile. Never returns a custom password-protected user account.
  Future<AppUser> getOrCreateQuickRoleUser(UserRole role) async {
    final db = await _appDatabase.database;
    final quickPrefix =
        role == UserRole.client ? 'wathaiqi_user%' : 'clinic_doctor%';
    final existingRows = await db.query(
      DatabaseConstants.tableUsers,
      where:
          '${DatabaseConstants.colRole} = ? AND ${DatabaseConstants.colIdentifier} LIKE ?',
      whereArgs: [role.dbValue, quickPrefix],
      orderBy: '${DatabaseConstants.colUpdatedAt} DESC',
      limit: 1,
    );

    if (existingRows.isNotEmpty) {
      return _mapRowToUser(existingRows.first);
    }

    final defaultIdentifier =
        role == UserRole.client ? 'wathaiqi_user' : 'clinic_doctor';
    final defaultName =
        role == UserRole.client ? 'مستخدم وثائقي' : 'طبيب العيادة';

    final now = DateTime.now();
    final id = _uuid.v4();
    final salt = _generateSecureSalt();
    final randomSecret = _generateSecureSalt();
    final hash = _derivePasswordHash(randomSecret, salt);
    final generatedIdentifier = '$defaultIdentifier-${id.substring(0, 6)}';

    await db.insert(
      DatabaseConstants.tableUsers,
      {
        DatabaseConstants.colId: id,
        DatabaseConstants.colFullName: defaultName,
        DatabaseConstants.colIdentifier: generatedIdentifier,
        DatabaseConstants.colPhone: null,
        DatabaseConstants.colPasswordHash: hash,
        DatabaseConstants.colPasswordSalt: salt,
        DatabaseConstants.colRole: role.dbValue,
        DatabaseConstants.colCreatedAt: now.toIso8601String(),
        DatabaseConstants.colUpdatedAt: now.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    return AppUser(
      id: id,
      fullName: defaultName,
      identifier: generatedIdentifier,
      phone: null,
      role: role,
      createdAt: now,
      updatedAt: now,
    );
  }

  AppUser _mapRowToUser(Map<String, dynamic> row) {
    return AppUser(
      id: row[DatabaseConstants.colId] as String,
      fullName: row[DatabaseConstants.colFullName] as String,
      identifier: row[DatabaseConstants.colIdentifier] as String,
      phone: row[DatabaseConstants.colPhone] as String?,
      role: UserRole.fromDbValue(row[DatabaseConstants.colRole] as String),
      createdAt: DateTime.parse(row[DatabaseConstants.colCreatedAt] as String),
      updatedAt: DateTime.parse(row[DatabaseConstants.colUpdatedAt] as String),
    );
  }

  String _generateSecureSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String _derivePasswordHash(String password, String salt) {
    final keyBytes = utf8.encode(password);
    final hmac = Hmac(sha256, keyBytes);
    List<int> digest = hmac.convert(utf8.encode('$salt:aheeapp-auth-v1')).bytes;
    for (int i = 1; i < _hashRounds; i++) {
      digest = hmac.convert(digest).bytes;
    }
    return base64UrlEncode(digest);
  }

  bool _constantTimeEquals(String a, String b) {
    final bytesA = utf8.encode(a);
    final bytesB = utf8.encode(b);
    if (bytesA.length != bytesB.length) return false;
    var diff = 0;
    for (int i = 0; i < bytesA.length; i++) {
      diff |= bytesA[i] ^ bytesB[i];
    }
    return diff == 0;
  }
}
