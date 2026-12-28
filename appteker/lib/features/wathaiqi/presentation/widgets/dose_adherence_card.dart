import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/dose_tracker_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_document_details_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

bool isMedicationOrDailyDoc(WathaiqiDocument doc) =>
    doc.category == WathaiqiCategory.health ||
    doc.recurrence == WathaiqiRecurrence.daily;

class DailyDosesOverviewSection extends ConsumerWidget {
  final List<WathaiqiDocument> documents;
  final WathaiqiSettings settings;

  const DailyDosesOverviewSection({
    super.key,
    required this.documents,
    required this.settings,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meds = documents.where(isMedicationOrDailyDoc).toList();
    if (meds.isEmpty) return const SizedBox.shrink();

    final tracker = ref.watch(doseTrackerProvider);
    final takenTodayCount =
        meds.where((d) => tracker.isTakenToday(d.id)).length;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.statusActive.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.statusActive.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.medication_liquid_outlined,
                  color: AppColors.statusActive,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'متتبع جرعات اليوم والالتزام',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(
                      'تم أخذ $takenTodayCount من أصل ${meds.length} اليوم',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...meds.take(5).map((doc) {
            final takenToday = tracker.isTakenToday(doc.id);
            final streak = tracker.streakDays(doc.id);
            final last7 = tracker.last7DaysStatus(doc.id);
            final timeStr = doc.hasCustomReminderTime
                ? doc.reminderTime
                : settings.formattedAlarm24;

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: takenToday
                    ? AppColors.statusActive.withValues(alpha: 0.08)
                    : Theme.of(context).scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: takenToday
                      ? AppColors.statusActive.withValues(alpha: 0.4)
                      : Colors.grey.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              WathaiqiDocumentDetailsScreen(documentId: doc.id),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              decoration: takenToday
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Text(
                                'الساعة $timeStr${streak > 0 ? ' · سلسلة $streakي' : ''}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              ...last7.map(
                                (ok) => Container(
                                  width: 7,
                                  height: 7,
                                  margin: const EdgeInsets.only(left: 3),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: ok
                                        ? AppColors.statusActive
                                        : Colors.grey.withValues(alpha: 0.28),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => ref
                        .read(doseTrackerProvider.notifier)
                        .toggleTakenToday(doc.id),
                    style: FilledButton.styleFrom(
                      backgroundColor: takenToday
                          ? AppColors.statusActive
                          : wathaiqiPrimaryColor.withValues(alpha: 0.12),
                      foregroundColor:
                          takenToday ? Colors.white : wathaiqiPrimaryColor,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                    ),
                    icon: Icon(
                      takenToday
                          ? Icons.check_circle_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 16,
                    ),
                    label: Text(
                      takenToday ? 'تم الأخذ' : 'تأكيد الجرعة',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class DocumentDoseTrackerCard extends ConsumerWidget {
  final WathaiqiDocument doc;

  const DocumentDoseTrackerCard({super.key, required this.doc});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isMedicationOrDailyDoc(doc)) return const SizedBox.shrink();

    final tracker = ref.watch(doseTrackerProvider);
    final takenToday = tracker.isTakenToday(doc.id);
    final streak = tracker.streakDays(doc.id);
    final percent = tracker.adherencePercent7Days(doc.id);
    final last7 = tracker.last7DaysStatus(doc.id);
    final now = DateTime.now();

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(top: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: AppColors.statusActive.withValues(alpha: 0.35),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.track_changes_outlined,
                  color: AppColors.statusActive,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'سجل الالتزام بالجرعات (آخر 7 أيام)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                Text(
                  '$percent%${streak > 0 ? ' · 🔥 $streakي' : ''}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                    color: AppColors.statusActive,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(7, (idx) {
                final day = DateTime(now.year, now.month, now.day)
                    .subtract(Duration(days: 6 - idx));
                final ok = last7[idx];
                return Column(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: ok
                          ? AppColors.statusActive
                          : Colors.grey.withValues(alpha: 0.16),
                      child: Icon(
                        ok ? Icons.check : Icons.remove,
                        size: 15,
                        color: ok ? Colors.white : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${day.day}/${day.month}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                );
              }),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () =>
                  ref.read(doseTrackerProvider.notifier).toggleTakenToday(doc.id),
              style: FilledButton.styleFrom(
                backgroundColor:
                    takenToday ? AppColors.statusActive : wathaiqiPrimaryColor,
              ),
              icon: Icon(
                takenToday
                    ? Icons.check_circle_rounded
                    : Icons.medication_outlined,
              ),
              label: Text(
                takenToday
                    ? 'تم أخذ جرعة اليوم ✓ (اضغط للتراجع)'
                    : 'تسجيل أخذ جرعة اليوم',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
