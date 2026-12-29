import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/providers/repository_providers.dart';
import 'package:aheeapp/core/services/team_sync_service.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_provider.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/patients/presentation/providers/patients_provider.dart';
import 'package:aheeapp/features/pharmacist/domain/entities/pharmacy_models.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';
import 'package:aheeapp/features/treatment_plans/domain/entities/treatment_plan.dart';
import 'package:aheeapp/features/treatment_plans/presentation/providers/treatment_plans_provider.dart';

final teamSyncServiceProvider = Provider<TeamSyncService>((ref) {
  return TeamSyncService(ref.watch(sharedPreferencesProvider));
});

final teamSyncProvider =
    NotifierProvider<TeamSyncNotifier, TeamSessionState>(TeamSyncNotifier.new);

class TeamSyncNotifier extends Notifier<TeamSessionState> {
  StreamSubscription<TeamEventRecord>? _sseSub;
  Timer? _reconnectTimer;
  final Set<String> _processedEventIds = {};
  bool _syncing = false;

  @override
  TeamSessionState build() {
    final service = ref.read(teamSyncServiceProvider);
    final saved = service.loadSavedSession();

    ref.onDispose(() {
      _sseSub?.cancel();
      _reconnectTimer?.cancel();
    });

    if (saved.isInTeam) {
      Future.microtask(() => _startLiveLoop());
    }
    return saved;
  }

