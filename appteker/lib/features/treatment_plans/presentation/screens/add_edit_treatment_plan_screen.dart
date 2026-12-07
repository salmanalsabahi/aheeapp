import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/theme/app_radius.dart';
import 'package:aheeapp/features/treatment_plans/domain/entities/treatment_plan.dart';
import 'package:aheeapp/core/providers/usecase_providers.dart';
import 'package:aheeapp/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:aheeapp/features/notifications/presentation/providers/notifications_provider.dart';
import 'package:aheeapp/features/patients/presentation/providers/patient_details_provider.dart';

class AddEditTreatmentPlanScreen extends ConsumerStatefulWidget {
  final String patientId;
  final String? planId;

  const AddEditTreatmentPlanScreen({
    super.key,
    required this.patientId,
    this.planId,
  });

  @override
  ConsumerState<AddEditTreatmentPlanScreen> createState() => _AddEditTreatmentPlanScreenState();
}

class _AddEditTreatmentPlanScreenState extends ConsumerState<AddEditTreatmentPlanScreen> {
  final _formKey = GlobalKey<FormState>();
  
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late TextEditingController _notesController;
  
  DateTime _startDate = DateTime.now();
  DateTime? _endDate;
  
  bool _isLoading = false;
  bool _isInitLoading = false;
  TreatmentPlan? _existingPlan;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _descriptionController = TextEditingController();
    _notesController = TextEditingController();

    if (widget.planId != null) {
      _loadPlanData();
    }
  }

  Future<void> _loadPlanData() async {
    setState(() => _isInitLoading = true);
    try {
      final planUseCases = ref.read(treatmentPlanUseCasesProvider);
      _existingPlan = await planUseCases.getPlanById(widget.planId!);
      
      if (_existingPlan != null) {
        _titleController.text = _existingPlan!.title;
        _descriptionController.text = _existingPlan!.description ?? '';
        _notesController.text = _existingPlan!.notes ?? '';
        _startDate = _existingPlan!.startDate;
        _endDate = _existingPlan!.endDate;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ في تحميل بيانات خطة العلاج: $e'), backgroundColor: AppColors.statusExpired),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isInitLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDate({required bool isStart}) async {
    final initialDate = isStart ? _startDate : (_endDate ?? _startDate);
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Theme.of(context).colorScheme.surface,
              onSurface: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null) {
      setState(() {
        if (isStart) {
          _startDate = pickedDate;
          if (_endDate != null && _endDate!.isBefore(_startDate)) {
            _endDate = null; // Reset end date if it's before new start date
          }
        } else {
          _endDate = pickedDate;
        }
      });
    }
  }

  Future<void> _savePlan() async {
    if (!_formKey.currentState!.validate()) return;
    if (_endDate != null && _endDate!.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تاريخ النهاية يجب أن يكون بعد تاريخ البداية'), backgroundColor: AppColors.statusExpired),
      );
      return;
    }
    
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      final planUseCases = ref.read(treatmentPlanUseCasesProvider);

      if (_existingPlan == null) {
        // Create new
        final newPlan = TreatmentPlan(
          id: const Uuid().v4(),
          patientId: widget.patientId,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
          startDate: _startDate,
          endDate: _endDate,
          notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await planUseCases.createPlan(newPlan);
      } else {
        // Update existing
        final updatedPlan = TreatmentPlan(
          id: _existingPlan!.id,
          patientId: widget.patientId,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
          startDate: _startDate,
          endDate: _endDate,
          notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          createdAt: _existingPlan!.createdAt,
          updatedAt: DateTime.now(),
        );
        await planUseCases.updatePlan(updatedPlan);
      }

      ref.invalidate(dashboardProvider);
      ref.invalidate(notificationsProvider);
      ref.invalidate(patientDetailsProvider);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ خطة العلاج بنجاح'), backgroundColor: AppColors.statusActive),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء الحفظ: $e'), backgroundColor: AppColors.statusExpired),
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
    final isEditing = widget.planId != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'تعديل خطة العلاج' : 'إضافة خطة علاج'),
      ),
      body: _isInitLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: AppSpacing.edgeInsetsAll16,
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildTextField(
                      controller: _titleController,
                      label: 'عنوان خطة العلاج *',
                      icon: Icons.assignment_outlined,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'الرجاء إدخال عنوان الخطة';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    _buildTextField(
                      controller: _descriptionController,
                      label: 'الوصف',
                      icon: Icons.description_outlined,
                      maxLines: 2,
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => _selectDate(isStart: true),
                            child: InputDecorator(
                              decoration: _buildInputDecoration('تاريخ البداية *', Icons.date_range),
                              child: Text(
                                '${_startDate.year}/${_startDate.month.toString().padLeft(2, '0')}/${_startDate.day.toString().padLeft(2, '0')}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s16),
                        Expanded(
                          child: InkWell(
                            onTap: () => _selectDate(isStart: false),
                            child: InputDecorator(
                              decoration: _buildInputDecoration('تاريخ النهاية', Icons.event_available),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _endDate != null
                                        ? '${_endDate!.year}/${_endDate!.month.toString().padLeft(2, '0')}/${_endDate!.day.toString().padLeft(2, '0')}'
                                        : 'اختياري',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: _endDate != null ? Theme.of(context).colorScheme.onSurface : AppColors.textSecondary,
                                    ),
                                  ),
                                  if (_endDate != null)
                                    GestureDetector(
                                      onTap: () => setState(() => _endDate = null),
                                      child: const Icon(Icons.close, size: 16, color: AppColors.textSecondary),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    _buildTextField(
                      controller: _notesController,
                      label: 'الملاحظات',
                      icon: Icons.notes_outlined,
                      maxLines: 3,
                    ),
                    const SizedBox(height: AppSpacing.s32),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _savePlan,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s16),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.mediumRadius,
                        ),
                      ),
                      child: _isLoading
                          ? SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(color: Theme.of(context).colorScheme.surface, strokeWidth: 2),
                            )
                          : Text(
                              'حفظ',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                color: Theme.of(context).colorScheme.surface,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  InputDecoration _buildInputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: AppColors.textSecondary),
      border: OutlineInputBorder(
        borderRadius: AppRadius.mediumRadius,
        borderSide: const BorderSide(color: AppColors.textSecondary),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadius.mediumRadius,
        borderSide: BorderSide(color: AppColors.textSecondary.withValues(alpha: 0.3)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadius.mediumRadius,
        borderSide: const BorderSide(color: AppColors.primary, width: 2),
      ),
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: validator,
      decoration: _buildInputDecoration(label, icon),
    );
  }
}
