import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/add_edit_wathaiqi_document_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_document_details_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

class WathaiqiDocumentsScreen extends ConsumerStatefulWidget {
  const WathaiqiDocumentsScreen({super.key});

  @override
  ConsumerState<WathaiqiDocumentsScreen> createState() =>
      _WathaiqiDocumentsScreenState();
}

class _WathaiqiDocumentsScreenState
    extends ConsumerState<WathaiqiDocumentsScreen> {
  String _query = '';
  WathaiqiCategory? _categoryFilter;

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(wathaiqiDocumentsProvider);
    final settings = ref.watch(wathaiqiSettingsProvider);
    final statusFilter = ref.watch(wathaiqiDocumentsFilterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الوثائق والالتزامات'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: wathaiqiPrimaryColor,
        foregroundColor: Colors.white,
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const AddEditWathaiqiDocumentScreen(),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('وثيقة جديدة'),
      ),
      body: docsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: wathaiqiPrimaryColor),
        ),
        error: (_, _) => const Center(child: Text('تعذر تحميل الوثائق')),
        data: (documents) {
          final q = _query.trim().toLowerCase();
          final filtered = documents.where((doc) {
            final status = doc.statusWithThreshold(settings.urgentThresholdDays);
            if (statusFilter == 'action' && status == WathaiqiStatus.safe) {
              return false;
            }
            if (statusFilter == 'urgent_expired' &&
                status != WathaiqiStatus.expired &&
                status != WathaiqiStatus.urgent) {
              return false;
            }
            if (statusFilter == 'expired' && status != WathaiqiStatus.expired) {
              return false;
            }
            if (statusFilter == 'urgent' && status != WathaiqiStatus.urgent) {
              return false;
            }
            if (statusFilter == 'warning' && status != WathaiqiStatus.warning) {
              return false;
            }
            if (statusFilter == 'safe' && status != WathaiqiStatus.safe) {
              return false;
            }
            if (_categoryFilter != null && doc.category != _categoryFilter) {
              return false;
            }
            if (q.isNotEmpty) {
              final text =
                  '${doc.title} ${doc.holder} ${doc.issuer ?? ''} ${doc.documentNumber ?? ''} ${doc.categoryDisplayLabel}'
                      .toLowerCase();
              if (!text.contains(q)) return false;
            }
            return true;
          }).toList();

          return Column(
            children: [
              // Search & Filter Controls
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'ابحث باسم الوثيقة، الرقم المرجعي، أو المالك...',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _FilterChip(
                      label: 'الكل (${documents.length})',
                      selected: statusFilter == 'all',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('all'),
                    ),
                    _FilterChip(
                      label: 'تحتاج متابعة',
                      selected: statusFilter == 'action',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('action'),
                    ),
                    _FilterChip(
                      label: 'عاجلة ومنتهية',
                      selected: statusFilter == 'urgent_expired',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('urgent_expired'),
                    ),
                    _FilterChip(
                      label: 'اقترب موعدها',
                      selected: statusFilter == 'warning',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('warning'),
                    ),
                    _FilterChip(
                      label: 'منتهية',
                      selected: statusFilter == 'expired',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('expired'),
                    ),
                    _FilterChip(
                      label: 'عاجل',
                      selected: statusFilter == 'urgent',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('urgent'),
                    ),
                    _FilterChip(
                      label: 'سارية',
                      selected: statusFilter == 'safe',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('safe'),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _FilterChip(
                      label: 'كل الفئات',
                      selected: _categoryFilter == null,
                      onTap: () => setState(() => _categoryFilter = null),
                    ),
                    ...WathaiqiCategory.values.map(
                      (cat) => _FilterChip(
                        label: cat.arabicLabel,
                        selected: _categoryFilter == cat,
                        onTap: () => setState(() => _categoryFilter = cat),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              // Results List
              Expanded(
                child: filtered.isEmpty
                    ? const Center(
                        child: Text(
                          'لا توجد وثائق مطابقة للبحث الحالي.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.s8),
                        itemBuilder: (context, index) {
                          final doc = filtered[index];
                          final status = doc.statusWithThreshold(
                            settings.urgentThresholdDays,
                          );
                          final color = switch (status) {
                            WathaiqiStatus.expired ||
                            WathaiqiStatus.urgent =>
                              AppColors.statusExpired,
                            WathaiqiStatus.warning =>
                              AppColors.statusEndingSoon,
                            WathaiqiStatus.safe => AppColors.statusActive,
                          };
                          final doneTasks =
                              doc.checklist.where((c) => c.done).length;

                          return Card(
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: Colors.grey.withValues(alpha: 0.2),
                              ),
                            ),
                            child: ListTile(
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        WathaiqiDocumentDetailsScreen(
                                      documentId: doc.id,
                                    ),
                                  ),
                                );
                              },
                              leading: CircleAvatar(
                                backgroundColor: color.withValues(alpha: 0.12),
                                child: Icon(
                                  doc.category.icon,
                                  color: color,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                doc.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 3),
                                  Text(
                                    '${doc.holder} · ${doc.categoryDisplayLabel}'
                                    '${!doc.reminderEnabled ? ' · بدون تنبيه' : doc.hasCustomReminderTime ? ' · الساعة ${doc.reminderTime}' : ''}'
                                    '${doc.checklist.isNotEmpty ? ' · المهام $doneTasks/${doc.checklist.length}' : ''}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${doc.daysRemainingArabicLabel} (${WathaiqiDocument.formatIsoDate(doc.expiryDate)})',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: color,
                                    ),
                                  ),
                                ],
                              ),
                              trailing: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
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
                                  if (doc.latePenalty > 0)
                                    Text(
                                      'غرامة ${formatWathaiqiCurrency(doc.latePenalty, settings.currency)}',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.statusEndingSoon,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        selectedColor: wathaiqiPrimaryColor,
        labelStyle: TextStyle(
          color: selected ? Colors.white : null,
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (_) => onTap(),
      ),
    );
  }
}
