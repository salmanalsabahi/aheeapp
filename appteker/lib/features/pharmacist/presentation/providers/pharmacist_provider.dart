import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/providers/database_provider.dart';
import 'package:aheeapp/core/providers/team_sync_provider.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/pharmacist/data/repositories/pharmacist_repository.dart';
import 'package:aheeapp/features/pharmacist/domain/entities/pharmacy_models.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

final pharmacistRepositoryProvider = Provider<PharmacistRepository>((ref) {
  return PharmacistRepository(ref.watch(databaseProvider));
});

class PharmacistWorkspaceData {
  final List<PharmacyDrugItem> drugs;
  final List<DispenseRecord> dispenses;
  final List<RepStockDrop> repDrops;

  const PharmacistWorkspaceData({
    this.drugs = const [],
    this.dispenses = const [],
    this.repDrops = const [],
  });
}

final pharmacistWorkspaceProvider =
    AsyncNotifierProvider<PharmacistWorkspaceNotifier, PharmacistWorkspaceData>(
  PharmacistWorkspaceNotifier.new,
);

class PharmacistWorkspaceNotifier
    extends AsyncNotifier<PharmacistWorkspaceData> {
  String? get _currentUserId => ref.watch(authProvider).asData?.value?.id;

  @override
  Future<PharmacistWorkspaceData> build() async {
    final userId = _currentUserId;
    if (userId == null) {
      return const PharmacistWorkspaceData();
    }
    final repo = ref.read(pharmacistRepositoryProvider);
    final prefs = ref.read(sharedPreferencesProvider);
    await repo.migrateFromPrefsIfNeeded(userId, prefs);
    return _fetchForUser(userId);
  }

  Future<PharmacistWorkspaceData> _fetchForUser(String userId) async {
    final repo = ref.read(pharmacistRepositoryProvider);
    final drugs = await repo.getDrugs(userId);
    final dispenses = await repo.getDispenses(userId);
    final repDrops = await repo.getRepDrops(userId);
    drugs.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
    return PharmacistWorkspaceData(
      drugs: drugs,
      dispenses: dispenses,
      repDrops: repDrops,
    );
  }

  Future<void> _reload(String userId) async {
    state = AsyncValue.data(await _fetchForUser(userId));
  }

  Future<void> upsertDrug(PharmacyDrugItem item) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await ref.read(pharmacistRepositoryProvider).upsertDrug(userId, item);
    await _reload(userId);
    unawaited(ref.read(teamSyncProvider.notifier).publishPharmacyDrug(item));
  }

  Future<void> adjustStock(String drugId, int delta) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await ref
        .read(pharmacistRepositoryProvider)
        .adjustDrugStock(userId, drugId, delta);
    await _reload(userId);
    final updated =
        state.asData?.value.drugs.where((d) => d.id == drugId).firstOrNull;
    if (updated != null) {
      unawaited(
          ref.read(teamSyncProvider.notifier).publishPharmacyDrug(updated));
    }
  }

  Future<void> deleteDrug(String drugId) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await ref.read(pharmacistRepositoryProvider).deleteDrug(userId, drugId);
    await _reload(userId);
  }

  Future<void> recordDispense(
    DispenseRecord record, {
    bool deductFromStock = false,
  }) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await ref.read(pharmacistRepositoryProvider).recordDispense(
          userId,
          record,
          deductFromStock: deductFromStock,
        );
    await _reload(userId);
  }

  Future<void> deleteDispense(String recordId) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await ref
        .read(pharmacistRepositoryProvider)
        .deleteDispense(userId, recordId);
    await _reload(userId);
  }

  Future<void> recordRepDrop(
    RepStockDrop drop, {
    bool deductFromWarehouse = false,
  }) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await ref.read(pharmacistRepositoryProvider).recordRepDrop(
          userId,
          drop,
          deductFromWarehouse: deductFromWarehouse,
        );
    await _reload(userId);
    unawaited(ref.read(teamSyncProvider.notifier).publishRepDrop(drop));
  }

  Future<void> upsertRepDrop(RepStockDrop drop) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await ref.read(pharmacistRepositoryProvider).upsertRepDrop(userId, drop);
    await _reload(userId);
    unawaited(ref.read(teamSyncProvider.notifier).publishRepDrop(drop));
  }

  Future<void> adjustRepSold(RepStockDrop drop, int delta) async {
    final maxSold = (drop.totalDeliveredWithBonus - drop.returnedQty)
        .clamp(0, 999999);
    final nextSold = (drop.soldQty + delta).clamp(0, maxSold);
    if (nextSold == drop.soldQty) return;
    await upsertRepDrop(
      drop.copyWith(soldQty: nextSold, updatedAt: DateTime.now()),
    );
  }

  Future<void> deleteRepDrop(String dropId) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await ref.read(pharmacistRepositoryProvider).deleteRepDrop(userId, dropId);
    await _reload(userId);
  }
}
