import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/wathaiqi/data/device_calendar_bridge.dart';
import 'package:aheeapp/features/wathaiqi/data/hijri_converter.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_document_details_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

class WathaiqiCalendarScreen extends ConsumerStatefulWidget {
  const WathaiqiCalendarScreen({super.key});

  @override
  ConsumerState<WathaiqiCalendarScreen> createState() =>
      _WathaiqiCalendarScreenState();
}

class _WathaiqiCalendarScreenState
    extends ConsumerState<WathaiqiCalendarScreen> {
  late int _viewYear;
  late int _viewMonth;
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _viewYear = now.year;
    _viewMonth = now.month;
  }

  void _prevMonth() {
    setState(() {
      _selectedDay = null;
      if (_viewMonth == 1) {
        _viewYear--;
        _viewMonth = 12;
      } else {
        _viewMonth--;
      }
    });
  }

  void _nextMonth() {
    setState(() {
      _selectedDay = null;
      if (_viewMonth == 12) {
        _viewYear++;
        _viewMonth = 1;
      } else {
        _viewMonth++;
      }
    });
  }

  void _goToday() {
    final now = DateTime.now();
    setState(() {
      _viewYear = now.year;
      _viewMonth = now.month;
      _selectedDay = null;
    });
  }

  Future<void> _addSingleToDeviceCalendar(
    WathaiqiDocument doc,
    WathaiqiSettings settings,
  ) async {
    final ok = await DeviceCalendarBridge.insertEventInDeviceCalendar(
      doc,
      settings,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر فتح تقويم الجهاز على هذا الهاتف.'),
        ),
      );
    }
  }

  Future<void> _openCalendarSyncSheet(
    List<WathaiqiDocument> documents,
    WathaiqiSettings settings,
  ) async {
    final sorted = [...documents]
      ..sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
    final focusDate = _selectedDay ?? DateTime(_viewYear, _viewMonth, 1);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollController) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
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
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(
                      Icons.event_available_outlined,
                      color: wathaiqiPrimaryColor,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'مزامنة وتفعيل التذكير في تقويم الجهاز',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.5,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'افتح تقويم جوالك مباشرة لحفظ الموعد وتفعيل منبّه التقويم فيه، أو صدّر كل المواعيد دفعة واحدة.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final ok =
                              await DeviceCalendarBridge.openDeviceCalendar(
                            focusDate: focusDate,
                          );
                          if (!ok && mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('تعذر فتح تطبيق التقويم.'),
                              ),
                            );
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: wathaiqiPrimaryColor,
                          side: const BorderSide(color: wathaiqiPrimaryColor),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        icon: const Icon(Icons.calendar_today_outlined, size: 18),
                        label: const Text(
                          'فتح تقويم الجهاز',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (documents.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            Navigator.of(ctx).pop();
                            final ok = await DeviceCalendarBridge
                                .openAllEventsInDeviceCalendar(
                              documents,
                              settings,
                            );
                            if (!ok && mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('تعذر فتح ملف التقويم.'),
                                ),
                              );
                            }
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: wathaiqiPrimaryColor,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          icon: const Icon(Icons.sync, size: 18),
                          label: const Text(
                            'استيراد الكل للتقويم',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 1),
                const SizedBox(height: 10),
                const Text(
                  'أضف أي موعد مباشرة إلى تقويم الجهاز (لتعديل المنبّه وحفظه):',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: sorted.isEmpty
                      ? const Center(
                          child: Text(
                            'لا توجد مواعيد أو وثائق مسجلة حالياً.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          itemCount: sorted.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final doc = sorted[index];
                            final timeLabel = doc.hasCustomReminderTime
                                ? doc.reminderTime
                                : settings.formattedAlarm24;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.grey.withValues(alpha: 0.22),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    doc.category.icon,
                                    size: 20,
                                    color: wathaiqiPrimaryColor,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          doc.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                        Text(
                                          '${WathaiqiDocument.formatIsoDate(doc.expiryDate)} · الساعة $timeLabel · ${doc.holder}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton.tonalIcon(
                                    onPressed: () {
                                      Navigator.of(ctx).pop();
                                      _addSingleToDeviceCalendar(doc, settings);
                                    },
                                    style: FilledButton.styleFrom(
                                      backgroundColor: wathaiqiPrimaryColor
                                          .withValues(alpha: 0.12),
                                      foregroundColor: wathaiqiPrimaryColor,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.notification_add_outlined,
                                      size: 16,
                                    ),
                                    label: const Text(
                                      'أضف للتقويم',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                if (documents.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  TextButton.icon(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await DeviceCalendarBridge.shareIcsFile(
                        documents,
                        settings,
                      );
                    },
                    icon: const Icon(Icons.share_outlined, size: 16),
                    label: const Text(
                      'مشاركة ملف التقويم (.ics) لجهاز آخر',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(wathaiqiDocumentsProvider);
    final settings = ref.watch(wathaiqiSettingsProvider);
    final today = DateTime.now();
    final todayIso = WathaiqiDocument.formatIsoDate(today);

    return Scaffold(
      appBar: AppBar(
        title: const Text('التقويم الشهري'),
        actions: [
          IconButton(
            tooltip: 'مزامنة مع تقويم الجهاز',
            icon: const Icon(
              Icons.event_available_outlined,
              color: wathaiqiPrimaryColor,
            ),
            onPressed: () {
              final docs = docsAsync.asData?.value ?? [];
              _openCalendarSyncSheet(docs, settings);
            },
          ),
        ],
      ),
      body: docsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: wathaiqiPrimaryColor),
        ),
        error: (_, _) => const Center(child: Text('تعذر تحميل التقويم')),
        data: (documents) {
          final docsByDate = <String, List<WathaiqiDocument>>{};
          for (final d in documents) {
            final key = WathaiqiDocument.formatIsoDate(d.expiryDate);
            docsByDate.putIfAbsent(key, () => []).add(d);
          }

          final firstOfMonth = DateTime(_viewYear, _viewMonth, 1);
          // Sunday = 0 ... Saturday = 6
          final startWeekday = firstOfMonth.weekday % 7;
          final gridStart = firstOfMonth.subtract(Duration(days: startWeekday));
          final cells = List<DateTime>.generate(
            42,
            (i) => DateTime(gridStart.year, gridStart.month, gridStart.day + i),
          );

          final monthPrefix =
              '$_viewYear-${_viewMonth.toString().padLeft(2, '0')}';
          final sideDocs = _selectedDay != null
              ? (docsByDate[WathaiqiDocument.formatIsoDate(_selectedDay!)] ?? [])
              : documents
                  .where(
                    (d) => WathaiqiDocument.formatIsoDate(d.expiryDate)
                        .startsWith(monthPrefix),
                  )
                  .toList();

          return ListView(
            padding: AppSpacing.edgeInsetsAll16,
            children: [
              // Month Header Card
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: _prevMonth,
                            padding: const EdgeInsets.all(6),
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.chevron_right),
                            tooltip: 'الشهر السابق',
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '${arabicMonths[_viewMonth - 1]} $_viewYear',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (settings.showHijriDates)
                                  Text(
                                    formatHijriMonthSpan(_viewYear, _viewMonth),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: wathaiqiPrimaryColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _goToday,
                            style: TextButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              minimumSize: const Size(0, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'اليوم',
                              style: TextStyle(color: wathaiqiPrimaryColor),
                            ),
                          ),
                          IconButton(
                            onPressed: _nextMonth,
                            padding: const EdgeInsets.all(6),
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.chevron_left),
                            tooltip: 'الشهر التالي',
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),

                    // Weekday Names
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: arabicWeekdaysShort
                            .map(
                              (day) => Expanded(
                                child: Text(
                                  day,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),

                    // 6x7 Calendar Grid
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: cells.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        childAspectRatio: 0.72,
                      ),
                      itemBuilder: (context, index) {
                        final cellDate = cells[index];
                        final iso = WathaiqiDocument.formatIsoDate(cellDate);
                        final inMonth = cellDate.month == _viewMonth;
                        final isToday = iso == todayIso;
                        final isSelected = _selectedDay != null &&
                            WathaiqiDocument.formatIsoDate(_selectedDay!) ==
                                iso;
                        final dayDocs = docsByDate[iso] ?? const [];
                        final hijri = gregorianToHijri(cellDate);

                        return InkWell(
                          onTap: () => setState(() {
                            _selectedDay = isSelected ? null : cellDate;
                          }),
                          child: Container(
                            margin: const EdgeInsets.all(2),
                            padding: const EdgeInsets.symmetric(
                              vertical: 4,
                              horizontal: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isToday
                                  ? wathaiqiPrimaryColor.withValues(alpha: 0.14)
                                  : isSelected
                                      ? wathaiqiPrimaryColor
                                          .withValues(alpha: 0.08)
                                      : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: isSelected
                                  ? Border.all(
                                      color: wathaiqiPrimaryColor,
                                      width: 1.5,
                                    )
                                  : null,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '${cellDate.day}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: isToday
                                          ? FontWeight.bold
                                          : FontWeight.w600,
                                      color: !inMonth
                                          ? Colors.grey.withValues(alpha: 0.45)
                                          : isToday
                                              ? wathaiqiPrimaryColor
                                              : null,
                                    ),
                                  ),
                                  if (settings.showHijriDates)
                                    Text(
                                      '${hijri.day}',
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: inMonth
                                            ? AppColors.textSecondary
                                            : Colors.grey
                                                .withValues(alpha: 0.35),
                                      ),
                                    ),
                                  const SizedBox(height: 2),
                                  if (dayDocs.isNotEmpty)
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: dayDocs.take(3).map((d) {
                                        final st = d.statusWithThreshold(
                                          settings.urgentThresholdDays,
                                        );
                                        final dotColor = switch (st) {
                                          WathaiqiStatus.expired ||
                                          WathaiqiStatus.urgent =>
                                            AppColors.statusExpired,
                                          WathaiqiStatus.warning =>
                                            AppColors.statusEndingSoon,
                                          WathaiqiStatus.safe =>
                                            AppColors.statusActive,
                                        };
                                        return Container(
                                          width: 5,
                                          height: 5,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: dotColor,
                                            shape: BoxShape.circle,
                                          ),
                                        );
                                      }).toList(),
                                    )
                                  else
                                    const SizedBox(height: 5),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.s16),

              // Device Calendar Sync Action Buttons
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: FilledButton.icon(
                      onPressed: () =>
                          _openCalendarSyncSheet(documents, settings),
                      style: FilledButton.styleFrom(
                        backgroundColor: wathaiqiPrimaryColor,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.sync, size: 18),
                      label: const Text(
                        'مزامنة وتفعيل التذكير بالتقويم',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final ok =
                            await DeviceCalendarBridge.openDeviceCalendar(
                          focusDate:
                              _selectedDay ?? DateTime(_viewYear, _viewMonth, 1),
                        );
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('تعذر فتح تقويم الجهاز.'),
                            ),
                          );
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: wathaiqiPrimaryColor,
                        side: const BorderSide(color: wathaiqiPrimaryColor),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.calendar_month_outlined, size: 18),
                      label: const Text(
                        'تقويم الجهاز',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.s20),

              // Side / Bottom List for Selected Day or Current Month
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _selectedDay != null
                          ? 'استحقاقات ${WathaiqiDocument.formatIsoDate(_selectedDay!)}'
                              '${settings.showHijriDates ? ' · ${gregorianToHijri(_selectedDay!).formatArabic()}' : ''}'
                          : 'استحقاقات ${arabicMonths[_viewMonth - 1]} $_viewYear',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  if (_selectedDay != null)
                    TextButton(
                      onPressed: () => setState(() => _selectedDay = null),
                      child: const Text(
                        'عرض الشهر كاملاً',
                        style: TextStyle(color: wathaiqiPrimaryColor),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (sideDocs.isEmpty)
                const Card(
                  elevation: 0,
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'لا توجد استحقاقات أو مواعيد في هذا النطاق.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                ...sideDocs.map((doc) {
                  final st =
                      doc.statusWithThreshold(settings.urgentThresholdDays);
                  final color = switch (st) {
                    WathaiqiStatus.expired ||
                    WathaiqiStatus.urgent =>
                      AppColors.statusExpired,
                    WathaiqiStatus.warning => AppColors.statusEndingSoon,
                    WathaiqiStatus.safe => AppColors.statusActive,
                  };
                  return Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                    ),
                    child: ListTile(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              WathaiqiDocumentDetailsScreen(documentId: doc.id),
                        ),
                      ),
                      leading: CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.12),
                        child: Icon(doc.category.icon, color: color, size: 18),
                      ),
                      title: Text(
                        doc.title,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${doc.holder} · ${doc.daysRemainingArabicLabel}'
                        '${settings.showHijriDates ? '\n${gregorianToHijri(doc.expiryDate).formatArabic()}' : ''}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            doc.estimatedCost > 0
                                ? formatWathaiqiCurrency(
                                    doc.estimatedCost,
                                    settings.currency,
                                  )
                                : 'مجاني',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'أضف لتقويم الجهاز',
                            padding: const EdgeInsets.all(6),
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.notification_add_outlined,
                              size: 19,
                              color: wathaiqiPrimaryColor,
                            ),
                            onPressed: () =>
                                _addSingleToDeviceCalendar(doc, settings),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}