  void _startLiveLoop() {
    _connectSse();
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!state.isInTeam) return;
      unawaited(syncNow(silent: true));
      if (!state.isConnected) {
        _connectSse();
      }
    });
  }

  void _connectSse() {
    if (!state.isInTeam) return;
    _sseSub?.cancel();
    final service = ref.read(teamSyncServiceProvider);
    _sseSub = service
        .connectStream(
          token: state.token,
          since: state.lastSeq,
          onStatus: (connected) {
            if (state.isInTeam && state.isConnected != connected) {
              state = state.copyWith(isConnected: connected);
            }
          },
        )
        .listen(
          (event) {
            unawaited(_handleRemoteEvent(event, notifyUser: true));
          },
          onDone: () {
            if (state.isInTeam) {
              state = state.copyWith(isConnected: false);
            }
          },
        );
  }

  Future<void> createTeam({
    required String businessName,
    required String ownerName,
    String phone = '',
  }) async {
    final service = ref.read(teamSyncServiceProvider);
    final session = await service.createTeam(
      businessName: businessName,
      ownerName: ownerName,
      phone: phone,
    );
    state = session;
    await publishOwnerSnapshot();
    _startLiveLoop();
  }

  Future<TeamInviteItem> createInvite({
    required String memberName,
    required TeamRole role,
    String phone = '',
  }) async {
    if (!state.isOwner) {
      throw const TeamSyncException('فقط المدير يمكنه إنشاء دعوات.');
    }
    return ref.read(teamSyncServiceProvider).createInvite(
          token: state.token,
          memberName: memberName,
          role: role,
          phone: phone,
        );
  }

  Future<void> joinTeam({
    required String codeOrLink,
    String deviceName = '',
  }) async {
    final service = ref.read(teamSyncServiceProvider);
    final res = await service.joinTeam(
      codeOrLink: codeOrLink,
      deviceName: deviceName,
    );
    state = res.session;
    await _applySnapshot(res.snapshot);
    await syncNow(silent: true);
    _startLiveLoop();
  }

  Future<void> leaveTeam() async {
    _sseSub?.cancel();
    _reconnectTimer?.cancel();
    _processedEventIds.clear();
    await ref.read(teamSyncServiceProvider).clearSession();
    state = const TeamSessionState();
  }

  void dismissBanner() {
    if (state.lastBannerMessage != null) {
      state = state.copyWith(clearBanner: true);
    }
  }

  Future<({List<TeamMemberSummary> members, List<TeamInviteItem> invites})>
      fetchRoster() async {
    if (!state.isInTeam) {
      return (
        members: const <TeamMemberSummary>[],
        invites: const <TeamInviteItem>[],
      );
    }
    final res = await ref.read(teamSyncServiceProvider).fetchRoster(state.token);
    return (members: res.members, invites: res.invites);
  }

  Future<void> revokeMember(String memberId) async {
    if (!state.isOwner) return;
    await ref.read(teamSyncServiceProvider).revokeMember(state.token, memberId);
  }

  Future<int> syncNow({bool silent = false}) async {
    if (!state.isInTeam || _syncing) return 0;
    _syncing = true;
    try {
      final res = await ref
          .read(teamSyncServiceProvider)
          .fetchEvents(token: state.token, since: state.lastSeq);
      await _applySnapshot(res.snapshot);
      int applied = 0;
      for (final evt in res.events) {
        if (await _handleRemoteEvent(evt, notifyUser: !silent)) {
          applied++;
        }
      }
      if (res.latestSeq > state.lastSeq) {
        state = state.copyWith(lastSeq: res.latestSeq);
        await ref.read(teamSyncServiceProvider).saveSession(state);
      }
      return applied;
    } catch (_) {
      return 0;
    } finally {
      _syncing = false;
    }
  }

  Future<void> publishOwnerSnapshot() async {
    if (!state.isOwner) return;
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null || userId.isEmpty) return;

    final mRepo = ref.read(merchantRepositoryProvider);
    final pRepo = ref.read(pharmacistRepositoryProvider);
    final ptRepo = ref.read(patientRepositoryProvider);
    final plRepo = ref.read(treatmentPlanRepositoryProvider);

    final products = await mRepo.getProducts(userId);
    final parties = await mRepo.getParties(userId);
    final drugs = await pRepo.getDrugs(userId);
    final drops = await pRepo.getRepDrops(userId);
    final patients = await ptRepo.getAllPatients();
    final plans = await plRepo.getAllPlans();

    await _pushSafe('team_snapshot', {
      'merchantProducts': products.map((e) => e.toJson()).toList(),
      'merchantParties': parties.map((e) => e.toJson()).toList(),
      'pharmacyDrugs': drugs.map((e) => e.toJson()).toList(),
      'pharmacyRepDrops': drops.map((e) => e.toJson()).toList(),
      'clinicPatients': patients.map(_patientToJson).toList(),
      'clinicPlans': plans.map(_planToJson).toList(),
    });
  }

  Future<void> publishMerchantProduct(MerchantProduct product) async {
    if (!state.isOwner) return;
    await _pushSafe('merchant_product', product.toJson());
  }

  Future<void> publishMerchantSale(MerchantInvoice invoice) async {
    if (!state.isOwner && !state.isCashier) return;
    await _pushSafe('merchant_sale', invoice.toJson());
  }

  Future<void> publishPartyPayment(String partyId, double amount) async {
    if (!state.isOwner && !state.isCashier) return;
    await _pushSafe('merchant_party_payment', {
      'partyId': partyId,
      'amount': amount,
    });
  }

  Future<void> publishPharmacyDrug(PharmacyDrugItem drug) async {
    if (!state.isOwner) return;
    await _pushSafe('pharmacy_drug', drug.toJson());
  }

  Future<void> publishRepDrop(RepStockDrop drop) async {
    if (!state.isOwner && !state.isRep) return;
    await _pushSafe('pharmacy_rep_drop', drop.toJson());
  }

  Future<void> publishPatient(Patient patient) async {
    if (!state.isOwner && !state.isSecretary) return;
    await _pushSafe('clinic_patient', _patientToJson(patient));
  }

  Future<void> publishPlan(TreatmentPlan plan) async {
    if (!state.isOwner && !state.isSecretary) return;
    await _pushSafe('clinic_plan', _planToJson(plan));
  }

  Future<void> _pushSafe(String type, Map<String, dynamic> payload) async {
    if (!state.isInTeam) return;
    try {
      final seq = await ref.read(teamSyncServiceProvider).pushEvent(
            token: state.token,
            type: type,
            payload: payload,
          );
      if (seq > state.lastSeq) {
        state = state.copyWith(lastSeq: seq);
        await ref.read(teamSyncServiceProvider).saveSession(state);
      }
    } catch (_) {}
  }

  Future<bool> _handleRemoteEvent(
    TeamEventRecord event, {
    required bool notifyUser,
  }) async {
    if (_processedEventIds.contains(event.id)) {
      return false;
    }
    _processedEventIds.add(event.id);
    if (_processedEventIds.length > 500) {
      _processedEventIds.remove(_processedEventIds.first);
    }

    if (event.seq > state.lastSeq) {
      state = state.copyWith(lastSeq: event.seq);
      unawaited(ref.read(teamSyncServiceProvider).saveSession(state));
    }

    // Ignore events emitted by this exact device/member
    if (event.actorId == state.memberId) {
      return false;
    }

    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null || userId.isEmpty) return false;

    String? banner;
    if (event.type == 'merchant_product') {
      final product = MerchantProduct.fromJson(event.payload);
      await ref.read(merchantRepositoryProvider).upsertProduct(userId, product);
      ref.invalidate(merchantWorkspaceProvider);
      banner = 'تحديث مخزون (${product.name}) من ${event.actorName}';
    } else if (event.type == 'merchant_sale') {
      final invoice = MerchantInvoice.fromJson(event.payload);
      await ref.read(merchantRepositoryProvider).recordInvoice(userId, invoice);
      ref.invalidate(merchantWorkspaceProvider);
      banner = 'فاتورة بيع جديدة (${invoice.totalAmount.toStringAsFixed(0)}) من ${event.actorName}';
    } else if (event.type == 'merchant_party_payment') {
      final partyId = event.payload['partyId'] as String? ?? '';
      final amount = (event.payload['amount'] as num?)?.toDouble() ?? 0;
      if (partyId.isNotEmpty && amount > 0) {
        await ref
            .read(merchantRepositoryProvider)
            .recordPartyPayment(userId, partyId, amount);
        ref.invalidate(merchantWorkspaceProvider);
        banner = 'تحصيل دفعة بقيمة ${amount.toStringAsFixed(0)} من ${event.actorName}';
      }
    } else if (event.type == 'pharmacy_drug') {
      final drug = PharmacyDrugItem.fromJson(event.payload);
      await ref.read(pharmacistRepositoryProvider).upsertDrug(userId, drug);
      ref.invalidate(pharmacistWorkspaceProvider);
      banner = 'تحديث دواء (${drug.tradeName}) من ${event.actorName}';
    } else if (event.type == 'pharmacy_rep_drop') {
      final drop = RepStockDrop.fromJson(event.payload);
      await ref.read(pharmacistRepositoryProvider).upsertRepDrop(userId, drop);
      ref.invalidate(pharmacistWorkspaceProvider);
      banner = 'حركة مندوب: ${drop.pharmacyName} (${drop.drugName}) من ${event.actorName}';
    } else if (event.type == 'clinic_patient') {
      final patient = _patientFromJson(event.payload);
      final ptRepo = ref.read(patientRepositoryProvider);
      final existing = await ptRepo.getPatientById(patient.id);
      if (existing == null) {
        await ptRepo.createPatient(patient);
      } else {
        await ptRepo.updatePatient(patient);
      }
      ref.invalidate(patientsProvider);
      banner = 'تسجيل/تحديث مريض (${patient.fullName}) من ${event.actorName}';
    } else if (event.type == 'clinic_plan') {
      final plan = _planFromJson(event.payload);
      final plRepo = ref.read(treatmentPlanRepositoryProvider);
      final existing = await plRepo.getPlanById(plan.id);
      if (existing == null) {
        await plRepo.createPlan(plan);
      } else {
        await plRepo.updatePlan(plan);
      }
      ref.invalidate(treatmentPlansProvider);
      banner = 'تحديث خطة/موعد (${plan.title}) من ${event.actorName}';
    } else if (event.type == 'team_snapshot') {
      await _applySnapshot(event.payload);
      banner = 'تمت مزامنة بيانات الفريق من ${event.actorName}';
    }

    if (banner != null) {
      final nextFeed = [event, ...state.recentEvents].take(20).toList();
      state = state.copyWith(
        recentEvents: nextFeed,
        lastBannerMessage: notifyUser ? banner : null,
      );
      return true;
    }
    return false;
  }

  Future<void> _applySnapshot(Map<String, dynamic> snap) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null || userId.isEmpty || snap.isEmpty) return;

    final mRepo = ref.read(merchantRepositoryProvider);
    final pRepo = ref.read(pharmacistRepositoryProvider);
    final ptRepo = ref.read(patientRepositoryProvider);
    final plRepo = ref.read(treatmentPlanRepositoryProvider);

    final rawProds = snap['merchantProducts'] as List<dynamic>? ?? const [];
    for (final item in rawProds.whereType<Map>()) {
      await mRepo.upsertProduct(
        userId,
        MerchantProduct.fromJson(Map<String, dynamic>.from(item)),
      );
    }
    final rawParties = snap['merchantParties'] as List<dynamic>? ?? const [];
    for (final item in rawParties.whereType<Map>()) {
      await mRepo.upsertParty(
        userId,
        MerchantParty.fromJson(Map<String, dynamic>.from(item)),
      );
    }
    final rawDrugs = snap['pharmacyDrugs'] as List<dynamic>? ?? const [];
    for (final item in rawDrugs.whereType<Map>()) {
      await pRepo.upsertDrug(
        userId,
        PharmacyDrugItem.fromJson(Map<String, dynamic>.from(item)),
      );
    }
    final rawDrops = snap['pharmacyRepDrops'] as List<dynamic>? ?? const [];
    for (final item in rawDrops.whereType<Map>()) {
      await pRepo.upsertRepDrop(
        userId,
        RepStockDrop.fromJson(Map<String, dynamic>.from(item)),
      );
    }
    final rawPatients = snap['clinicPatients'] as List<dynamic>? ?? const [];
    for (final item in rawPatients.whereType<Map>()) {
      final p = _patientFromJson(Map<String, dynamic>.from(item));
      if (p.id.isEmpty || p.fullName.isEmpty) continue;
      if (await ptRepo.getPatientById(p.id) == null) {
        await ptRepo.createPatient(p);
      } else {
        await ptRepo.updatePatient(p);
      }
    }
    final rawPlans = snap['clinicPlans'] as List<dynamic>? ?? const [];
    for (final item in rawPlans.whereType<Map>()) {
      final pl = _planFromJson(Map<String, dynamic>.from(item));
      if (pl.id.isEmpty || pl.patientId.isEmpty) continue;
      if (await plRepo.getPlanById(pl.id) == null) {
        await plRepo.createPlan(pl);
      } else {
        await plRepo.updatePlan(pl);
      }
    }

    if (rawProds.isNotEmpty || rawParties.isNotEmpty) {
      ref.invalidate(merchantWorkspaceProvider);
    }
    if (rawDrugs.isNotEmpty || rawDrops.isNotEmpty) {
      ref.invalidate(pharmacistWorkspaceProvider);
    }
    if (rawPatients.isNotEmpty) {
      ref.invalidate(patientsProvider);
    }
    if (rawPlans.isNotEmpty) {
      ref.invalidate(treatmentPlansProvider);
    }
  }

  static Map<String, dynamic> _patientToJson(Patient p) => {
        'id': p.id,
        'fullName': p.fullName,
        'phone': p.phone,
        'gender': p.gender?.name,
        'dateOfBirth': p.dateOfBirth?.toIso8601String(),
        'address': p.address,
        'notes': p.notes,
        'createdAt': p.createdAt.toIso8601String(),
        'updatedAt': p.updatedAt.toIso8601String(),
      };

  static Patient _patientFromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final gRaw = json['gender'] as String?;
    return Patient(
      id: json['id'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      phone: json['phone'] as String?,
      gender: gRaw == 'male'
          ? Gender.male
          : (gRaw == 'female' ? Gender.female : null),
      dateOfBirth: json['dateOfBirth'] != null
          ? DateTime.tryParse(json['dateOfBirth'] as String)
          : null,
      address: json['address'] as String?,
      notes: json['notes'] as String?,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
    );
  }

  static Map<String, dynamic> _planToJson(TreatmentPlan pl) => {
        'id': pl.id,
        'patientId': pl.patientId,
        'title': pl.title,
        'description': pl.description,
        'startDate': pl.startDate.toIso8601String(),
        'endDate': pl.endDate?.toIso8601String(),
        'notes': pl.notes,
        'createdAt': pl.createdAt.toIso8601String(),
        'updatedAt': pl.updatedAt.toIso8601String(),
      };

  static TreatmentPlan _planFromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return TreatmentPlan(
      id: json['id'] as String? ?? '',
      patientId: json['patientId'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      startDate: DateTime.tryParse(json['startDate'] as String? ?? '') ?? now,
      endDate: json['endDate'] != null
          ? DateTime.tryParse(json['endDate'] as String)
          : null,
      notes: json['notes'] as String?,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
    );
  }
}
