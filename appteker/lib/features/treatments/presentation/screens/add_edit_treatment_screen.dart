import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/theme/app_radius.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/core/providers/usecase_providers.dart';
import 'package:aheeapp/features/treatments/presentation/providers/treatments_provider.dart';
import 'package:aheeapp/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:aheeapp/features/notifications/presentation/providers/notifications_provider.dart';

import '../../../patients/presentation/providers/patient_details_provider.dart';
class AddEditTreatmentScreen extends ConsumerStatefulWidget {
  final String planId;
  final String? treatmentId;

  const AddEditTreatmentScreen({
    super.key,
    required this.planId,
    this.treatmentId,
  });

  @override
  ConsumerState<AddEditTreatmentScreen> createState() => _AddEditTreatmentScreenState();
}

class _AddEditTreatmentScreenState extends ConsumerState<AddEditTreatmentScreen> {
  final _formKey = GlobalKey<FormState>();
  
  late TextEditingController _nameController;
  late TextEditingController _dosageController;
  late TextEditingController _frequencyController;
  late TextEditingController _durationController;
  late TextEditingController _notesController;
  
  DateTime _startDate = DateTime.now();
  DurationUnit _selectedDurationUnit = DurationUnit.days;
  TreatmentStatus _selectedStatus = TreatmentStatus.active;
  
  bool _isLoading = false;
  bool _isInitLoading = false;
  Treatment? _existingTreatment;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _dosageController = TextEditingController();
    _frequencyController = TextEditingController();
    _durationController = TextEditingController();
    _notesController = TextEditingController();

    if (widget.treatmentId != null) {
      _loadTreatmentData();
    }
  }

  Future<void> _loadTreatmentData() async {
    setState(() => _isInitLoading = true);
    try {
      final useCases = ref.read(treatmentUseCasesProvider);
      _existingTreatment = await useCases.getTreatmentById(widget.treatmentId!);
      
      if (_existingTreatment != null) {
        _nameController.text = _existingTreatment!.name;
        _dosageController.text = _existingTreatment!.dosage;
        _frequencyController.text = _existingTreatment!.frequency;
        _durationController.text = _existingTreatment!.duration.toString();
        _notesController.text = _existingTreatment!.notes ?? '';
        _startDate = _existingTreatment!.startDate;
        _selectedDurationUnit = _existingTreatment!.durationUnit;
        _selectedStatus = _existingTreatment!.status;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ في تحميل بيانات العلاج: $e'), backgroundColor: AppColors.statusExpired),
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
    _nameController.dispose();
    _dosageController.dispose();
    _frequencyController.dispose();
    _durationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectStartDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _startDate,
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
        _startDate = pickedDate;
      });
    }
  }

  Future<void> _saveTreatment() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isLoading) return;

    final durationValue = int.tryParse(_durationController.text.trim());
    if (durationValue == null || durationValue <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مدة العلاج يجب أن تكون رقماً صحيحاً أكبر من صفر'), backgroundColor: AppColors.statusExpired),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final useCases = ref.read(treatmentUseCasesProvider);

      if (_existingTreatment == null) {
        // Create new
        final newTreatment = Treatment(
          id: const Uuid().v4(),
          planId: widget.planId,
          name: _nameController.text.trim(),
          dosage: _dosageController.text.trim(),
          frequency: _frequencyController.text.trim(),
          startDate: _startDate,
          duration: durationValue,
          durationUnit: _selectedDurationUnit,
          status: _selectedStatus,
          notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await useCases.createTreatment(newTreatment);
      } else {
        // Update existing
        final updatedTreatment = Treatment(
          id: _existingTreatment!.id,
          planId: widget.planId,
          name: _nameController.text.trim(),
          dosage: _dosageController.text.trim(),
          frequency: _frequencyController.text.trim(),
          startDate: _startDate,
          duration: durationValue,
          durationUnit: _selectedDurationUnit,
          status: _selectedStatus,
          notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          createdAt: _existingTreatment!.createdAt,
          updatedAt: DateTime.now(),
        );
        await useCases.updateTreatment(updatedTreatment);
      }

      ref.invalidate(treatmentsProvider);
      ref.invalidate(dashboardProvider);
      ref.invalidate(notificationsProvider);
      ref.invalidate(patientDetailsProvider);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ العلاج بنجاح'), backgroundColor: AppColors.statusActive),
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
    final isEditing = widget.treatmentId != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'تعديل بيانات العلاج' : 'إضافة علاج جديد'),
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
                      controller: _nameController,
                      label: 'اسم العلاج *',
                      icon: Icons.medication_outlined,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return 'الرجاء إدخال اسم العلاج';
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            controller: _dosageController,
                            label: 'الجرعة *',
                            icon: Icons.science_outlined,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) return 'مطلوب';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s16),
                        Expanded(
                          child: _buildTextField(
                            controller: _frequencyController,
                            label: 'التكرار *',
                            icon: Icons.repeat_outlined,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) return 'مطلوب';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _selectStartDate,
                            child: InputDecorator(
                              decoration: _buildInputDecoration('تاريخ البداية *', Icons.date_range),
                              child: Text(
                                '${_startDate.year}/${_startDate.month.toString().padLeft(2, '0')}/${_startDate.day.toString().padLeft(2, '0')}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: _buildTextField(
                            controller: _durationController,
                            label: 'المدة *',
                            icon: Icons.timer_outlined,
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) return 'مطلوب';
                              if (int.tryParse(value.trim()) == null) return 'يجب أن يكون رقماً';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s16),
                        Expanded(
                          flex: 3,
                          child: DropdownButtonFormField<DurationUnit>(
                            initialValue: _selectedDurationUnit,
                            decoration: _buildInputDecoration('الوحدة *', Icons.category_outlined),
                            items: const [
                              DropdownMenuItem(value: DurationUnit.days, child: Text('أيام')),
                              DropdownMenuItem(value: DurationUnit.weeks, child: Text('أسابيع')),
                              DropdownMenuItem(value: DurationUnit.months, child: Text('أشهر')),
                              DropdownMenuItem(value: DurationUnit.years, child: Text('سنوات')),
                            ],
                            onChanged: (value) {
                              if (value != null) setState(() => _selectedDurationUnit = value);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    DropdownButtonFormField<TreatmentStatus>(
                      initialValue: _selectedStatus,
                      decoration: _buildInputDecoration('الحالة *', Icons.info_outline),
                      items: const [
                        DropdownMenuItem(value: TreatmentStatus.active, child: Text('نشط')),
                        DropdownMenuItem(value: TreatmentStatus.paused, child: Text('متوقف')),
                        DropdownMenuItem(value: TreatmentStatus.completed, child: Text('مكتمل')),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _selectedStatus = value);
                      },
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
                      onPressed: _isLoading ? null : _saveTreatment,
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
      errorStyle: const TextStyle(height: 0.8), // To prevent layout jumps when error shows
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      decoration: _buildInputDecoration(label, icon),
    );
  }
}
