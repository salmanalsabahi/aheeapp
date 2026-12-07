import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_radius.dart';
import '../../domain/entities/treatment.dart';
import '../providers/treatments_provider.dart';
import 'package:aheeapp/core/providers/usecase_providers.dart';
import 'package:aheeapp/features/treatments/presentation/providers/treatment_details_provider.dart';
import 'package:aheeapp/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:aheeapp/features/notifications/presentation/providers/notifications_provider.dart';
import 'package:aheeapp/features/patients/presentation/providers/patient_details_provider.dart';
Future<void> showRenewTreatmentDialog(BuildContext context, WidgetRef ref, Treatment treatment, {String? patientName}) async {
  return showDialog<void>(
    context: context,
    builder: (BuildContext ctx) {
      return RenewTreatmentDialog(treatment: treatment, parentRef: ref, patientName: patientName);
    },
  );
}

class RenewTreatmentDialog extends StatefulWidget {
  final Treatment treatment;
  final WidgetRef parentRef;
  final String? patientName;

  const RenewTreatmentDialog({super.key, required this.treatment, required this.parentRef, this.patientName});

  @override
  State<RenewTreatmentDialog> createState() => _RenewTreatmentDialogState();
}

class _RenewTreatmentDialogState extends State<RenewTreatmentDialog> {
  late TextEditingController _durationController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _durationController = TextEditingController(text: widget.treatment.duration.toString());
  }

  @override
  void dispose() {
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _renew(int duration) async {
    setState(() => _isLoading = true);
    try {
      await widget.parentRef.read(treatmentUseCasesProvider).renewTreatment(widget.treatment.id, duration);
      
      // Invalidate relevant providers to refresh the UI
      widget.parentRef.invalidate(treatmentsProvider);
      widget.parentRef.invalidate(treatmentDetailsProvider(widget.treatment.id));
      widget.parentRef.invalidate(patientDetailsProvider);
      widget.parentRef.invalidate(dashboardProvider);
      widget.parentRef.invalidate(notificationsProvider);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم تجديد وصرف العلاج بنجاح'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ: \$e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('تجديد صرف العلاج', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.mediumRadius),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ((widget.patientName != null && widget.patientName!.isNotEmpty) || 
              (widget.treatment.patientName != null && widget.treatment.patientName!.isNotEmpty))
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Text(
                'المريض: ${widget.patientName ?? widget.treatment.patientName}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.primary),
              ),
            ),
          Text(
            'العلاج: ${widget.treatment.name}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: AppSpacing.s16),
          const Text('المدة السابقة (بالأيام):'),
          const SizedBox(height: AppSpacing.s8),
          TextField(
            controller: _durationController,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              labelText: 'مدة العلاج الجديدة (أيام)',
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              suffixIcon: IconButton(
                icon: const Icon(Icons.date_range, color: AppColors.primary),
                onPressed: () async {
                  final currentDuration = int.tryParse(_durationController.text) ?? widget.treatment.duration;
                  final initialDate = DateTime.now().add(Duration(days: currentDuration));
                  final pickedDate = await showDatePicker(
                    context: context,
                    initialDate: initialDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 3650)),
                  );
                  if (pickedDate != null) {
                    final today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
                    final pickedDay = DateTime(pickedDate.year, pickedDate.month, pickedDate.day);
                    final days = pickedDay.difference(today).inDays + 1;
                    setState(() {
                      _durationController.text = (days > 0 ? days : 1).toString();
                    });
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          const Text('تلميح: يتم تحديث تاريخ البدء والانتهاء تلقائياً بناءً على المدة المحددة.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          onPressed: _isLoading
              ? null
              : () {
                  final duration = int.tryParse(_durationController.text);
                  if (duration == null || duration <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('الرجاء إدخال مدة صحيحة'), backgroundColor: AppColors.error),
                    );
                    return;
                  }
                  _renew(duration);
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('تجديد وصرف'),
        ),
      ],
    );
  }
}
