import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/providers/database_provider.dart';
import 'package:aheeapp/core/providers/team_sync_provider.dart';
import 'package:aheeapp/core/services/ecosystem_bridge_service.dart';
import 'package:aheeapp/core/services/local_notification_service.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/merchant/data/repositories/merchant_repository.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_settings_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';
import 'package:aheeapp/features/time_management/presentation/providers/time_management_provider.dart';

const String _merchantTrackedNotifIdsKey = 'merchant_scheduled_notif_ids';

final merchantRepositoryProvider = Provider<MerchantRepository>((ref) {
  return MerchantRepository(ref.watch(databaseProvider));
});

class MerchantWorkspaceData {
  final List<MerchantProduct> products;
  final List<MerchantParty> parties;
  final List<MerchantInvoice> invoices;
  final List<MerchantExpense> expenses;

  const MerchantWorkspaceData({
    this.products = const [],
    this.parties = const [],
    this.invoices = const [],
    this.expenses = const [],
  });

  double get todaySalesTotal {
    final now = DateTime.now();
    return invoices
        .where((i) =>
            i.invoiceType == MerchantInvoiceType.sale &&
            i.createdAt.year == now.year &&
            i.createdAt.month == now.month &&
            i.createdAt.day == now.day)
        .fold<double>(0, (sum, i) => sum + i.totalAmount);
  }

  double get todayProfitTotal {
    final now = DateTime.now();
    return invoices
        .where((i) =>
            i.invoiceType == MerchantInvoiceType.sale &&
            i.createdAt.year == now.year &&
            i.createdAt.month == now.month &&
            i.createdAt.day == now.day)
        .fold<double>(0, (sum, i) => sum + i.profitAmount);
  }

  double get monthSalesTotal {
    final now = DateTime.now();
    return invoices
        .where((i) =>
            i.invoiceType == MerchantInvoiceType.sale &&
            i.createdAt.year == now.year &&
            i.createdAt.month == now.month)
        .fold<double>(0, (sum, i) => sum + i.totalAmount);
  }

  double get monthGrossProfit {
    final now = DateTime.now();
    return invoices
        .where((i) =>
            i.invoiceType == MerchantInvoiceType.sale &&
            i.createdAt.year == now.year &&
            i.createdAt.month == now.month)
        .fold<double>(0, (sum, i) => sum + i.profitAmount);
  }

  double get monthExpensesTotal {
    final now = DateTime.now();
    return expenses
        .where((e) =>
            e.spentAt.year == now.year && e.spentAt.month == now.month)
        .fold<double>(0, (sum, e) => sum + e.amount);
  }

  double get netMonthProfit => monthGrossProfit - monthExpensesTotal;

  double get totalReceivable => parties
      .where((p) => p.partyType == MerchantPartyType.customer && p.balance > 0)
      .fold<double>(0, (sum, p) => sum + p.balance);

  double get totalPayable => parties
      .where((p) => p.partyType == MerchantPartyType.supplier && p.balance > 0)
      .fold<double>(0, (sum, p) => sum + p.balance);

  int get lowStockCount => products.where((p) => p.isLowStock).length;
}

final merchantWorkspaceProvider =
    AsyncNotifierProvider<MerchantWorkspaceNotifier, MerchantWorkspaceData>(
  MerchantWorkspaceNotifier.new,
);

class MerchantWorkspaceNotifier extends AsyncNotifier<MerchantWorkspaceData> {
  Future<void> _notifChain = Future.value();

  Future<String?> _resolveUserId() async {
    final current = ref.read(authProvider).asData?.value?.id;
    if (current != null && current.isNotEmpty) return current;
    final resolved = await ref.read(authProvider.future);
    final id = resolved?.id;
    return (id != null && id.isNotEmpty) ? id : null;
  }

  Future<void> _enqueueNotif(Future<void> Function() fn) {
    final next = _notifChain.then((_) => fn()).catchError((_) {});
    _notifChain = next;
    return next;
  }

  Future<void> _syncDebtNotifications(
    String userId,
    List<MerchantParty> parties,
  ) {
    return _enqueueNotif(() async {
      try {
        final service = LocalNotificationService();
        final prefs = ref.read(sharedPreferencesProvider);
        final settings = ref.read(merchantSettingsProvider);

        final oldIds =
            prefs.getStringList(_merchantTrackedNotifIdsKey) ?? const [];
        for (final raw in oldIds) {
          final parsed = int.tryParse(raw);
          if (parsed != null) {
            await service.cancelNotification(parsed);
          }
        }

        final pending = await service.getPendingNotifications();
        for (final req in pending) {
          if (req.payload != null &&
              req.payload!.startsWith('merchant_debt:')) {
            await service.cancelNotification(req.id);
          }
        }

        if (!settings.notificationsEnabled) {
          await prefs.setStringList(_merchantTrackedNotifIdsKey, const []);
          return;
        }

        final now = DateTime.now();
        final scheduledIds = <String>[];

        for (final party in parties) {
          if (party.balance <= 0 || party.dueDate == null) continue;
          final d = party.dueDate!;
          final dueAt = DateTime(d.year, d.month, d.day, 9, 0);
          if (!dueAt.isAfter(now)) continue;

          final id = LocalNotificationService.stableHash31(
            'merchant_debt|$userId|${party.id}',
          );
          final isCustomer = party.partyType == MerchantPartyType.customer;
          await service.scheduleNotification(
            id: id,
            title: isCustomer
                ? 'موعد تحصيل دين: ${party.name}'
                : 'موعد سداد لمورد: ${party.name}',
            body:
                'المبلغ المتبقي ${party.balance.toStringAsFixed(0)} ${settings.currencySymbol}.',
            scheduledDate: dueAt,
            payload: 'merchant_debt:${party.id}',
            sound: settings.notificationSound,
          );
          scheduledIds.add(id.toString());
        }

        await prefs.setStringList(_merchantTrackedNotifIdsKey, scheduledIds);

        final changed = await EcosystemBridgeService.syncDebtTasks(
          userId: userId,
          parties: parties,
          timeRepo: ref.read(timeManagementRepositoryProvider),
          currencySymbol: settings.currencySymbol,
        );
        if (changed > 0) {
          Future.microtask(() {
            ref.invalidate(timeManagementWorkspaceProvider);
          });
        }
      } catch (_) {}
    });
  }

