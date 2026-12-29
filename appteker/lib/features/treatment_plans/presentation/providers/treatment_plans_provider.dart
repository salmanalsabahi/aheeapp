import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/core/providers/team_sync_provider.dart';
import 'package:aheeapp/features/treatment_plans/domain/entities/treatment_plan.dart';
import 'package:aheeapp/core/providers/usecase_providers.dart';
import 'package:aheeapp/core/providers/selection_providers.dart';

final treatmentPlansProvider = AsyncNotifierProvider<TreatmentPlansNotifier, List<TreatmentPlan>>(() {
  return TreatmentPlansNotifier();
});

class TreatmentPlansNotifier extends AsyncNotifier<List<TreatmentPlan>> {
  @override
  Future<List<TreatmentPlan>> build() async {
    return _fetchPlans();
  }

  Future<List<TreatmentPlan>> _fetchPlans() async {
    final patientId = ref.watch(selectedPatientIdProvider);
    if (patientId == null) return [];
    final useCases = ref.read(treatmentPlanUseCasesProvider);
    return await useCases.getPlansByPatientId(patientId);
  }

  Future<void> loadPlans() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchPlans());
  }

  Future<void> addPlan(TreatmentPlan plan) async {
    try {
      final useCases = ref.read(treatmentPlanUseCasesProvider);
      await useCases.createPlan(plan);
      await loadPlans();
      unawaited(ref.read(teamSyncProvider.notifier).publishPlan(plan));
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updatePlan(TreatmentPlan plan) async {
    try {
      final useCases = ref.read(treatmentPlanUseCasesProvider);
      await useCases.updatePlan(plan);
      await loadPlans();
      unawaited(ref.read(teamSyncProvider.notifier).publishPlan(plan));
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> deletePlan(String id) async {
    try {
      final useCases = ref.read(treatmentPlanUseCasesProvider);
      await useCases.deletePlan(id);
      await loadPlans();
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}
