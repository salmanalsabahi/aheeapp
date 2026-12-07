import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:aheeapp/core/providers/usecase_providers.dart';

final dashboardProvider = AsyncNotifierProvider<DashboardNotifier, DashboardSummary>(() {
  return DashboardNotifier();
});

class DashboardNotifier extends AsyncNotifier<DashboardSummary> {
  @override
  Future<DashboardSummary> build() async {
    return _fetchDashboard();
  }

  Future<DashboardSummary> _fetchDashboard() async {
    final useCase = ref.read(getDashboardSummaryUseCaseProvider);
    return await useCase.execute();
  }

  Future<void> loadDashboard() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchDashboard());
  }
}
