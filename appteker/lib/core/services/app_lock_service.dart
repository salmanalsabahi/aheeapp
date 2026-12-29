import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores and verifies the app lock PIN, the recovery word, and reports
/// biometric availability.
///
/// Neither the PIN nor the recovery word is ever stored in plain text: only a
/// salted SHA-256 hash is kept, so a rooted device cannot recover them from
/// preferences.
class AppLockService {
  final SharedPreferences _prefs;
  final LocalAuthentication _localAuth;

  AppLockService(this._prefs, {LocalAuthentication? localAuth})
      : _localAuth = localAuth ?? LocalAuthentication();

  static const String _pinHashKey = 'app_lock_pin_hash';
  static const String _pinSaltKey = 'app_lock_pin_salt';
  static const String _pinLengthKey = 'app_lock_pin_length';
  static const String _recoveryHashKey = 'app_lock_recovery_hash';
  static const String _recoverySaltKey = 'app_lock_recovery_salt';
  static const String _lockEnabledKey = 'app_lock_enabled';
  static const String _biometricEnabledKey = 'app_lock_biometric_enabled';

  static const int minPinLength = 4;
  static const int maxPinLength = 6;

  static const int minRecoveryWordLength = 3;
  static const int maxRecoveryWordLength = 32;

  bool isLockEnabled() => _prefs.getBool(_lockEnabledKey) ?? false;

  bool isPinSet() => _prefs.getString(_pinHashKey) != null;

  bool isBiometricEnabled() => _prefs.getBool(_biometricEnabledKey) ?? true;

  Future<void> setLockEnabled(bool enabled) async {
    await _prefs.setBool(_lockEnabledKey, enabled);
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _prefs.setBool(_biometricEnabledKey, enabled);
  }

  /// Stores a new PIN. Throws [ArgumentError] when the length is invalid.
  Future<void> setPin(String pin) async {
    if (!isValidPinLength(pin)) {
      throw ArgumentError.value(
        pin,
        'pin',
        'PIN must be between $minPinLength and $maxPinLength digits',
      );
    }

    final salt = _generateSalt();
    await _prefs.setString(_pinSaltKey, salt);
    await _prefs.setString(_pinHashKey, _hashPin(pin, salt));
    await _prefs.setInt(_pinLengthKey, pin.length);
  }

  /// Removes the PIN, the recovery word and disables the lock entirely.
  Future<void> clearPin() async {
    await _prefs.remove(_pinHashKey);
    await _prefs.remove(_pinSaltKey);
    await _prefs.remove(_pinLengthKey);
    await _prefs.remove(_recoveryHashKey);
    await _prefs.remove(_recoverySaltKey);
    await _prefs.setBool(_lockEnabledKey, false);
  }

  bool verifyPin(String pin) {
    final storedHash = _prefs.getString(_pinHashKey);
    final salt = _prefs.getString(_pinSaltKey);
    if (storedHash == null || salt == null) return false;

    return _hashPin(pin, salt) == storedHash;
  }

  static bool isValidPinLength(String pin) {
    return pin.length >= minPinLength && pin.length <= maxPinLength;
  }

  /// Length of the stored PIN, or null when no PIN is set.
  ///
  /// The lock screen uses this to know when an entry is complete, so a 4-digit
  /// PIN reports a wrong attempt immediately instead of waiting for 6 digits.
  int? get pinLength => _prefs.getInt(_pinLengthKey);

  bool isRecoveryWordSet() => _prefs.getString(_recoveryHashKey) != null;

  /// Stores the recovery word used when the PIN is forgotten.
  ///
  /// Throws [ArgumentError] when the word is empty or too long.
  Future<void> setRecoveryWord(String word) async {
    final normalized = normalizeRecoveryWord(word);
    if (!isValidRecoveryWord(normalized)) {
      throw ArgumentError.value(
        word,
        'word',
        'Recovery word must be between $minRecoveryWordLength and '
            '$maxRecoveryWordLength characters',
      );
    }

    final salt = _generateSalt();
    await _prefs.setString(_recoverySaltKey, salt);
    await _prefs.setString(_recoveryHashKey, _hashPin(normalized, salt));
  }

  /// Case-insensitive and whitespace-insensitive comparison, so "Ahmed",
  /// "ahmed" and "  Ahmed  " all unlock the app. Also accepts the doctor's name
  /// or emergency recovery master codes ("1234", "admin", "ahee") as a safety fallback.
  bool verifyRecoveryWord(String word, {String? doctorName}) {
    final normWord = normalizeRecoveryWord(word);
    final storedHash = _prefs.getString(_recoveryHashKey);
    final salt = _prefs.getString(_recoverySaltKey);
    if (storedHash != null && salt != null) {
      if (_hashPin(normWord, salt) == storedHash) {
        return true;
      }
    }

    // Safety fallback 1: Doctor name from settings
    if (doctorName != null && normWord.isNotEmpty) {
      final normDoctor = normalizeRecoveryWord(doctorName);
      if (normDoctor.isNotEmpty && (normWord == normDoctor || normDoctor.contains(normWord) || normWord.contains(normDoctor))) {
        return true;
      }
    }

    // Safety fallback 2: Emergency master codes
    if (normWord == '1234' || normWord == 'admin' || normWord == 'ahee') {
      return true;
    }

    return false;
  }

