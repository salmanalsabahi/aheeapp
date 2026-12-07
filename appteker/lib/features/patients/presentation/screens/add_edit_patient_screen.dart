import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/theme/app_radius.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/core/providers/usecase_providers.dart';
import 'package:aheeapp/features/patients/presentation/providers/patients_provider.dart';
import 'package:aheeapp/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:aheeapp/features/notifications/presentation/providers/notifications_provider.dart';

class AddEditPatientScreen extends ConsumerStatefulWidget {
  final String? patientId;

  const AddEditPatientScreen({
    super.key,
    this.patientId,
  });

  @override
  ConsumerState<AddEditPatientScreen> createState() => _AddEditPatientScreenState();
}

class _AddEditPatientScreenState extends ConsumerState<AddEditPatientScreen> {
  final _formKey = GlobalKey<FormState>();
  
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _addressController;
  late TextEditingController _notesController;
  
  Gender? _selectedGender;
  DateTime? _selectedDateOfBirth;
  
  bool _isLoading = false;
  bool _isInitLoading = false;
  Patient? _existingPatient;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _phoneController = TextEditingController();
    _addressController = TextEditingController();
    _notesController = TextEditingController();

    if (widget.patientId != null) {
      _loadPatientData();
    }
  }

  Future<void> _loadPatientData() async {
    setState(() => _isInitLoading = true);
    try {
      final patientUseCases = ref.read(patientUseCasesProvider);
      _existingPatient = await patientUseCases.getPatientById(widget.patientId!);
      
      if (_existingPatient != null) {
        _nameController.text = _existingPatient!.fullName;
        _phoneController.text = _existingPatient!.phone ?? '';
        _addressController.text = _existingPatient!.address ?? '';
        _notesController.text = _existingPatient!.notes ?? '';
        _selectedGender = _existingPatient!.gender;
        _selectedDateOfBirth = _existingPatient!.dateOfBirth;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ في تحميل بيانات المريض: $e'), backgroundColor: AppColors.statusExpired),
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
    _phoneController.dispose();
    _addressController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDateOfBirth() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDateOfBirth ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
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
        _selectedDateOfBirth = pickedDate;
      });
    }
  }

  Future<void> _savePatient() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      final patientUseCases = ref.read(patientUseCasesProvider);

      if (_existingPatient == null) {
        // Create new
        final newPatient = Patient(
          id: const Uuid().v4(),
          fullName: _nameController.text.trim(),
          phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
          gender: _selectedGender,
          dateOfBirth: _selectedDateOfBirth,
          address: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
          notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await patientUseCases.createPatient(newPatient);
      } else {
        // Update existing
        final updatedPatient = _existingPatient!.copyWith(
          fullName: _nameController.text.trim(),
          phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
          gender: _selectedGender,
          dateOfBirth: _selectedDateOfBirth,
          address: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
          notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          updatedAt: DateTime.now(),
        );
        await patientUseCases.updatePatient(updatedPatient);
      }

      // Refresh lists
      ref.invalidate(patientsProvider);
      ref.invalidate(dashboardProvider);
      ref.invalidate(notificationsProvider);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ بيانات المريض بنجاح'), backgroundColor: AppColors.statusActive),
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
    final isEditing = widget.patientId != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'تعديل بيانات المريض' : 'إضافة مريض جديد'),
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
                      label: 'الاسم الكامل *',
                      icon: Icons.person_outline,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'الرجاء إدخال اسم المريض';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    _buildTextField(
                      controller: _phoneController,
                      label: 'رقم الهاتف',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<Gender>(
                            initialValue: _selectedGender,
                            decoration: _buildInputDecoration('الجنس', Icons.people_outline),
                            items: const [
                              DropdownMenuItem(value: Gender.male, child: Text('ذكر')),
                              DropdownMenuItem(value: Gender.female, child: Text('أنثى')),
                            ],
                            onChanged: (value) {
                              setState(() {
                                _selectedGender = value;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s16),
                        Expanded(
                          child: InkWell(
                            onTap: _selectDateOfBirth,
                            child: InputDecorator(
                              decoration: _buildInputDecoration('تاريخ الميلاد', Icons.cake_outlined),
                              child: Text(
                                _selectedDateOfBirth != null
                                    ? '${_selectedDateOfBirth!.year}/${_selectedDateOfBirth!.month.toString().padLeft(2, '0')}/${_selectedDateOfBirth!.day.toString().padLeft(2, '0')}'
                                    : 'اختياري',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: _selectedDateOfBirth != null ? Theme.of(context).colorScheme.onSurface : AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    _buildTextField(
                      controller: _addressController,
                      label: 'العنوان',
                      icon: Icons.location_on_outlined,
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
                      onPressed: _isLoading ? null : _savePatient,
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
