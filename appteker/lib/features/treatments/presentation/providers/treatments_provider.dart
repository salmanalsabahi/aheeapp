import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/core/providers/usecase_providers.dart';
import 'package:aheeapp/core/providers/selection_providers.dart';

final treatmentsProvider = AsyncNotifierProvider<TreatmentsNotifier, List<Treatment>>(() {
  return TreatmentsNotifier();
});

class TreatmentsNotifier extends AsyncNotifier<List<Treatment>> {
  @override
  Future<List<Treatment>> build() async {
    return _fetchTreatments();
  }

  Future<List<Treatment>> _fetchTreatments() async {
    final planId = ref.watch(selectedPlanIdProvider);
    if (planId == null) return [];
    final useCases = ref.read(treatmentUseCasesProvider);
    return await useCases.getTreatmentsByPlanId(planId);
  }

  Future<void> loadTreatments() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchTreatments());
  }

  Future<void> addTreatment(Treatment treatment) async {
    try {
      final useCases = ref.read(treatmentUseCasesProvider);
      await useCases.createTreatment(treatment);
      await loadTreatments();
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateTreatment(Treatment treatment) async {
    try {
      final useCases = ref.read(treatmentUseCasesProvider);
      await useCases.updateTreatment(treatment);
      await loadTreatments();
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> deleteTreatment(String id) async {
    try {
      final useCases = ref.read(treatmentUseCasesProvider);
      await useCases.deleteTreatment(id);
      await loadTreatments();
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}