  @override
  Future<MerchantWorkspaceData> build() async {
    final user = await ref.watch(authProvider.future);
    final userId = user?.id;
    if (userId == null || userId.isEmpty) {
      return const MerchantWorkspaceData();
    }
    final data = await _fetchForUser(userId);
    unawaited(_syncDebtNotifications(userId, data.parties));
    return data;
  }

  Future<MerchantWorkspaceData> _fetchForUser(String userId) async {
    final repo = ref.read(merchantRepositoryProvider);
    final products = await repo.getProducts(userId);
    final parties = await repo.getParties(userId);
    final invoices = await repo.getInvoices(userId);
    final expenses = await repo.getExpenses(userId);
    return MerchantWorkspaceData(
      products: products,
      parties: parties,
      invoices: invoices,
      expenses: expenses,
    );
  }

  Future<void> _reload(String userId) async {
    final data = await _fetchForUser(userId);
    unawaited(_syncDebtNotifications(userId, data.parties));
    state = AsyncValue.data(data);
  }

  Future<void> upsertProduct(MerchantProduct product) async {
    final userId = await _resolveUserId();
    if (userId == null) {
      throw StateError('يرجى تسجيل الدخول أولاً.');
    }
    await ref.read(merchantRepositoryProvider).upsertProduct(userId, product);
    await _reload(userId);
    unawaited(ref.read(teamSyncProvider.notifier).publishMerchantProduct(product));
  }

  Future<void> adjustProductStock(String productId, int delta) async {
    final userId = await _resolveUserId();
    if (userId == null) return;
    await ref
        .read(merchantRepositoryProvider)
        .adjustProductStock(userId, productId, delta);
    await _reload(userId);
    final updated = state.asData?.value.products
        .where((p) => p.id == productId)
        .firstOrNull;
    if (updated != null) {
      unawaited(
          ref.read(teamSyncProvider.notifier).publishMerchantProduct(updated));
    }
  }

  Future<void> deleteProduct(String productId) async {
    final userId = await _resolveUserId();
    if (userId == null) return;
    await ref
        .read(merchantRepositoryProvider)
        .deleteProduct(userId, productId);
    await _reload(userId);
  }

  Future<void> upsertParty(MerchantParty party) async {
    final userId = await _resolveUserId();
    if (userId == null) {
      throw StateError('يرجى تسجيل الدخول أولاً.');
    }
    await ref.read(merchantRepositoryProvider).upsertParty(userId, party);
    await _reload(userId);
  }

  Future<void> recordPartyPayment(String partyId, double amount) async {
    final userId = await _resolveUserId();
    if (userId == null) return;
    await ref
        .read(merchantRepositoryProvider)
        .recordPartyPayment(userId, partyId, amount);
    await _reload(userId);
    unawaited(
      ref.read(teamSyncProvider.notifier).publishPartyPayment(partyId, amount),
    );
  }

  Future<void> deleteParty(String partyId) async {
    final userId = await _resolveUserId();
    if (userId == null) return;
    await ref.read(merchantRepositoryProvider).deleteParty(userId, partyId);
    await _reload(userId);
  }

  Future<void> recordInvoice(MerchantInvoice invoice) async {
    final userId = await _resolveUserId();
    if (userId == null) {
      throw StateError('يرجى تسجيل الدخول أولاً.');
    }
    await ref.read(merchantRepositoryProvider).recordInvoice(userId, invoice);
    await _reload(userId);
    unawaited(ref.read(teamSyncProvider.notifier).publishMerchantSale(invoice));
  }

  Future<void> deleteInvoice(String invoiceId) async {
    final userId = await _resolveUserId();
    if (userId == null) return;
    await ref
        .read(merchantRepositoryProvider)
        .deleteInvoice(userId, invoiceId);
    await _reload(userId);
  }

  Future<void> upsertExpense(MerchantExpense expense) async {
    final userId = await _resolveUserId();
    if (userId == null) {
      throw StateError('يرجى تسجيل الدخول أولاً.');
    }
    await ref.read(merchantRepositoryProvider).upsertExpense(userId, expense);
    await _reload(userId);
  }

  Future<void> deleteExpense(String expenseId) async {
    final userId = await _resolveUserId();
    if (userId == null) return;
    await ref
        .read(merchantRepositoryProvider)
        .deleteExpense(userId, expenseId);
    await _reload(userId);
  }
}
