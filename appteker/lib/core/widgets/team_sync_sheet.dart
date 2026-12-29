import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'package:aheeapp/core/providers/team_sync_provider.dart';
import 'package:aheeapp/core/services/team_sync_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/workspaces/workspace_provider.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_settings_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_settings_provider.dart';

Future<void> showTeamSyncSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => const _TeamSyncSheet(),
  );
}

class _TeamSyncSheet extends ConsumerStatefulWidget {
  const _TeamSyncSheet();

  @override
  ConsumerState<_TeamSyncSheet> createState() => _TeamSyncSheetState();
}

class _TeamSyncSheetState extends ConsumerState<_TeamSyncSheet> {
  static const Color _accent = Color(0xFF0F766E);

  bool _busy = false;
  String? _error;
  List<TeamMemberSummary> _members = const [];
  List<TeamInviteItem> _invites = const [];
  TeamInviteItem? _latestInvite;

  late final TextEditingController _bizCtrl;
  late final TextEditingController _ownerCtrl;
  final TextEditingController _joinCodeCtrl = TextEditingController();
  final TextEditingController _joinNameCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).asData?.value;
    final storeName = ref.read(merchantSettingsProvider).storeName;
    _bizCtrl = TextEditingController(text: storeName);
    _ownerCtrl = TextEditingController(text: user?.fullName ?? 'المدير');

    if (ref.read(teamSyncProvider).isInTeam) {
      Future.microtask(_loadRoster);
    }
  }

  @override
  void dispose() {
    _bizCtrl.dispose();
    _ownerCtrl.dispose();
    _joinCodeCtrl.dispose();
    _joinNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRoster() async {
    try {
      final res = await ref.read(teamSyncProvider.notifier).fetchRoster();
      if (mounted) {
        setState(() {
          _members = res.members;
          _invites = res.invites;
        });
      }
    } catch (_) {}
  }

  Future<void> _createTeam() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(teamSyncProvider.notifier).createTeam(
            businessName: _bizCtrl.text.trim().isEmpty
                ? 'منشأة مُنظّم'
                : _bizCtrl.text.trim(),
            ownerName: _ownerCtrl.text.trim().isEmpty
                ? 'المدير'
                : _ownerCtrl.text.trim(),
          );
      await _loadRoster();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinTeam() async {
    if (_busy || _joinCodeCtrl.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(teamSyncProvider.notifier).joinTeam(
            codeOrLink: _joinCodeCtrl.text.trim(),
            deviceName: _joinNameCtrl.text.trim(),
          );
      final role = ref.read(teamSyncProvider).role;
      final wsNotifier = ref.read(activeWorkspaceProvider.notifier);
      if (role == TeamRole.cashier) {
        await wsNotifier.setWorkspace(AppWorkspace.merchant);
      } else if (role == TeamRole.rep) {
        await ref
            .read(pharmacistSettingsProvider.notifier)
            .setRoleMode(PharmacistRoleMode.rep);
        await wsNotifier.setWorkspace(AppWorkspace.pharmacist);
      } else if (role == TeamRole.secretary) {
        await wsNotifier.setWorkspace(AppWorkspace.doctor);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم الانضمام بنجاح بصفة: ${role.arabicLabel}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showInviteDialog() async {
    final result = await showDialog<_InviteInput>(
      context: context,
      builder: (_) => const _InviteMemberDialog(),
    );

    if (result == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final invite = await ref.read(teamSyncProvider.notifier).createInvite(
            memberName: result.name,
            role: result.role,
            phone: result.phone,
          );
      if (!mounted) return;
      setState(() => _latestInvite = invite);
      await _loadRoster();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareInvite(TeamInviteItem inv, String bizName) async {
    final msg = 'دعوة للانضمام إلى فريق «$bizName» في تطبيق مُنظّم\n'
        'الموظف: ${inv.memberName}\n'
        'الصلاحية: ${inv.role.arabicLabel}\n'
        'كود الانضمام: ${inv.code}\n'
        '${inv.inviteLink.isNotEmpty ? 'أو الرابط: ${inv.inviteLink}' : ''}\n'
        'افتح تطبيق مُنظّم ← أيقونة الفريق ← الصق الكود أو الرابط.';
    await SharePlus.instance.share(ShareParams(text: msg));
  }

  @override
  Widget build(BuildContext context) {
    final team = ref.watch(teamSyncProvider);
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.96,
      minChildSize: 0.5,
      builder: (ctx, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              CircleAvatar(
                backgroundColor: _accent.withValues(alpha: 0.14),
                child: const Icon(Icons.groups_rounded, color: _accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'الفريق والمندوبين (Multi-User Live Sync)',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      team.isInTeam
                          ? '${team.businessName} · ${team.role.arabicLabel}'
                          : 'ربط لحظي للكاشير والمندوبين وسكرتيرة العيادة',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (team.isInTeam)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: (team.isConnected ? Colors.green : Colors.orange)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.circle,
                        size: 9,
                        color: team.isConnected ? Colors.green : Colors.orange,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        team.isConnected ? 'متصل لحظياً' : 'إعادة اتصال',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: team.isConnected
                              ? Colors.green.shade800
                              : Colors.orange.shade800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.statusExpired.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _error!,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.statusExpired,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (!team.isInTeam) ...[
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      '١. فتح حساب منشأة رئيسي (للمدير / الطبيب)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'أنشئ مساحة فريق لإصدار أكواد دعوة للكاشير ومندوب التوزيع والسكرتيرة ومتابعة أعمالهم لحظياً.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _bizCtrl,
                      decoration: const InputDecoration(
                        labelText: 'اسم المتجر / العيادة / الصيدلية',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _ownerCtrl,
                      decoration: const InputDecoration(
                        labelText: 'اسم المدير / الطبيب',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _accent),
                      onPressed: _busy ? null : _createTeam,
                      icon: const Icon(Icons.add_business_rounded, size: 18),
                      label: const Text('تفعيل الحساب الرئيسي للفريق'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      '٢. الانضمام كموظف أو مندوب (بكود أو رابط)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _joinCodeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'كود الدعوة (MNZ-XXXXXX) أو الرابط الكامل',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _joinNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'اسمك / اسم الجهاز (اختياري)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _accent,
                        side: const BorderSide(color: _accent),
                      ),
                      onPressed: _busy ? null : _joinTeam,
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: const Text('انضمام للفريق الآن'),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            if (team.isOwner) ...[
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _accent),
                      onPressed: _busy ? null : _showInviteDialog,
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: const Text('إضافة موظف / مندوب'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () async {
                            setState(() => _busy = true);
                            await ref
                                .read(teamSyncProvider.notifier)
                                .publishOwnerSnapshot();
                            await ref
                                .read(teamSyncProvider.notifier)
                                .syncNow(silent: false);
                            await _loadRoster();
                            if (mounted) setState(() => _busy = false);
                          },
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('مزامنة'),
                  ),
                ],
              ),
              if (_latestInvite != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _accent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _accent.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'كود دعوة ${_latestInvite!.memberName} (${_latestInvite!.role.arabicLabel}):',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              _latestInvite!.code,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.5,
                                color: _accent,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'نسخ الكود',
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: _latestInvite!.code),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('تم نسخ كود الدعوة')),
                              );
                            },
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () =>
                                _shareInvite(_latestInvite!, team.businessName),
                            icon: const Icon(Icons.share_rounded, size: 16),
                            label: const Text('إرسال'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                'أعضاء الفريق النشطون (${_members.length})',
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              ..._members.map(
                (m) => Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 17,
                      backgroundColor: _accent.withValues(alpha: 0.12),
                      child: Icon(
                        m.role == TeamRole.owner
                            ? Icons.admin_panel_settings_rounded
                            : m.role == TeamRole.cashier
                                ? Icons.point_of_sale_rounded
                                : m.role == TeamRole.rep
                                    ? Icons.local_shipping_outlined
                                    : Icons.support_agent_rounded,
                        size: 18,
                        color: _accent,
                      ),
                    ),
                    title: Text(
                      m.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(m.role.arabicLabel),
                    trailing: m.role == TeamRole.owner
                        ? const Chip(
                            label: Text('الرئيسي', style: TextStyle(fontSize: 10.5)),
                          )
                        : IconButton(
                            tooltip: 'إيقاف الصلاحية',
                            icon: const Icon(
                              Icons.block_rounded,
                              color: AppColors.statusExpired,
                            ),
                            onPressed: () async {
                              await ref
                                  .read(teamSyncProvider.notifier)
                                  .revokeMember(m.id);
                              await _loadRoster();
                            },
                          ),
                  ),
                ),
              ),
              if (_invites.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'دعوات قيد الانتظار (${_invites.length})',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                ..._invites.map(
                  (inv) => Card(
                    margin: const EdgeInsets.only(bottom: 6),
                    child: ListTile(
                      dense: true,
                      title: Text('${inv.memberName} · ${inv.code}'),
                      subtitle: Text(inv.role.arabicLabel),
                      trailing: IconButton(
                        icon: const Icon(Icons.share_outlined, size: 18),
                        onPressed: () => _shareInvite(inv, team.businessName),
                      ),
                    ),
                  ),
                ),
              ],
            ] else ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مرحباً ${team.memberName}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'أنت مرتبط بمنشأة «${team.businessName}» بصلاحية: ${team.role.arabicLabel}.\nكل عملية تسجلها تصل لحظياً لجهاز المدير/الطبيب.',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await ref.read(teamSyncProvider.notifier).syncNow();
                      },
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: const Text('تحديث من السيرفر الآن'),
                    ),
                  ],
                ),
              ),
            ],
            if (team.recentEvents.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'سجل التحديثات اللحظية',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
              ),
              const SizedBox(height: 6),
              ...team.recentEvents.take(8).map(
                    (e) => ListTile(
                      dense: true,
                      leading: const Icon(Icons.bolt_rounded,
                          size: 18, color: _accent),
                      title: Text('${e.actorName} (${e.actorRole.arabicLabel})'),
                      subtitle: Text(
                        '${e.type} · ${e.createdAt.hour.toString().padLeft(2, '0')}:${e.createdAt.minute.toString().padLeft(2, '0')}',
                      ),
                    ),
                  ),
            ],
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () async {
                await ref.read(teamSyncProvider.notifier).leaveTeam();
              },
              icon: const Icon(Icons.logout_rounded,
                  color: AppColors.statusExpired),
              label: const Text(
                'مغادرة وضع الفريق والعودة للحساب الفردي',
                style: TextStyle(color: AppColors.statusExpired),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InviteInput {
  final String name;
  final String phone;
  final TeamRole role;

  const _InviteInput({
    required this.name,
    required this.phone,
    required this.role,
  });
}

class _InviteMemberDialog extends StatefulWidget {
  const _InviteMemberDialog();

  @override
  State<_InviteMemberDialog> createState() => _InviteMemberDialogState();
}

class _InviteMemberDialogState extends State<_InviteMemberDialog> {
  static const Color _accent = Color(0xFF0F766E);

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  TeamRole _selectedRole = TeamRole.cashier;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _phoneCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('إضافة موظف أو مندوب'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'اسم الموظف / المندوب',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الجوال (اختياري)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'الصلاحية والوظيفة:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<TeamRole>(
              initialValue: _selectedRole,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(
                  value: TeamRole.cashier,
                  child: Text('موظف كاشير (بيع وطباعة فقط)'),
                ),
                DropdownMenuItem(
                  value: TeamRole.rep,
                  child: Text('مندوب توزيع ميداني'),
                ),
                DropdownMenuItem(
                  value: TeamRole.secretary,
                  child: Text('سكرتيرة العيادة (مرضى ومواعيد)'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _selectedRole = v);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.pop(context);
          },
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _accent),
          onPressed: () {
            final name = _nameCtrl.text.trim();
            if (name.isEmpty) return;
            FocusScope.of(context).unfocus();
            Navigator.pop(
              context,
              _InviteInput(
                name: name,
                phone: _phoneCtrl.text.trim(),
                role: _selectedRole,
              ),
            );
          },
          child: const Text('توليد كود ورابط الدعوة'),
        ),
      ],
    );
  }
}

