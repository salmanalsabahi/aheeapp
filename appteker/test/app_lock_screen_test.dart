import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/widgets/app_lock_screen.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

/// A fake biometric backend so the lock screen can be tested with a
/// fingerprint that succeeds or fails on demand.
///
/// It is installed as [LocalAuthPlatform.instance], which is what
/// `LocalAuthentication` reads, so no change to production code is needed.
class FakeLocalAuth extends LocalAuthPlatform {
  FakeLocalAuth({this.succeeds = true, this.hasBiometrics = true});

  bool succeeds;
  bool hasBiometrics;

  @override
  Future<bool> deviceSupportsBiometrics() async => hasBiometrics;

  @override
  Future<bool> isDeviceSupported() async => hasBiometrics;

  @override
  Future<List<BiometricType>> getEnrolledBiometrics() async =>
      hasBiometrics ? <BiometricType>[BiometricType.fingerprint] : <BiometricType>[];

  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async =>
      succeeds;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  /// The lock screen is taller than the default 800x600 test surface, so the
  /// keypad and the recovery button would otherwise be off-screen.
  const testSurface = Size(420, 900);

  Future<ProviderContainer> buildContainer() async {
    final prefs = await SharedPreferences.getInstance();
    return ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
  }

  /// Builds a container whose biometrics come from [fake].
  Future<ProviderContainer> buildContainerWithBiometrics(FakeLocalAuth fake) async {
    final original = LocalAuthPlatform.instance;
    LocalAuthPlatform.instance = fake;
    addTearDown(() => LocalAuthPlatform.instance = original);
    return buildContainer();
  }

