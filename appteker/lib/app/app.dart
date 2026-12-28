import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/app_theme.dart';
import '../core/providers/theme_provider.dart';
import '../core/providers/app_lock_state_provider.dart';
import '../core/widgets/app_lock_screen.dart';
import '../features/auth/presentation/providers/auth_provider.dart';
import 'routes.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final hasSignedInUser = ref.read(authProvider).asData?.value != null;
    if (!hasSignedInUser) return;

    final notifier = ref.read(appLockStateProvider.notifier);

    if (state == AppLifecycleState.resumed) {
      // Only re-arm when the app was away longer than the grace period, so
      // pulling down the notification shade or opening the recent-apps list
      // does not ask for the fingerprint every time.
      notifier.onResumed();
      return;
    }

    // Any other state means the app is no longer visible. Remember when that
    // happened instead of locking straight away.
    notifier.onBackgrounded();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);
    final isLocked = ref.watch(appLockStateProvider);
    final hasSignedInUser = ref.watch(authProvider).asData?.value != null;

    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'مُنظّم — وثائقي وعيادتي',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('ar'),
      ],
      locale: const Locale('ar'),
      builder: (context, child) {
        if (!isLocked || !hasSignedInUser) {
          return child ?? const SizedBox.shrink();
        }

        return Navigator(
          onGenerateRoute: (_) => MaterialPageRoute(
            builder: (_) => AppLockScreen(
              onUnlocked: () => ref.read(appLockStateProvider.notifier).unlock(),
            ),
          ),
        );
      },
      initialRoute: AppRoutes.home,
      onGenerateRoute: AppRoutes.generateRoute,
    );
  }
}
