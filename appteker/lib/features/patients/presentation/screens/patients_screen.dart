import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/patients/presentation/providers/patients_provider.dart';
import 'package:aheeapp/features/patients/presentation/widgets/patient_card.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/app/routes.dart';

class PatientsScreen extends ConsumerStatefulWidget {
  const PatientsScreen({super.key});

  @override
  ConsumerState<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends ConsumerState<PatientsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(patientsProvider.notifier).loadPatients();
    });
    _searchController.addListener(() {
      if (!mounted) return;
      setState(() {
        _searchQuery = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await ref.read(patientsProvider.notifier).loadPatients();
  }

  List<Patient> _getFilteredPatients(List<Patient> allPatients) {
    if (_searchQuery.isEmpty) return allPatients;

    return allPatients.where((patient) {
      final matchName = patient.fullName.toLowerCase().contains(_searchQuery);
      final matchPhone = patient.phone?.contains(_searchQuery) ?? false;
      return matchName || matchPhone;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final patientsState = ref.watch(patientsProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('المرضى', style: Theme.of(context).textTheme.headlineSmall),
            Text(
              'إدارة ومتابعة المرضى',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        toolbarHeight: 80,
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'patients_add_fab',
        onPressed: () {
          Navigator.pushNamed(context, AppRoutes.addEditPatient);
        },
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: Column(
        children: [
          Padding(
            padding: AppSpacing.edgeInsetsAll16,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'البحث بالاسم أو رقم الهاتف...',
                prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),
          Expanded(
            child: patientsState.when(
              data: (allPatients) {
                if (allPatients.isEmpty) {
                  return _buildEmptyState();
                }

                final filteredPatients = _getFilteredPatients(allPatients);

                if (filteredPatients.isEmpty) {
                  return _buildNoSearchResults();
                }

                return RefreshIndicator(
                  onRefresh: _onRefresh,
                  child: ListView.separated(
                    padding: AppSpacing.edgeInsetsH16.copyWith(bottom: 80),
                    itemCount: filteredPatients.length,
                    separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.s12),
                    itemBuilder: (context, index) {
                      final patient = filteredPatients[index];
                      return PatientCard(
                        patient: patient,
                        onTap: () {
                          Navigator.pushNamed(
                            context,
                            AppRoutes.patientDetails,
                            arguments: {'patientId': patient.id},
                          );
                        },
                      );
                    },
                  ),
                );
              },
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
              error: (error, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.statusExpired, size: 48),
                    const SizedBox(height: AppSpacing.s16),
                    Text('حدث خطأ أثناء تحميل البيانات', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.s16),
                    ElevatedButton(
                      onPressed: _onRefresh,
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.group_off_outlined, size: 64, color: AppColors.textSecondary.withValues(alpha: 0.5)),
          const SizedBox(height: AppSpacing.s16),
          Text(
            'لا يوجد مرضى حتى الآن',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'أضف أول مريض لبدء متابعة علاجه',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildNoSearchResults() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 64, color: AppColors.textSecondary.withValues(alpha: 0.5)),
          const SizedBox(height: AppSpacing.s16),
          Text(
            'لم يتم العثور على نتائج',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'تأكد من كتابة الاسم أو رقم الهاتف بشكل صحيح',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
