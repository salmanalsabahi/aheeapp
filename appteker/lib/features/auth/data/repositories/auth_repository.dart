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

  static String normalizePhone(String raw) {
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    const persianDigits = '۰۱۲۳۴۵۶۷۸۹';
    final buffer = StringBuffer();
    for (final rune in raw.trim().runes) {
      final ch = String.fromCharCode(rune);
      final arIdx = arabicDigits.indexOf(ch);
      if (arIdx != -1) {
        buffer.write(arIdx);
        continue;
      }
      final faIdx = persianDigits.indexOf(ch);
      if (faIdx != -1) {
        buffer.write(faIdx);
        continue;
      }
      if (ch == '+' && buffer.isEmpty) {
        buffer.write('+');
      } else if (RegExp(r'\d').hasMatch(ch)) {
        buffer.write(ch);
      }
    }
    return buffer.toString();
  }

  static bool isValidPhone(String raw) {
    final normalized = normalizePhone(raw);
    return RegExp(r'^\+?\d{7,15}$').hasMatch(normalized);
  }

  Future<AppUser> registerAccount({
    required String fullName,
    required String identifier,
    String? phone,
    required String password,
    required UserRole role,
  }) async {
    final cleanName = fullName.trim();
    final rawPhoneInput =
        (phone != null && phone.trim().isNotEmpty) ? phone : identifier;
    final cleanPhone = normalizePhone(rawPhoneInput);

    if (cleanName.length < 2) {
      throw const AuthException('الرجاء إدخال الاسم الكامل (حرفان على الأقل).');
    }
    if (!isValidPhone(cleanPhone)) {
      throw const AuthException(
        'الرجاء إدخال رقم هاتف صحيح (من 7 إلى 15 رقماً).',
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
      where:
          '${DatabaseConstants.colIdentifier} = ? OR ${DatabaseConstants.colPhone} = ?',
      whereArgs: [cleanPhone, cleanPhone],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      throw const AuthException(
        'يوجد حساب مسجّل مسبقاً بنفس رقم الهاتف.',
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
        DatabaseConstants.colIdentifier: cleanPhone,
        DatabaseConstants.colPhone: cleanPhone,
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
      identifier: cleanPhone,
      phone: cleanPhone,
      role: role,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<AppUser> login({
    required String identifier,
    required String password,
  }) async {
    final cleanPhone = normalizePhone(identifier);
    final legacyIdentifier = normalizeIdentifier(identifier);
    if ((cleanPhone.isEmpty && legacyIdentifier.isEmpty) || password.isEmpty) {
      throw const AuthException(
        'الرجاء إدخال رقم الهاتف وكلمة المرور.',
      );
    }

    final db = await _appDatabase.database;
    final rows = cleanPhone.isNotEmpty
        ? await db.query(
            DatabaseConstants.tableUsers,
            where:
                '${DatabaseConstants.colIdentifier} = ? OR ${DatabaseConstants.colPhone} = ? OR ${DatabaseConstants.colIdentifier} = ?',
            whereArgs: [cleanPhone, cleanPhone, legacyIdentifier],
            limit: 1,
          )
        : await db.query(
            DatabaseConstants.tableUsers,
            where: '${DatabaseConstants.colIdentifier} = ?',
            whereArgs: [legacyIdentifier],
            limit: 1,
          );

    if (rows.isEmpty) {
      throw const AuthException(
        'بيانات الدخول غير صحيحة. تأكد من رقم الهاتف وكلمة المرور.',
      );
    }

    final row = rows.first;
    final storedSalt = row[DatabaseConstants.colPasswordSalt] as String;
    final storedHash = row[DatabaseConstants.colPasswordHash] as String;
    final computedHash = _derivePasswordHash(password, storedSalt);

    if (!_constantTimeEquals(storedHash, computedHash)) {
      throw const AuthException(
        'بيانات الدخول غير صحيحة. تأكد من رقم الهاتف وكلمة المرور.',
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
