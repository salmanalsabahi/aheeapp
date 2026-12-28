import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/app/routes.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/workspaces/workspace_provider.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_provider.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_settings_provider.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/patients/presentation/providers/patients_provider.dart';
import 'package:aheeapp/features/pharmacist/domain/entities/pharmacy_models.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_provider.dart';
import 'package:aheeapp/features/time_management/domain/entities/time_management_models.dart';
import 'package:aheeapp/features/time_management/presentation/providers/time_management_provider.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_document_details_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

Future<void> showGlobalSearchSheet(
  BuildContext context, {
  AppWorkspace? scopeWorkspace,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _GlobalSearchSheet(scopeWorkspace: scopeWorkspace),
  );
}

class _GlobalSearchSheet extends ConsumerStatefulWidget {
  final AppWorkspace? scopeWorkspace;

  const _GlobalSearchSheet({this.scopeWorkspace});

  @override
  ConsumerState<_GlobalSearchSheet> createState() => _GlobalSearchSheetState();
}

class _GlobalSearchSheetState extends ConsumerState<_GlobalSearchSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  late bool _onlyScopedWorkspace = widget.scopeWorkspace != null;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _titleForScope(AppWorkspace? scope) => switch (scope) {
        AppWorkspace.documents => 'بحث في وثائقي والالتزامات',
        AppWorkspace.doctor => 'بحث في الدكتور والعيادة',
        AppWorkspace.pharmacist => 'بحث في الصيدلي ومندوب التوزيع',
        AppWorkspace.merchant => 'بحث في التاجر والمبيعات',
        AppWorkspace.timeManagement => 'بحث في إدارة الوقت والمهام',
        null => 'بحث شامل في كل المساحات',
      };

  String _hintForScope(AppWorkspace? scope) => switch (scope) {
        AppWorkspace.documents => 'ابحث في الوثائق، الجهات، الأرقام، والملاحظات...',
        AppWorkspace.doctor => 'ابحث باسم المريض، رقم الهاتف، أو العلاج...',
        AppWorkspace.pharmacist =>
          'ابحث في الأدوية، الصرف، الصيدليات، أو التشغيلات...',
        AppWorkspace.merchant =>
          'ابحث في الأصناف، العملاء والموردين، أو الفواتير...',
        AppWorkspace.timeManagement => 'ابحث في المهام اليومية، التصنيف، أو الوقت...',
        null => 'ابحث في الوثائق، المرضى، الأدوية، المبيعات، والمهام...',
      };

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(enabledWorkspacesProvider);
    final activeScope = _onlyScopedWorkspace ? widget.scopeWorkspace : null;
    final scopedDescriptor =
        activeScope != null ? WorkspaceRegistry.of(activeScope) : null;

    bool includes(AppWorkspace ws) =>
        activeScope != null ? activeScope == ws : enabled.contains(ws);

    final docs = includes(AppWorkspace.documents)
        ? (ref.watch(wathaiqiDocumentsProvider).asData?.value ??
            const <WathaiqiDocument>[])
        : const <WathaiqiDocument>[];
    final patients = includes(AppWorkspace.doctor)
        ? (ref.watch(patientsProvider).asData?.value ?? const <Patient>[])
        : const <Patient>[];
    final dashboard = includes(AppWorkspace.doctor)
        ? ref.watch(dashboardProvider).asData?.value
        : null;
    final treatments = dashboard == null
        ? const <Treatment>[]
        : <Treatment>[
            ...dashboard.activeTreatments,
            ...dashboard.endingSoonTreatments,
            ...dashboard.expiredTreatments,
          ];
    final pharmacyData = includes(AppWorkspace.pharmacist)
        ? ref.watch(pharmacistWorkspaceProvider).asData?.value
        : null;
    final drugs = pharmacyData?.drugs ?? const <PharmacyDrugItem>[];
    final dispenses = pharmacyData?.dispenses ?? const <DispenseRecord>[];
    final repDrops = pharmacyData?.repDrops ?? const <RepStockDrop>[];
    final tasks = includes(AppWorkspace.timeManagement)
        ? (ref.watch(timeManagementWorkspaceProvider).asData?.value.tasks ??
            const <TimeTaskItem>[])
        : const <TimeTaskItem>[];
    final merchantData = includes(AppWorkspace.merchant)
        ? ref.watch(merchantWorkspaceProvider).asData?.value
        : null;
    final merchantSettings = includes(AppWorkspace.merchant)
        ? ref.watch(merchantSettingsProvider)
        : null;
    final merchantProducts =
        merchantData?.products ?? const <MerchantProduct>[];
    final merchantParties = merchantData?.parties ?? const <MerchantParty>[];
    final merchantInvoices =
        merchantData?.invoices ?? const <MerchantInvoice>[];

    final q = _query.trim().toLowerCase();

    final matchedDocs = q.isEmpty
        ? docs.take(3).toList()
        : docs
            .where(
              (d) =>
                  d.title.toLowerCase().contains(q) ||
                  d.holder.toLowerCase().contains(q) ||
                  (d.documentNumber ?? '').toLowerCase().contains(q) ||
                  (d.issuer ?? '').toLowerCase().contains(q) ||
                  (d.notes ?? '').toLowerCase().contains(q) ||
                  d.categoryDisplayLabel.toLowerCase().contains(q),
            )
            .take(10)
            .toList();

    final matchedPatients = q.isEmpty
        ? patients.take(3).toList()
        : patients
            .where(
              (p) =>
                  p.fullName.toLowerCase().contains(q) ||
                  (p.phone ?? '').toLowerCase().contains(q) ||
                  (p.notes ?? '').toLowerCase().contains(q) ||
                  (p.address ?? '').toLowerCase().contains(q),
            )
            .take(10)
            .toList();

    final seenTreatmentIds = <String>{};
    final matchedTreatments = q.isEmpty
        ? const <Treatment>[]
        : treatments
            .where((t) {
              if (!seenTreatmentIds.add(t.id)) return false;
              return t.name.toLowerCase().contains(q) ||
                  t.dosage.toLowerCase().contains(q) ||
                  t.frequency.toLowerCase().contains(q);
            })
            .take(8)
            .toList();

    final matchedDrugs = q.isEmpty
        ? (activeScope == AppWorkspace.pharmacist
            ? drugs.take(4).toList()
            : const <PharmacyDrugItem>[])
        : drugs
            .where(
              (d) =>
                  d.tradeName.toLowerCase().contains(q) ||
                  d.genericName.toLowerCase().contains(q) ||
                  d.batchNumber.toLowerCase().contains(q) ||
                  d.supplier.toLowerCase().contains(q),
            )
            .take(10)
            .toList();

    final matchedDispenses = q.isEmpty
        ? (activeScope == AppWorkspace.pharmacist
            ? dispenses.take(3).toList()
            : const <DispenseRecord>[])
        : dispenses
            .where(
              (r) =>
                  r.patientName.toLowerCase().contains(q) ||
                  r.drugName.toLowerCase().contains(q) ||
                  r.dosageInstruction.toLowerCase().contains(q),
            )
            .take(6)
            .toList();

    final matchedRepDrops = q.isEmpty
        ? (activeScope == AppWorkspace.pharmacist
            ? repDrops.take(4).toList()
            : const <RepStockDrop>[])
        : repDrops
            .where(
              (r) =>
                  r.pharmacyName.toLowerCase().contains(q) ||
                  r.drugName.toLowerCase().contains(q) ||
                  r.batchNumber.toLowerCase().contains(q) ||
                  r.pharmacyPhone.toLowerCase().contains(q),
            )
            .take(8)
            .toList();

    final matchedTasks = q.isEmpty
        ? tasks.where((t) => !t.isDone).take(activeScope == AppWorkspace.timeManagement ? 6 : 3).toList()
        : tasks
            .where(
              (t) =>
                  t.title.toLowerCase().contains(q) ||
                  t.category.toLowerCase().contains(q) ||
                  t.scheduledTime.toLowerCase().contains(q),
            )
            .take(10)
            .toList();

    final matchedMerchantProducts = q.isEmpty
        ? (activeScope == AppWorkspace.merchant
            ? merchantProducts.take(4).toList()
            : const <MerchantProduct>[])
        : merchantProducts
            .where(
              (p) =>
                  p.name.toLowerCase().contains(q) ||
                  p.category.toLowerCase().contains(q) ||
                  p.supplierName.toLowerCase().contains(q) ||
                  p.notes.toLowerCase().contains(q),
            )
            .take(8)
            .toList();

    final matchedMerchantParties = q.isEmpty
        ? (activeScope == AppWorkspace.merchant
            ? merchantParties.take(4).toList()
            : const <MerchantParty>[])
        : merchantParties
            .where(
              (p) =>
                  p.name.toLowerCase().contains(q) ||
                  p.phone.toLowerCase().contains(q) ||
                  p.notes.toLowerCase().contains(q) ||
                  p.partyType.shortLabel.toLowerCase().contains(q),
            )
            .take(8)
            .toList();

    final matchedMerchantInvoices = q.isEmpty
        ? (activeScope == AppWorkspace.merchant
            ? merchantInvoices.take(3).toList()
            : const <MerchantInvoice>[])
        : merchantInvoices
            .where(
              (inv) =>
                  inv.partyName.toLowerCase().contains(q) ||
                  inv.notes.toLowerCase().contains(q) ||
                  inv.items.any((l) => l.productName.toLowerCase().contains(q)),
            )
            .take(6)
            .toList();

    final totalResults = matchedDocs.length +
        matchedPatients.length +
        matchedTreatments.length +
        matchedDrugs.length +
        matchedDispenses.length +
        matchedRepDrops.length +
        matchedMerchantProducts.length +
        matchedMerchantParties.length +
        matchedMerchantInvoices.length +
        matchedTasks.length;

    final accentColor = scopedDescriptor?.accentColor ?? AppColors.primary;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.55,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        scopedDescriptor?.icon ?? Icons.search_rounded,
                        size: 19,
                        color: accentColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _titleForScope(activeScope),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: accentColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (widget.scopeWorkspace != null && enabled.length > 1)
                        ChoiceChip(
                          label: Text(
                            _onlyScopedWorkspace ? 'بحث في الكل' : 'هذا القسم فقط',
                            style: const TextStyle(fontSize: 11),
                          ),
                          selected: !_onlyScopedWorkspace,
                          onSelected: (_) => setState(
                            () => _onlyScopedWorkspace = !_onlyScopedWorkspace,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          autofocus: true,
                          onChanged: (v) => setState(() => _query = v),
                          decoration: InputDecoration(
                            hintText: _hintForScope(activeScope),
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _query.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 18),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _query = '');
                                    },
                                  )
                                : null,
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('إغلاق'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: totalResults == 0
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          q.isEmpty
                              ? (activeScope != null
                                  ? 'لا توجد بيانات محفوظة في ${WorkspaceRegistry.of(activeScope).title} بعد.'
                                  : 'اكتب كلمة للبحث في جميع مساحاتك المفعّلة.')
                              : 'لا توجد نتائج مطابقة لـ «$_query»',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    )
                  : ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (q.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              activeScope != null
                                  ? 'وصول سريع داخل ${WorkspaceRegistry.of(activeScope).shortTitle}:'
                                  : 'وصول سريع من مساحاتك:',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        if (matchedDocs.isNotEmpty) ...[
                          const _GroupHeader(
                            title: 'وثائقي والالتزامات',
                            color: wathaiqiPrimaryColor,
                          ),
                          ...matchedDocs.map(
                            (doc) => _SearchTile(
                              icon: doc.category.icon,
                              color: wathaiqiPrimaryColor,
                              title: doc.title,
                              subtitle:
                                  '${doc.holder} · ${doc.daysRemainingArabicLabel}',
                              onTap: () {
                                Navigator.of(context).pop();
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        WathaiqiDocumentDetailsScreen(
                                      documentId: doc.id,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                        if (matchedPatients.isNotEmpty) ...[
                          const _GroupHeader(
                            title: 'المرضى — العيادة',
                            color: AppColors.primary,
                          ),
                          ...matchedPatients.map(
                            (p) => _SearchTile(
                              icon: Icons.person_outline,
                              color: AppColors.primary,
                              title: p.fullName,
                              subtitle:
                                  '${p.age} سنة${p.phone != null && p.phone!.isNotEmpty ? ' · ${p.phone}' : ''}',
                              onTap: () {
                                Navigator.of(context).pop();
                                Navigator.of(context).pushNamed(
                                  AppRoutes.patientDetails,
                                  arguments: {'patientId': p.id},
                                );
                              },
                            ),
                          ),
                        ],
                        if (matchedTreatments.isNotEmpty) ...[
                          const _GroupHeader(
                            title: 'العلاجات — العيادة',
                            color: AppColors.primary,
                          ),
                          ...matchedTreatments.map(
                            (t) => _SearchTile(
                              icon: Icons.medication_outlined,
                              color: AppColors.primary,
                              title: t.name,
                              subtitle: '${t.dosage} · ${t.frequency}',
                              onTap: () {
                                Navigator.of(context).pop();
                                Navigator.of(context).pushNamed(
                                  AppRoutes.treatmentDetails,
                                  arguments: {'treatmentId': t.id},
                                );
                              },
                            ),
                          ),
                        ],
                        if (matchedDrugs.isNotEmpty ||
                            matchedDispenses.isNotEmpty ||
                            matchedRepDrops.isNotEmpty) ...[
                          const _GroupHeader(
                            title: 'الصيدلي ومندوب التوزيع',
                            color: Color(0xFF0D9488),
                          ),
                          ...matchedDrugs.map(
                            (d) => _SearchTile(
                              icon: Icons.local_pharmacy_outlined,
                              color: const Color(0xFF0D9488),
                              title: d.tradeName,
                              subtitle:
                                  'المتوفر: ${d.stockCount} عبوة · ينتهي ${d.formattedExpiry}',
                              onTap: () {
                                ref
                                    .read(activeWorkspaceProvider.notifier)
                                    .setWorkspace(AppWorkspace.pharmacist);
                                Navigator.of(context).pop();
                              },
                            ),
                          ),
                          ...matchedDispenses.map(
                            (r) => _SearchTile(
                              icon: Icons.receipt_long_outlined,
                              color: const Color(0xFF0D9488),
                              title: '${r.patientName} — ${r.drugName}',
                              subtitle: r.dosageInstruction,
                              onTap: () {
                                ref
                                    .read(activeWorkspaceProvider.notifier)
                                    .setWorkspace(AppWorkspace.pharmacist);
                                Navigator.of(context).pop();
                              },
                            ),
                          ),
                          ...matchedRepDrops.map(
                            (r) => _SearchTile(
                              icon: Icons.local_shipping_outlined,
                              color: const Color(0xFF0D9488),
                              title: '${r.pharmacyName} · ${r.drugName}',
                              subtitle:
                                  'نزل: ${r.totalDeliveredWithBonus} · صرف: ${r.soldQty} · باقي: ${r.remainingQty}',
                              onTap: () {
                                ref
                                    .read(activeWorkspaceProvider.notifier)
                                    .setWorkspace(AppWorkspace.pharmacist);
                                Navigator.of(context).pop();
                              },
                            ),
                          ),
                        ],
                        if (matchedMerchantProducts.isNotEmpty ||
                            matchedMerchantParties.isNotEmpty ||
                            matchedMerchantInvoices.isNotEmpty) ...[
                          const _GroupHeader(
                            title: 'التاجر والمبيعات',
                            color: merchantAccent,
                          ),
                          ...matchedMerchantProducts.map(
                            (p) {
                              final cur =
                                  merchantSettings?.currencySymbol ?? 'ر.ي';
                              return _SearchTile(
                                icon: Icons.inventory_2_outlined,
                                color: merchantAccent,
                                title: p.name,
                                subtitle:
                                    'الرصيد: ${p.stockQty} ${p.unit} · بيع ${p.sellPrice.toStringAsFixed(0)} $cur',
                                onTap: () {
                                  ref
                                      .read(activeWorkspaceProvider.notifier)
                                      .setWorkspace(AppWorkspace.merchant);
                                  Navigator.of(context).pop();
                                },
                              );
                            },
                          ),
                          ...matchedMerchantParties.map(
                            (p) {
                              final cur =
                                  merchantSettings?.currencySymbol ?? 'ر.ي';
                              return _SearchTile(
                                icon: p.partyType == MerchantPartyType.customer
                                    ? Icons.person_outline
                                    : Icons.local_shipping_outlined,
                                color: merchantAccent,
                                title: '${p.name} (${p.partyType.shortLabel})',
                                subtitle:
                                    'الرصيد: ${p.balance.toStringAsFixed(0)} $cur${p.phone.isNotEmpty ? ' · ${p.phone}' : ''}',
                                onTap: () {
                                  ref
                                      .read(activeWorkspaceProvider.notifier)
                                      .setWorkspace(AppWorkspace.merchant);
                                  Navigator.of(context).pop();
                                },
                              );
                            },
                          ),
                          ...matchedMerchantInvoices.map(
                            (inv) {
                              final cur =
                                  merchantSettings?.currencySymbol ?? 'ر.ي';
                              return _SearchTile(
                                icon: Icons.receipt_long_outlined,
                                color: merchantAccent,
                                title:
                                    '${inv.invoiceType.label} — ${inv.partyName.isEmpty ? 'عميل نقدي' : inv.partyName}',
                                subtitle:
                                    'الإجمالي: ${inv.totalAmount.toStringAsFixed(0)} $cur · ${inv.paymentType.label}',
                                onTap: () {
                                  ref
                                      .read(activeWorkspaceProvider.notifier)
                                      .setWorkspace(AppWorkspace.merchant);
                                  Navigator.of(context).pop();
                                },
                              );
                            },
                          ),
                        ],
                        if (matchedTasks.isNotEmpty) ...[
                          const _GroupHeader(
                            title: 'إدارة الوقت والمهام',
                            color: timeWorkspaceAccent,
                          ),
                          ...matchedTasks.map(
                            (t) => _SearchTile(
                              icon: t.isDone
                                  ? Icons.check_circle_outline
                                  : Icons.timer_outlined,
                              color: timeWorkspaceAccent,
                              title: t.title,
                              subtitle:
                                  'الساعة ${t.scheduledTime} · ${t.durationMinutes}د · ${t.priority.label}',
                              onTap: () {
                                ref
                                    .read(activeWorkspaceProvider.notifier)
                                    .setWorkspace(AppWorkspace.timeManagement);
                                Navigator.of(context).pop();
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  final String title;
  final Color color;

  const _GroupHeader({required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

class _SearchTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SearchTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
      ),
      child: ListTile(
        dense: true,
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color, size: 18),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 13),
        onTap: onTap,
      ),
    );
  }
}