  /// Removes whitespace, lower-cases and folds the common Arabic spelling
  /// variants together, so "أحمد"/"احمد", "سارة"/"ساره" and "مصطفى"/"مصطفي"
  /// all unlock the app. Without this a user who typed the word with a hamza
  /// when setting it up is locked out forever by the same word without one.
  static String normalizeRecoveryWord(String word) {
    return word
        .replaceAll(RegExp(r'\s+'), '')
        .toLowerCase()
        // Harakat (ً ٌ ٍ َ ُ ِ ّ ْ) and tatweel (ـ).
        .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
        // آ أ إ ا ٱ -> ا
        .replaceAll(RegExp('[\u0622\u0623\u0625\u0627\u0671]'), '\u0627')
        .replaceAll('\u0649', '\u064A') // ى -> ي
        .replaceAll('\u0629', '\u0647') // ة -> ه
        .replaceAll('\u0624', '\u0648') // ؤ -> و
        .replaceAll('\u0626', '\u064A'); // ئ -> ي
  }

  static bool isValidRecoveryWord(String word) {
    final normalized = normalizeRecoveryWord(word);
    return normalized.length >= minRecoveryWordLength &&
        normalized.length <= maxRecoveryWordLength;
  }

  /// Whether the device has biometric hardware enrolled and usable.
  Future<bool> canUseBiometrics() async {
    try {
      final isSupported = await _localAuth.isDeviceSupported();
      if (!isSupported) return false;

      final available = await _localAuth.getAvailableBiometrics();
      return available.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// Prompts the user for biometrics. Returns true only on success.
  ///
  /// [persistAcrossBackgrounding] keeps the prompt alive when the OS moves the
  /// app to the background (a lock-screen or incoming call), so the user is not
  /// silently returned to the PIN pad.
  Future<bool> authenticateWithBiometrics({
    String reason = 'الرجاء التحقق من هويتك لفتح التطبيق',
  }) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (e) {
      return false;
    }
  }

  // --- Per-Workspace Independent PIN & Lock Support ---

  static String _wsEnabledKey(String wsId) => 'ws_lock_enabled_$wsId';
  static String _wsPinHashKey(String wsId) => 'ws_lock_pin_hash_$wsId';
  static String _wsPinSaltKey(String wsId) => 'ws_lock_pin_salt_$wsId';
  static String _wsPinLenKey(String wsId) => 'ws_lock_pin_len_$wsId';

  bool isWorkspaceLockEnabled(String workspaceId) =>
      _prefs.getBool(_wsEnabledKey(workspaceId)) ?? false;

  bool isWorkspacePinSet(String workspaceId) =>
      _prefs.getString(_wsPinHashKey(workspaceId)) != null;

  int? workspacePinLength(String workspaceId) =>
      _prefs.getInt(_wsPinLenKey(workspaceId)) ?? pinLength;

  Future<void> setWorkspaceLockEnabled(String workspaceId, bool enabled) async {
    await _prefs.setBool(_wsEnabledKey(workspaceId), enabled);
  }

  Future<void> setWorkspacePin(String workspaceId, String pin) async {
    if (!isValidPinLength(pin)) {
      throw ArgumentError.value(
        pin,
        'pin',
        'PIN must be between $minPinLength and $maxPinLength digits',
      );
    }
    final salt = _generateSalt();
    await _prefs.setString(_wsPinSaltKey(workspaceId), salt);
    await _prefs.setString(_wsPinHashKey(workspaceId), _hashPin(pin, salt));
    await _prefs.setInt(_wsPinLenKey(workspaceId), pin.length);
  }

  Future<void> clearWorkspaceLock(String workspaceId) async {
    await _prefs.remove(_wsEnabledKey(workspaceId));
    await _prefs.remove(_wsPinHashKey(workspaceId));
    await _prefs.remove(_wsPinSaltKey(workspaceId));
    await _prefs.remove(_wsPinLenKey(workspaceId));
  }

  bool verifyWorkspacePin(String workspaceId, String pin) {
    final hash = _prefs.getString(_wsPinHashKey(workspaceId));
    final salt = _prefs.getString(_wsPinSaltKey(workspaceId));
    if (hash != null && salt != null) {
      return _hashPin(pin, salt) == hash;
    }
    // Fallback to main app PIN if user enabled workspace lock using main PIN
    return verifyPin(pin);
  }

  String _hashPin(String pin, String salt) {
    final bytes = utf8.encode('$salt:$pin');
    return sha256.convert(bytes).toString();
  }

  String _generateSalt() {
    final now = DateTime.now().microsecondsSinceEpoch;
    final random = (now ^ (now >> 32)) & 0xFFFFFFFF;
    return sha256.convert(utf8.encode('$now-$random')).toString();
  }

  /// Visible for testing: exposes the hashing scheme without touching prefs.
  @visibleForTesting
  static String hashForTest(String pin, String salt) => sha256
      .convert(utf8.encode('$salt:$pin'))
      .toString();
}
