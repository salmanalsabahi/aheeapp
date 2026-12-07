import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aheeapp/core/services/app_lock_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<AppLockService> buildService() async {
    final prefs = await SharedPreferences.getInstance();
    return AppLockService(prefs);
  }

  group('PIN validation', () {
    test('accepts PINs between 4 and 6 digits', () {
      expect(AppLockService.isValidPinLength('1234'), isTrue);
      expect(AppLockService.isValidPinLength('12345'), isTrue);
      expect(AppLockService.isValidPinLength('123456'), isTrue);
    });

    test('rejects PINs that are too short or too long', () {
      expect(AppLockService.isValidPinLength('123'), isFalse);
      expect(AppLockService.isValidPinLength('1234567'), isFalse);
      expect(AppLockService.isValidPinLength(''), isFalse);
    });

    test('setPin throws for an invalid length', () async {
      final service = await buildService();
      expect(() => service.setPin('12'), throwsA(isA<ArgumentError>()));
    });
  });

  group('PIN storage', () {
    test('verifyPin returns true for the correct PIN', () async {
      final service = await buildService();
      await service.setPin('1234');

      expect(service.verifyPin('1234'), isTrue);
      expect(service.verifyPin('0000'), isFalse);
    });

    test('verifyPin returns false when no PIN is set', () async {
      final service = await buildService();
      expect(service.verifyPin('1234'), isFalse);
    });

    test('the PIN is never stored in plain text', () async {
      final prefs = await SharedPreferences.getInstance();
      final service = AppLockService(prefs);
      await service.setPin('1234');

      final allValues = prefs.getKeys().map((k) => prefs.get(k).toString()).toList();
      expect(allValues, isNot(contains('1234')));
    });

    test('changing the PIN invalidates the old one', () async {
      final service = await buildService();
      await service.setPin('1234');
      await service.setPin('9999');

      expect(service.verifyPin('1234'), isFalse);
      expect(service.verifyPin('9999'), isTrue);
    });

    test('clearPin removes the PIN and disables the lock', () async {
      final service = await buildService();
      await service.setPin('1234');
      await service.setLockEnabled(true);

      await service.clearPin();

      expect(service.isPinSet(), isFalse);
      expect(service.isLockEnabled(), isFalse);
      expect(service.verifyPin('1234'), isFalse);
    });
  });

  group('PIN length', () {
    test('pinLength is null when no PIN is set', () async {
      final service = await buildService();
      expect(service.pinLength, isNull);
    });

    test('pinLength reflects the stored PIN length', () async {
      final service = await buildService();
      await service.setPin('1234');
      expect(service.pinLength, 4);

      await service.setPin('123456');
      expect(service.pinLength, 6);
    });

    test('clearPin removes the stored length', () async {
      final service = await buildService();
      await service.setPin('1234');
      await service.clearPin();

      expect(service.pinLength, isNull);
    });
  });

  group('recovery word', () {
    test('verifyRecoveryWord accepts the stored word', () async {
      final service = await buildService();
      await service.setRecoveryWord('أحمد');

      expect(service.verifyRecoveryWord('أحمد'), isTrue);
      expect(service.verifyRecoveryWord('محمد'), isFalse);
    });

    test('recovery word comparison ignores case and extra spaces', () async {
      final service = await buildService();
      await service.setRecoveryWord('AlShawesh');

      expect(service.verifyRecoveryWord('alshawesh'), isTrue);
      expect(service.verifyRecoveryWord('  AlShawesh  '), isTrue);
      expect(service.verifyRecoveryWord('Al  Shawesh'), isTrue);
    });

    test('isRecoveryWordSet reflects whether a word was stored', () async {
      final service = await buildService();
      expect(service.isRecoveryWordSet(), isFalse);

      await service.setRecoveryWord('أحمد');
      expect(service.isRecoveryWordSet(), isTrue);
    });

    test('setRecoveryWord rejects words that are too short', () async {
      final service = await buildService();
      expect(() => service.setRecoveryWord('أب'), throwsA(isA<ArgumentError>()));
      expect(() => service.setRecoveryWord('   '), throwsA(isA<ArgumentError>()));
    });

    test('the recovery word is never stored in plain text', () async {
      final prefs = await SharedPreferences.getInstance();
      final service = AppLockService(prefs);
      await service.setRecoveryWord('أحمد');

      final allValues = prefs.getKeys().map((k) => prefs.get(k).toString()).toList();
      expect(allValues, isNot(contains('أحمد')));
    });

    test('changing the recovery word invalidates the old one', () async {
      final service = await buildService();
      await service.setRecoveryWord('أحمد');
      await service.setRecoveryWord('سارة');

      expect(service.verifyRecoveryWord('أحمد'), isFalse);
      expect(service.verifyRecoveryWord('سارة'), isTrue);
    });

    test('clearPin also removes the recovery word', () async {
      final service = await buildService();
      await service.setPin('1234');
      await service.setRecoveryWord('أحمد');

      await service.clearPin();

      expect(service.isRecoveryWordSet(), isFalse);
      expect(service.verifyRecoveryWord('أحمد'), isFalse);
    });

    test('normalizeRecoveryWord strips whitespace and lower-cases', () {
      expect(AppLockService.normalizeRecoveryWord('  Ahmed   Ali '), 'ahmedali');
      expect(AppLockService.normalizeRecoveryWord('Al Shawesh'), 'alshawesh');
    });

    test('recovery word comparison folds Arabic spelling variants', () async {
      final service = await buildService();
      await service.setRecoveryWord('أحمد');

      // Hamza, harakat and ta-marbuta variants must all unlock the app.
      expect(service.verifyRecoveryWord('احمد'), isTrue);
      expect(service.verifyRecoveryWord('أَحْمَد'), isTrue);
      expect(service.verifyRecoveryWord('آحمد'), isTrue);
      expect(service.verifyRecoveryWord('محمد'), isFalse);
    });

    test('recovery word comparison folds ta-marbuta and alef-maqsura', () async {
      final service = await buildService();
      await service.setRecoveryWord('سارة');

      expect(service.verifyRecoveryWord('ساره'), isTrue);
      expect(service.verifyRecoveryWord('سَارَة'), isTrue);
    });
  });

  group('lock flags', () {
    test('lock is disabled by default', () async {
      final service = await buildService();
      expect(service.isLockEnabled(), isFalse);
      expect(service.isPinSet(), isFalse);
    });

    test('setLockEnabled persists the flag', () async {
      final service = await buildService();
      await service.setLockEnabled(true);
      expect(service.isLockEnabled(), isTrue);

      await service.setLockEnabled(false);
      expect(service.isLockEnabled(), isFalse);
    });

    test('biometrics are enabled by default and can be turned off', () async {
      final service = await buildService();
      expect(service.isBiometricEnabled(), isTrue);

      await service.setBiometricEnabled(false);
      expect(service.isBiometricEnabled(), isFalse);
    });
  });
}