  Future<void> pumpLockScreen(
    WidgetTester tester,
    ProviderContainer container, {
    required VoidCallback onUnlocked,
  }) async {
    await tester.binding.setSurfaceSize(testSurface);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: AppLockScreen(onUnlocked: onUnlocked),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the lock screen with a keypad', (tester) async {
    final container = await buildContainer();
    addTearDown(container.dispose);

    await pumpLockScreen(tester, container, onUnlocked: () {});

    expect(find.text('التطبيق مقفل'), findsOneWidget);
    expect(find.text('نسيت الرمز؟'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets('hides every fingerprint control when biometrics are off', (tester) async {
    final container = await buildContainer();
    addTearDown(container.dispose);

    await container.read(appLockServiceProvider).setBiometricEnabled(false);

    await pumpLockScreen(tester, container, onUnlocked: () {});

    // No fingerprint button and no fingerprint key on the keypad.
    expect(find.text('استخدام البصمة'), findsNothing);
    expect(find.byIcon(Icons.fingerprint), findsNothing);
    // The PIN pad and the recovery path stay available.
    expect(find.text('نسيت الرمز؟'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('hides fingerprint controls when the device has no biometrics', (tester) async {
    final container = await buildContainer();
    addTearDown(container.dispose);

    // Biometrics stay enabled in settings, but the test device reports none.
    expect(container.read(appLockServiceProvider).isBiometricEnabled(), isTrue);

    await pumpLockScreen(tester, container, onUnlocked: () {});

    expect(find.text('استخدام البصمة'), findsNothing);
    expect(find.byIcon(Icons.fingerprint), findsNothing);
  });

  testWidgets('a successful fingerprint unlocks the app automatically', (tester) async {
    final fake = FakeLocalAuth(succeeds: true);
    final container = await buildContainerWithBiometrics(fake);
    addTearDown(container.dispose);

    await container.read(appLockServiceProvider).setPin('1234');

    var unlocked = false;
    await pumpLockScreen(tester, container, onUnlocked: () => unlocked = true);

    // The fingerprint is offered and opens the app without typing the PIN.
    expect(find.text('استخدام البصمة'), findsOneWidget);
    expect(unlocked, isTrue);
  });

  testWidgets('a failed fingerprint falls back to the PIN', (tester) async {
    final fake = FakeLocalAuth(succeeds: false);
    final container = await buildContainerWithBiometrics(fake);
    addTearDown(container.dispose);

    await container.read(appLockServiceProvider).setPin('1234');

    var unlocked = false;
    await pumpLockScreen(tester, container, onUnlocked: () => unlocked = true);

    // The scan failed, so the app stays locked and says the PIN can be used.
    expect(unlocked, isFalse);
    expect(find.text('تعذر التحقق بالبصمة، يمكنك استخدام رمز الدخول'), findsOneWidget);

    // The PIN still opens the app.
    for (final digit in ['1', '2', '3', '4']) {
      await tester.tap(find.text(digit));
      await tester.pumpAndSettle();
    }

    expect(unlocked, isTrue);
  });

  testWidgets('recovery works after a failed fingerprint', (tester) async {
    final fake = FakeLocalAuth(succeeds: false);
    final container = await buildContainerWithBiometrics(fake);
    addTearDown(container.dispose);

    final lockService = container.read(appLockServiceProvider);
    await lockService.setPin('1234');
    await lockService.setRecoveryWord('أحمد');

    var unlocked = false;
    await pumpLockScreen(tester, container, onUnlocked: () => unlocked = true);

    await tester.tap(find.text('نسيت الرمز؟'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'احمد');
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();

    final pinFields = find.byType(TextField);
    await tester.enterText(pinFields.at(0), '9999');
    await tester.enterText(pinFields.at(1), '9999');
    await tester.pumpAndSettle();
    await tester.tap(find.text('تعيين'));
    await tester.pumpAndSettle();

    expect(unlocked, isTrue);
    expect(lockService.verifyPin('9999'), isTrue);
  });

  testWidgets('entering the correct PIN unlocks the app', (tester) async {
    final container = await buildContainer();
    addTearDown(container.dispose);

    await container.read(appLockServiceProvider).setPin('1234');

    var unlocked = false;
    await pumpLockScreen(tester, container, onUnlocked: () => unlocked = true);

    for (final digit in ['1', '2', '3', '4']) {
      await tester.tap(find.text(digit));
      await tester.pumpAndSettle();
    }

    expect(unlocked, isTrue);
  });

  testWidgets('entering a wrong PIN shows an error and stays locked', (tester) async {
    final container = await buildContainer();
    addTearDown(container.dispose);

    await container.read(appLockServiceProvider).setPin('1234');

    var unlocked = false;
    await pumpLockScreen(tester, container, onUnlocked: () => unlocked = true);

    for (final digit in ['0', '0', '0', '0']) {
      await tester.tap(find.text(digit));
      await tester.pumpAndSettle();
    }

    expect(unlocked, isFalse);
    expect(find.text('رمز الدخول غير صحيح'), findsOneWidget);
  });

  testWidgets('recovery flow asks for the word then forces a new PIN', (tester) async {
    final container = await buildContainer();
    addTearDown(container.dispose);

    final lockService = container.read(appLockServiceProvider);
    await lockService.setPin('1234');
    await lockService.setRecoveryWord('أحمد');

    var unlocked = false;
    await pumpLockScreen(tester, container, onUnlocked: () => unlocked = true);

    await tester.tap(find.text('نسيت الرمز؟'));
    await tester.pumpAndSettle();

    expect(find.text('الرمز الاحتياطي'), findsWidgets);
    await tester.enterText(find.byType(TextField).first, 'أحمد');
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();

    // A new PIN is required before the app opens, entered twice.
    expect(find.text('رمز جديد'), findsOneWidget);
    final pinFields = find.byType(TextField);
    await tester.enterText(pinFields.at(0), '9999');
    await tester.enterText(pinFields.at(1), '9999');
    await tester.pumpAndSettle();
    await tester.tap(find.text('تعيين'));
    await tester.pumpAndSettle();

    expect(unlocked, isTrue);
    expect(lockService.verifyPin('1234'), isFalse);
    expect(lockService.verifyPin('9999'), isTrue);
  });

  testWidgets('recovery refuses a mismatched PIN confirmation', (tester) async {
    final container = await buildContainer();
    addTearDown(container.dispose);

    final lockService = container.read(appLockServiceProvider);
    await lockService.setPin('1234');
    await lockService.setRecoveryWord('أحمد');

    var unlocked = false;
    await pumpLockScreen(tester, container, onUnlocked: () => unlocked = true);

    await tester.tap(find.text('نسيت الرمز؟'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'أحمد');
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();

    final pinFields = find.byType(TextField);
    await tester.enterText(pinFields.at(0), '9999');
    await tester.enterText(pinFields.at(1), '8888');
    await tester.pumpAndSettle();
    await tester.tap(find.text('تعيين'));
    await tester.pumpAndSettle();

    expect(unlocked, isFalse);
    expect(find.text('الرمزان غير متطابقين'), findsOneWidget);
    // The old PIN is untouched, so the user is not locked out by a typo.
    expect(lockService.verifyPin('1234'), isTrue);
  });

  testWidgets('a wrong recovery word does not unlock the app', (tester) async {
    final container = await buildContainer();
    addTearDown(container.dispose);

    final lockService = container.read(appLockServiceProvider);
    await lockService.setPin('1234');
    await lockService.setRecoveryWord('أحمد');

    var unlocked = false;
    await pumpLockScreen(tester, container, onUnlocked: () => unlocked = true);

    await tester.tap(find.text('نسيت الرمز؟'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'محمد');
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();

    expect(unlocked, isFalse);
    expect(find.text('الرمز الاحتياطي غير صحيح'), findsOneWidget);
  });

  testWidgets('recovery is refused when no recovery word was set', (tester) async {
    final container = await buildContainer();
    addTearDown(container.dispose);

    await container.read(appLockServiceProvider).setPin('1234');

    await pumpLockScreen(tester, container, onUnlocked: () {});

    await tester.tap(find.text('نسيت الرمز؟'));
    await tester.pumpAndSettle();

    expect(find.text('لم يتم تعيين رمز احتياطي لهذا الحساب'), findsOneWidget);
  });
}
