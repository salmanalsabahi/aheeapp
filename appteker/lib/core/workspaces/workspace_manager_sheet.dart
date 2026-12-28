import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/workspaces/workspace_provider.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';

Future<void> showWorkspaceManagerSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => const _WorkspaceManagerSheet(),
  );
}

class _WorkspaceManagerSheet extends ConsumerWidget {
  const _WorkspaceManagerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(enabledWorkspacesProvider);
    final active = ref.watch(activeWorkspaceProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'تخصيص المساحات الظاهرة',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              'فعّل الأنظمة التي تستخدمها فقط لإبقاء الواجهة مرتبة وسريعة، ويمكنك تعديلها في أي وقت.',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            ...WorkspaceRegistry.all.map((item) {
              final isEnabled = enabled.contains(item.workspace);
              final isLastOne = isEnabled && enabled.length <= 1;
              final isActive = item.workspace == active;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isEnabled
                        ? item.accentColor.withValues(alpha: 0.35)
                        : Colors.grey.withValues(alpha: 0.2),
                  ),
                ),
                child: SwitchListTile(
                  value: isEnabled,
                  activeThumbColor: item.accentColor,
                  secondary: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: item.accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item.icon, color: item.accentColor, size: 20),
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      if (isActive) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: item.accentColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'نشطة',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: item.accentColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    item.subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  onChanged: isLastOne
                      ? (v) {
                          if (!v) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'يجب إبقاء مساحة عمل واحدة مفعّلة على الأقل.',
                                ),
                              ),
                            );
                          }
                        }
                      : (val) => ref
                          .read(enabledWorkspacesProvider.notifier)
                          .toggleWorkspace(item.workspace, val),
                ),
              );
            }),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('تم'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showPrivacyAndAboutDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.verified_user_outlined, color: AppColors.primary),
          SizedBox(width: 8),
          Text('عن التطبيق والخصوصية'),
        ],
      ),
      content: const SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'مُنظّم — منصة متكاملة للوثائق والعيادة والصيدلي وإدارة الوقت.',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
            ),
            SizedBox(height: 10),
            Text(
              '• خصوصية البيانات: جميع بياناتك وسجلات المرضى والوثائق والأدوية تُحفظ محلياً في قاعدة بيانات SQLite مشفّرة الحساب على جهازك ولا تُرفع لأي خادم خارجي بدون اختيارك.',
              style: TextStyle(fontSize: 12.5, height: 1.5),
            ),
            SizedBox(height: 8),
            Text(
              '• النسخ الاحتياطي السحابي: عند تفعيل Google Drive اختيارياً يتم حفظ نسخة خاصة بك فقط داخل مساحة تطبيقك في Drive.',
              style: TextStyle(fontSize: 12.5, height: 1.5),
            ),
            SizedBox(height: 8),
            Text(
              '• الأذونات المستخدمة: الإشعارات والمنبهات الدقيقة لتنبيهات الدواء والوثائق، والبصمة لقفل التطبيق عند تفعيلها، والتقويم عند طلب المزامنة.',
              style: TextStyle(fontSize: 12.5, height: 1.5),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('إغلاق'),
        ),
      ],
    ),
  );
}
