import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app/app.dart';
import 'core/services/local_notification_service.dart';
import 'core/services/in_memory_shared_preferences.dart';
import 'core/providers/service_providers.dart';
import 'features/settings/presentation/providers/settings_provider.dart';

void main() {
  // Any error outside the Flutter framework (async gaps, plugin failures) is
  // reported instead of silently killing the app.
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // Replaces the default red error screen with a readable message.
      ErrorWidget.builder = (FlutterErrorDetails details) => _AppErrorWidget(details);

      // Flutter framework errors (build/layout/paint) are logged, not fatal.
      FlutterError.onError = (details) {
        FlutterError.presentError(details);
      };

      final prefs = await _loadPreferencesSafely();

      await _initNotificationsSafely();

      runApp(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: const MyApp(),
        ),
      );

      // Automatic snapshot after the first frame, so startup stays responsive.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_runAutoBackup(prefs));
      });
    },
    (error, stack) {
      debugPrint('Unhandled error: $error');
      debugPrint('$stack');
    },
  );
}

/// SharedPreferences is required for settings and the app lock. If it fails we
/// fall back to an in-memory store so the app still opens instead of showing a
/// blank screen.
Future<SharedPreferences> _loadPreferencesSafely() async {
  try {
    return await SharedPreferences.getInstance();
  } catch (e, stack) {
    debugPrint('SharedPreferences failed, using memory fallback: $e');
    debugPrint('$stack');
    return InMemorySharedPreferences();
  }
}

/// Notification setup must never block startup: a plugin failure would
/// otherwise leave the user on a blank screen.
Future<void> _initNotificationsSafely() async {
  try {
    await LocalNotificationService().init(navigatorKey);
  } catch (e, stack) {
    debugPrint('Notification init failed: $e');
    debugPrint('$stack');
  }
}

/// Writes a rolling automatic snapshot using a throwaway container, so a
/// backup failure can never affect the running app.
Future<void> _runAutoBackup(SharedPreferences prefs) async {
  try {
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    try {
      final backupService = container.read(backupServiceProvider);
      await backupService.createAutoSnapshot();
    } finally {
      container.dispose();
    }
  } catch (e, stack) {
    debugPrint('Auto backup failed: $e');
    debugPrint('$stack');
  }
}

class _AppErrorWidget extends StatelessWidget {
  final FlutterErrorDetails details;

  const _AppErrorWidget(this.details);

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
              const SizedBox(height: 16),
              const Text(
                'حدث خطأ غير متوقع',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                details.exceptionAsString(),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
