import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/core/providers/app_lock_state_provider.dart';
import 'package:aheeapp/core/theme/app_colors.dart';

/// Asks the user to confirm leaving the app.
///
/// On confirmation the lock is armed immediately, so returning to the app
/// always requires authentication even if it happens within the grace period.
Future<bool?> showExitConfirmationDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      actionsPadding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.statusExpired.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.exit_to_app_rounded,
              color: AppColors.statusExpired,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'تأكيد الخروج',
            style: Theme.of(dialogContext).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      content: const Text(
        'هل أنت متأكد من رغبتك في الخروج من التطبيق؟',
        style: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 15,
          height: 1.4,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text(
            'إلغاء',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Consumer(
          builder: (context, ref, _) => ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusExpired,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            onPressed: () {
              // Leaving on purpose: re-arm the lock now, bypassing the grace
              // period, so the next open always asks to authenticate.
              ref.read(appLockStateProvider.notifier).lockImmediately();
              Navigator.of(dialogContext).pop(true);
              SystemNavigator.pop();
            },
            child: const Text(
              'خروج',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    ),
  );
}
