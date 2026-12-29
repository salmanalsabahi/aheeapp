import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:aheeapp/app/routes.dart';
import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/services/ai_assistant_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/theme/app_radius.dart';
import 'package:aheeapp/features/patients/presentation/providers/patient_details_provider.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';
import 'package:aheeapp/features/treatment_plans/presentation/widgets/treatment_plan_card.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/core/widgets/drug_interaction_sheet.dart';
import 'package:aheeapp/core/widgets/rx_qr_widget.dart';
import 'package:aheeapp/features/treatments/presentation/widgets/renew_treatment_dialog.dart';
import 'package:aheeapp/features/wathaiqi/data/rx_pdf_exporter.dart';
import 'package:aheeapp/features/wathaiqi/data/rx_share_codec.dart';
import 'package:url_launcher/url_launcher.dart';

class PatientDetailsScreen extends ConsumerStatefulWidget {
  final String patientId;

  const PatientDetailsScreen({
    super.key,
    required this.patientId,
  });

  @override
  ConsumerState<PatientDetailsScreen> createState() => _PatientDetailsScreenState();
}

class _PatientDetailsScreenState extends ConsumerState<PatientDetailsScreen> {
  bool _summarizing = false;

  Future<void> _sendWhatsApp(
    String phone,
    String patientName, {
    String? customMessage,
  }) async {
    final text = customMessage ??
        "مرحباً $patientName، نذكرك بأن خطتك العلاجية تنتهي قريباً، يرجى مراجعة العيادة.";
    final message = Uri.encodeComponent(text);
    String formattedPhone = phone.replaceAll(RegExp(r'[^\d+]'), '');

    final url = Uri.parse("whatsapp://send?phone=$formattedPhone&text=$message");
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      final webUrl = Uri.parse("https://wa.me/$formattedPhone?text=$message");
      if (await canLaunchUrl(webUrl)) {
        await launchUrl(webUrl, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content:
                    Text('تعذر فتح واتساب، يرجى التأكد من تثبيت التطبيق.')),
          );
        }
      }
    }
  }

  Future<void> _shareTreatmentForWathaiqi(
    Treatment treatment,
    Patient patient,
  ) async {
    final dosageText = '${treatment.dosage} — ${treatment.frequency}';
    final days = treatment.remainingDays > 0 ? treatment.remainingDays : 7;
    final token = RxShareCodec.encode(
      title: treatment.name,
      dosage: dosageText,
      durationDays: days,
      sourceLabel: 'العيادة',
    );
    final msg = RxShareCodec.buildShareMessage(
      patientName: patient.fullName,
      drugTitle: treatment.name,
      dosage: dosageText,
      durationDays: days,
      sourceLabel: 'العيادة',
    );
    final phone = patient.phone?.trim() ?? '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'مشاركة وصفة «${treatment.name}»',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'يمسح المريض رمز QR أو يلصق الكود في «وثائقي» لتفعيل منبّه الجرعات تلقائياً',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: RxQrCodeView(
                  data: token,
                  size: 160,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    final docSettings = ref.read(settingsProvider);
                    await exportAndShareRxPdf(
                      context: context,
                      patientName: patient.fullName,
                      drugTitle: treatment.name,
                      dosage: dosageText,
                      durationDays: days,
                      sourceLabel: docSettings.doctorName.isNotEmpty
                          ? docSettings.doctorName
                          : 'العيادة',
                      logoBase64: docSettings.clinicLogoBase64,
                      stampBase64: docSettings.clinicStampBase64,
                    );
                  } catch (_) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تعذر تصدير روشتة PDF.'),
                        ),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('إصدار ومشاركة روشتة PDF برمز QR'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  if (phone.isNotEmpty) {
                    await _sendWhatsApp(phone, patient.fullName,
                        customMessage: msg);
                  } else {
                    await SharePlus.instance.share(
                      ShareParams(
                        text: msg,
                        subject: 'خطة دوائية وتنبيه — ${treatment.name}',
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.wechat, color: Colors.green, size: 20),
                label: Text(
                  phone.isNotEmpty
                      ? 'إرسال عبر واتساب مباشرة'
                      : 'مشاركة نص الوصفة عبر واتساب',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAiClinicalSummary(PatientDetailsState data) async {
    if (_summarizing) return;
    setState(() => _summarizing = true);
    try {
      final firstName =
          data.patient.fullName.trim().split(RegExp(r'\s+')).first;
      final plansPayload = data.plans
          .map((p) => {
                'title': p.title,
                'startDate': _formatDate(p.startDate),
                if (p.endDate != null) 'endDate': _formatDate(p.endDate!),
              })
          .toList();
      final allTreatments = [...data.activeTreatments, ...data.pastTreatments];
      final treatmentsPayload = allTreatments
          .map((t) => {
                'name': t.name,
                'dosage': t.dosage,
                'frequency': t.frequency,
                'status': t.computedStatus.name,
                'remainingDays': t.remainingDays,
                'isDispensedToday': t.isDispensedToday,
              })
          .toList();

      final summary =
          await ref.read(aiAssistantServiceProvider).summarizePatient(
                firstName: firstName.isEmpty ? 'المريض' : firstName,
                age: data.patient.age,
                gender: data.patient.gender != null
                    ? _genderToString(data.patient.gender!)
                    : null,
                plans: plansPayload,
                treatments: treatmentsPayload,
              );

      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome_rounded,
                          color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'ملخص ذكي لحالة $firstName',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'الملخص العلاجي',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    summary.clinicalSummary,
                    style: const TextStyle(fontSize: 13.5, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'الإجراء المقترح الآن',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.statusEndingSoon,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    summary.nextAction,
                    style: const TextStyle(fontSize: 13.5, height: 1.5),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.statusActive.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.statusActive.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'رسالة متابعة مقترحة للمريض:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          summary.patientWhatsAppMessage,
                          style: const TextStyle(fontSize: 13, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(
                                  text: summary.patientWhatsAppMessage),
                            );
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('تم نسخ رسالة المتابعة.'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy_outlined, size: 17),
                          label: const Text('نسخ الرسالة'),
                        ),
                      ),
                      if (data.patient.phone != null &&
                          data.patient.phone!.trim().isNotEmpty) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.statusActive,
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _sendWhatsApp(
                                data.patient.phone!,
                                data.patient.fullName,
                                customMessage: summary.patientWhatsAppMessage,
                              );
                            },
                            icon: const Icon(Icons.wechat, size: 18),
                            label: const Text('إرسال واتساب'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } on AiAssistantException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: AppColors.statusExpired,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _summarizing = false);
    }
  }

  Future<void> _sendSMS(String phone, String patientName) async {
    final message = Uri.encodeComponent("مرحباً $patientName، نذكرك بأن خطتك العلاجية تنتهي قريباً، يرجى مراجعة العيادة.");
    final url = Uri.parse("sms:$phone?body=$message");
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر فتح تطبيق الرسائل.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final patientDetailsState = ref.watch(patientDetailsProvider(widget.patientId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('تفاصيل المريض'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () {
              Navigator.pushNamed(
                context,
                AppRoutes.addEditPatient,
                arguments: {'patientId': widget.patientId},
              ).then((_) {
                // Refresh data when returning from edit
                ref.invalidate(patientDetailsProvider(widget.patientId));
              });
            },
            tooltip: 'تعديل',
          ),
        ],
      ),
      body: patientDetailsState.when(
        data: (data) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(patientDetailsProvider(widget.patientId));
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppSpacing.edgeInsetsAll16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPatientInfo(context, data),
                const SizedBox(height: AppSpacing.s24),
                _buildSectionHeader(
                  context,
                  title: 'خطط العلاج',
                  actionLabel: '+ إضافة',
                  onActionPressed: () {
                    Navigator.pushNamed(
                      context,
                      AppRoutes.addEditTreatmentPlan,
                      arguments: {'patientId': widget.patientId},
                    ).then((_) {
                      ref.invalidate(patientDetailsProvider(widget.patientId));
                    });
                  },
                ),
                const SizedBox(height: AppSpacing.s12),
                _buildPlansList(context, data),
                const SizedBox(height: AppSpacing.s24),
                
                if (data.activeTreatments.isNotEmpty) ...[
                  _buildSectionHeader(context, title: 'العلاجات النشطة'),
                  const SizedBox(height: AppSpacing.s12),
                  _buildTreatmentsList(
                    context,
                    data.activeTreatments,
                    patient: data.patient,
                  ),
                  const SizedBox(height: AppSpacing.s24),
                ],

                if (data.pastTreatments.isNotEmpty) ...[
                  _buildSectionHeader(context, title: 'العلاجات السابقة'),
                  const SizedBox(height: AppSpacing.s12),
                  _buildTreatmentsList(
                    context,
                    data.pastTreatments,
                    patient: data.patient,
                  ),
                ],
              ],
            ),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: AppColors.statusExpired, size: 48),
              const SizedBox(height: AppSpacing.s16),
              Text('حدث خطأ أثناء تحميل تفاصيل المريض', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.s16),
              ElevatedButton(
                onPressed: () {
                  ref.invalidate(patientDetailsProvider(widget.patientId));
                },
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPatientInfo(BuildContext context, PatientDetailsState data) {
    final patient = data.patient;
    final hasClinicalData = data.plans.isNotEmpty ||
        data.activeTreatments.isNotEmpty ||
        data.pastTreatments.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: AppSpacing.edgeInsetsAll16,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: AppRadius.mediumRadius,
        border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                child: Text(
                  patient.fullName.isNotEmpty ? patient.fullName[0] : '?',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      patient.fullName,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      '${patient.age} سنة${patient.gender != null ? ' • ${_genderToString(patient.gender!)}' : ''}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (hasClinicalData) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: _summarizing ? null : () => _openAiClinicalSummary(data),
                icon: _summarizing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(
                  _summarizing
                      ? 'جارٍ تلخيص الحالة بالذكاء الاصطناعي...'
                      : 'ملخص الحالة ورسالة المتابعة (AI)',
                ),
              ),
            ),
            if (data.activeTreatments.isNotEmpty || data.pastTreatments.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    final allMeds = [
                      ...data.activeTreatments,
                      ...data.pastTreatments,
                    ];
                    showDrugInteractionSheet(
                      context,
                      initialMedications: allMeds
                          .map(
                            (t) => DrugInteractionInputItem(
                              name: t.name,
                              dosage: '${t.dosage} — ${t.frequency}',
                            ),
                          )
                          .toList(),
                      patientContext:
                          'العمر: ${patient.age} سنة${patient.gender != null ? ' · ${_genderToString(patient.gender!)}' : ''}',
                      title: 'فحص تعارض أدوية ${patient.fullName}',
                    );
                  },
                  icon: const Icon(
                    Icons.health_and_safety_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  label: const Text('فحص تعارضات الأدوية (AI)'),
                ),
              ),
            ],
          ],
          const Divider(height: 28),
          if (patient.phone != null && patient.phone!.isNotEmpty) ...[
            _buildInfoRow(
              context, 
              Icons.phone_outlined, 
              patient.phone!,
              actionWidget: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.message, color: Colors.blue, size: 20),
                    tooltip: 'إرسال SMS',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => _sendSMS(patient.phone!, patient.fullName),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  IconButton(
                    icon: const Icon(Icons.wechat, color: Colors.green, size: 24),
                    tooltip: 'مراسلة عبر واتساب',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => _sendWhatsApp(patient.phone!, patient.fullName),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
          ],
          if (patient.dateOfBirth != null) ...[
            _buildInfoRow(context, Icons.cake_outlined, _formatDate(patient.dateOfBirth!)),
            const SizedBox(height: AppSpacing.s12),
          ],
          if (patient.address != null && patient.address!.isNotEmpty) ...[
            _buildInfoRow(context, Icons.location_on_outlined, patient.address!),
            const SizedBox(height: AppSpacing.s12),
          ],
          if (patient.notes != null && patient.notes!.isNotEmpty) ...[
            _buildInfoRow(context, Icons.notes_outlined, patient.notes!),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, IconData icon, String text, {Widget? actionWidget}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 20, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.s8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        if (actionWidget != null) ...[
          const SizedBox(width: AppSpacing.s8),
          actionWidget,
        ],
      ],
    );
  }

  Widget _buildSectionHeader(BuildContext context, {required String title, String? actionLabel, VoidCallback? onActionPressed}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        if (actionLabel != null && onActionPressed != null)
          TextButton(
            onPressed: onActionPressed,
            child: Text(actionLabel),
          ),
      ],
    );
  }

  Widget _buildPlansList(BuildContext context, PatientDetailsState data) {
    if (data.plans.isEmpty) {
      return Container(
        width: double.infinity,
        padding: AppSpacing.edgeInsetsAll24,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: AppRadius.mediumRadius,
          border: Border.all(color: AppColors.textSecondary.withValues(alpha: 0.1)),
        ),
        child: Column(
          children: [
            const Icon(Icons.assignment_outlined, size: 48, color: AppColors.textSecondary),
            const SizedBox(height: AppSpacing.s16),
            Text(
              'لا توجد خطط علاج حالية',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s16),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pushNamed(
                  context,
                  AppRoutes.addEditTreatmentPlan,
                  arguments: {'patientId': widget.patientId},
                ).then((_) {
                  ref.invalidate(patientDetailsProvider(widget.patientId));
                });
              },
              icon: const Icon(Icons.add),
              label: const Text('إضافة خطة جديدة'),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: data.plans.length,
      separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.s12),
      itemBuilder: (context, index) {
        final plan = data.plans[index];
        return TreatmentPlanCard(
          plan: plan,
          treatmentCount: data.pastTreatments.where((t) => t.planId == plan.id).length + data.activeTreatments.where((t) => t.planId == plan.id).length,
          onEditPlan: () {
            Navigator.pushNamed(
              context,
              AppRoutes.addEditTreatmentPlan,
              arguments: {
                'patientId': widget.patientId,
                'planId': plan.id,
              },
            ).then((_) {
              ref.invalidate(patientDetailsProvider(widget.patientId));
            });
          },
          onAddTreatment: () {
            Navigator.pushNamed(
              context,
              AppRoutes.addEditTreatment,
              arguments: {
                'planId': plan.id,
              },
            ).then((_) {
              ref.invalidate(patientDetailsProvider(widget.patientId));
            });
          },
        );
      },
    );
  }

  Widget _buildTreatmentsList(
    BuildContext context,
    List<Treatment> treatments, {
    required Patient patient,
  }) {
    final patientName = patient.fullName;
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: treatments.length,
      separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.s8),
      itemBuilder: (context, index) {
        final treatment = treatments[index];
        final statusColor = _getStatusColor(treatment.computedStatus);

        return ListTile(
          onTap: () {
            Navigator.pushNamed(
              context,
              AppRoutes.treatmentDetails,
              arguments: {'treatmentId': treatment.id},
            ).then((_) {
              ref.invalidate(patientDetailsProvider(widget.patientId));
            });
          },
          tileColor: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.mediumRadius,
            side: BorderSide(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
          ),
          leading: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: AppRadius.smallRadius,
            ),
            child: Icon(
              Icons.medication_outlined,
              color: statusColor,
            ),
          ),
          title: Text(
            treatment.name,
            style: Theme.of(context).textTheme.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 2),
              Text(
                '${treatment.dosage} • ${treatment.frequency}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 6),
              // Mini sleek progress indicator line
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: treatment.progress,
                        minHeight: 3.5,
                        backgroundColor: Colors.black.withValues(alpha: 0.05),
                        valueColor: AlwaysStoppedAnimation<Color>(_getProgressColor(treatment)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${treatment.progressPercentage}%',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: _getProgressColor(treatment),
                    ),
                  ),
                ],
              ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'مشاركة تذكير الجرعة للمريض (وثائقي)',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => _shareTreatmentForWathaiqi(treatment, patient),
                icon: const Icon(
                  Icons.share_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 6),
              if (treatment.computedStatus == TreatmentComputedStatus.active || treatment.computedStatus == TreatmentComputedStatus.endingSoon || treatment.computedStatus == TreatmentComputedStatus.expired) ...[
                  GestureDetector(
                    onTap: () {
                      showRenewTreatmentDialog(context, ref, treatment, patientName: patientName);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.primary),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.refresh, color: AppColors.primary, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            treatment.computedStatus == TreatmentComputedStatus.expired ? 'تجديد' : 'صرف / تجديد',
                            style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
              ],
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    treatment.remainingDays <= 0
                        ? (treatment.remainingDays == 0 ? 'انتهت المدة' : 'منتهي')
                        : 'متبقي ${treatment.remainingDays}ي',
                    style: TextStyle(
                      fontSize: 11,
                      color: treatment.remainingDays <= 3 ? statusColor : AppColors.textSecondary,
                      fontWeight: treatment.remainingDays <= 3 ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  if (treatment.isDispensedToday && treatment.lastDispensedTimeFormatted != null)
                    Text(
                      treatment.lastDispensedTimeFormatted!,
                      style: const TextStyle(fontSize: 10, color: Colors.green, fontWeight: FontWeight.bold),
                    ),
                ],
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 18),
            ],
          ),
        );
      },
    );
  }

  String _genderToString(Gender gender) {
    switch (gender) {
      case Gender.male:
        return 'ذكر';
      case Gender.female:
        return 'أنثى';
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }

  Color _getStatusColor(TreatmentComputedStatus status) {
    switch (status) {
      case TreatmentComputedStatus.active:
        return AppColors.statusActive;
      case TreatmentComputedStatus.endingSoon:
        return AppColors.statusEndingSoon;
      case TreatmentComputedStatus.completed:
        return AppColors.statusCompleted;
      case TreatmentComputedStatus.expired:
        return AppColors.statusExpired;
      case TreatmentComputedStatus.paused:
        return AppColors.statusPaused;
    }
  }

  Color _getProgressColor(Treatment treatment) {
    final p = treatment.progress;
    final daysLeft = treatment.remainingDays;
    if (p <= 0.0 || daysLeft <= 0) return AppColors.statusExpired;
    if (daysLeft < 5 || p <= 0.15) return AppColors.statusExpired;
    if (daysLeft <= 10 || p <= 0.35) return Colors.orange;
    return AppColors.statusActive;
  }
}
