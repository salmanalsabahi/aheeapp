import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    final msg = details.exceptionAsString();
    final ctxDesc = details.context?.toDescription() ?? '';
    final fullReport = ctxDesc.isNotEmpty ? '$msg\n\nContext: $ctxDesc' : msg;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: const Color(0xFFF8FAFC),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 420),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFFDC2626).withValues(alpha: 0.25),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDC2626).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.error_outline_rounded,
                          size: 32,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'حدث خطأ غير متوقع في هذه الواجهة',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'بياناتك محفوظة بأمان. يمكنك نسخ تفاصيل الخطأ أدناه أو العودة:',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF475569),
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 190),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: SingleChildScrollView(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            fullReport,
                            style: const TextStyle(
                              fontSize: 11.5,
                              height: 1.4,
                              color: Color(0xFF1E293B),
                              fontFamily: 'monospace',
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: fullReport));
                            },
                            icon: const Icon(Icons.copy_rounded, size: 17),
                            label: const Text('نسخ التفاصيل'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () {
                              final nav = navigatorKey.currentState;
                              if (nav != null && nav.canPop()) {
                                nav.pop();
                              }
                            },
                            icon: const Icon(Icons.arrow_back_rounded, size: 17),
                            label: const Text('رجوع'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
