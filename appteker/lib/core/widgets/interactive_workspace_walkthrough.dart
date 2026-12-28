import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/workspaces/workspace_provider.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/features/settings/presentation/widgets/backup_settings_section.dart';

enum WalkthroughTopic {
  documents,
  doctor,
  pharmacist,
  merchant,
  timeManagement,
  cloudBackup;

  static WalkthroughTopic fromWorkspace(AppWorkspace? ws) => switch (ws) {
        AppWorkspace.documents => WalkthroughTopic.documents,
        AppWorkspace.doctor => WalkthroughTopic.doctor,
        AppWorkspace.pharmacist => WalkthroughTopic.pharmacist,
        AppWorkspace.merchant => WalkthroughTopic.merchant,
        AppWorkspace.timeManagement => WalkthroughTopic.timeManagement,
        null => WalkthroughTopic.documents,
      };

  AppWorkspace? get workspace => switch (this) {
        WalkthroughTopic.documents => AppWorkspace.documents,
        WalkthroughTopic.doctor => AppWorkspace.doctor,
        WalkthroughTopic.pharmacist => AppWorkspace.pharmacist,
        WalkthroughTopic.merchant => AppWorkspace.merchant,
        WalkthroughTopic.timeManagement => AppWorkspace.timeManagement,
        WalkthroughTopic.cloudBackup => null,
      };

  String get label => switch (this) {
        WalkthroughTopic.documents => 'وثائقي',
        WalkthroughTopic.doctor => 'العيادة',
        WalkthroughTopic.pharmacist => 'الصيدلي',
        WalkthroughTopic.merchant => 'التاجر',
        WalkthroughTopic.timeManagement => 'إدارة الوقت',
        WalkthroughTopic.cloudBackup => 'Google Drive',
      };

  IconData get icon => switch (this) {
        WalkthroughTopic.documents => Icons.verified_user_rounded,
        WalkthroughTopic.doctor => Icons.local_hospital_rounded,
        WalkthroughTopic.pharmacist => Icons.medication_rounded,
        WalkthroughTopic.merchant => Icons.storefront_rounded,
        WalkthroughTopic.timeManagement => Icons.timer_rounded,
        WalkthroughTopic.cloudBackup => Icons.cloud_upload_outlined,
      };

  Color get accentColor => switch (this) {
        WalkthroughTopic.documents => const Color(0xFF0F766E),
        WalkthroughTopic.doctor => AppColors.primary,
        WalkthroughTopic.pharmacist => const Color(0xFF0D9488),
        WalkthroughTopic.merchant => const Color(0xFFD97706),
        WalkthroughTopic.timeManagement => const Color(0xFF4F46E5),
        WalkthroughTopic.cloudBackup => const Color(0xFF059669),
      };
}

class _WalkthroughStep {
  final String title;
  final String caption;
  final AlignmentDirectional pointer;
  final String statusPill;

  const _WalkthroughStep({
    required this.title,
    required this.caption,
    required this.pointer,
    required this.statusPill,
  });
}

class InteractiveWorkspaceWalkthrough extends ConsumerStatefulWidget {
  final AppWorkspace? initialWorkspace;

  const InteractiveWorkspaceWalkthrough({
    super.key,
    this.initialWorkspace,
  });

  @override
  ConsumerState<InteractiveWorkspaceWalkthrough> createState() =>
      _InteractiveWorkspaceWalkthroughState();
}

class _InteractiveWorkspaceWalkthroughState
    extends ConsumerState<InteractiveWorkspaceWalkthrough>
    with SingleTickerProviderStateMixin {
  late WalkthroughTopic _topic;
  int _stepIndex = 0;
  bool _isPlaying = true;
  Timer? _autoTimer;
  late final AnimationController _pulseCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void initState() {
    super.initState();
    final active = widget.initialWorkspace ?? ref.read(activeWorkspaceProvider);
    _topic = WalkthroughTopic.fromWorkspace(active);
    _startTimer();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  void _startTimer() {
    _autoTimer?.cancel();
    if (!_isPlaying) return;
    _autoTimer = Timer.periodic(const Duration(milliseconds: 3400), (_) {
      if (!mounted || !_isPlaying) return;
      final total = _stepsFor(_topic).length;
      setState(() {
        _stepIndex = (_stepIndex + 1) % total;
      });
    });
  }

  void _selectTopic(WalkthroughTopic topic) {
    setState(() {
      _topic = topic;
      _stepIndex = 0;
      _isPlaying = true;
    });
    _startTimer();
  }

  void _togglePlayPause() {
    setState(() => _isPlaying = !_isPlaying);
    _startTimer();
  }

  void _goStep(int index) {
    final total = _stepsFor(_topic).length;
    setState(() {
      _stepIndex = (index + total) % total;
      _isPlaying = false;
    });
    _autoTimer?.cancel();
  }

  Future<void> _tryNow() async {
    final ws = _topic.workspace;
    if (ws == null) {
      await showBackupSettingsSheet(
        context,
        accentColor: _topic.accentColor,
      );
      return;
    }

    final enabled = ref.read(enabledWorkspacesProvider);
    if (!enabled.contains(ws)) {
      await ref
          .read(enabledWorkspacesProvider.notifier)
          .toggleWorkspace(ws, true);
    }
    await ref.read(activeWorkspaceProvider.notifier).setWorkspace(ws);
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  List<_WalkthroughStep> _stepsFor(WalkthroughTopic t) => switch (t) {
        WalkthroughTopic.documents => const [
            _WalkthroughStep(
              title: '١. إضافة وثيقة أو التزام جديد',
              caption:
                  'اضغط على زر «وثيقة جديدة» أسفل الشاشة لتسجيل جواز، تأمين، عقد، أو فاتورة.',
              pointer: AlignmentDirectional(0.7, 0.84),
              statusPill: 'شاشة وثائقي الرئيسية',
            ),
            _WalkthroughStep(
              title: '٢. مسح الصورة أو جملة سريعة بالذكاء الاصطناعي',
              caption:
                  'صوّر الوثيقة أو اكتب جملة واحدة مثل «تأمين السيارة بعد شهر» ليملأ الحقول تلقائياً.',
              pointer: AlignmentDirectional(-0.5, -0.8),
              statusPill: 'تعبئة ذكية بدون كتابة يدوية',
            ),
            _WalkthroughStep(
              title: '٣. تحديد التاريخ (هجري/ميلادي) وساعة التنبيه',
              caption:
                  'اختر تاريخ الانتهاء وساعة التذكير المناسبة ثم احفظ السجل مع المرفق محلياً.',
              pointer: AlignmentDirectional(0.0, 0.84),
              statusPill: 'التنبيه مضبوط بدقة',
            ),
            _WalkthroughStep(
              title: '٤. ظهور التنبيه ومتابعة التجديد',
              caption:
                  'تظهر الوثيقة فوراً مع عداد الأيام المتبقية ويصلك إشعار قبل انتهائها.',
              pointer: AlignmentDirectional(0.0, -0.22),
              statusPill: '✓ تم الحفظ والجدولة',
            ),
          ],
        WalkthroughTopic.doctor => const [
            _WalkthroughStep(
              title: '١. فتح ملف المريض من تبويب المرضى',
              caption:
                  'سجّل بيانات المريض الأساسية أو اختر مريضاً حالياً لمتابعة حالته.',
              pointer: AlignmentDirectional(0.7, 0.84),
              statusPill: 'سجل المرضى',
            ),
            _WalkthroughStep(
              title: '٢. إضافة خطة علاجية والأدوية والجرعات',
              caption:
                  'أنشئ الخطة العلاجية وأضف كل دواء مع الجرعة ومدة العلاج وتنبيه الانتهاء.',
              pointer: AlignmentDirectional(-0.2, -0.45),
              statusPill: 'ربط الأدوية بالخطة',
            ),
            _WalkthroughStep(
              title: '٣. تلخيص الحالة الذكي (AI) داخل تفاصيل المريض',
              caption:
                  'بضغطة زر تحصل على ملخص سريع للطبيب مع أهم خطوة مقترحة الآن.',
              pointer: AlignmentDirectional(0.0, -0.82),
              statusPill: 'تحليل الخطة بالذكاء الاصطناعي',
            ),
            _WalkthroughStep(
              title: '٤. إرسال رسالة المتابعة عبر واتساب',
              caption:
                  'شارك المريض خطته جاهزة برسالة واتساب منسّقة أو جدّد الجرعة بضغطة واحدة.',
              pointer: AlignmentDirectional(0.0, 0.45),
              statusPill: '✓ رسالة متابعة جاهزة',
            ),
          ],
        WalkthroughTopic.pharmacist => const [
            _WalkthroughStep(
              title: '١. تسجيل المخزون ومراقبة تواريخ الصلاحية',
              caption:
                  'أضف الأصناف الدوائية مع رقم التشغيلة والكمية وحد التنبيه وتاريخ الانتهاء.',
              pointer: AlignmentDirectional(0.7, 0.84),
              statusPill: 'مراقبة الصلاحية والنقص',
            ),
            _WalkthroughStep(
              title: '٢. صرف وصفة لمريض مع الخصم التلقائي (FEFO)',
              caption:
                  'اختر الدواء واملأ الجرعة والمدة ليُخصم المخزون تلقائياً من أقرب تشغيلة صلاحية.',
              pointer: AlignmentDirectional(0.0, 0.84),
              statusPill: 'صرف دواء + خصم آلي',
            ),
            _WalkthroughStep(
              title: '٣. مشاركة الوصفة مع رمز الاستيراد للمريض',
              caption:
                  'أرسل التعليمات للمريض عبر واتساب ليلصقها في «وثائقي» وتعمل كمنبّه جرعات.',
              pointer: AlignmentDirectional(0.0, 0.42),
              statusPill: 'ربط الصيدلي بوثائقي',
            ),
            _WalkthroughStep(
              title: '٤. جرد وتحصيل عهدة مندوب التوزيع',
              caption:
                  'في تبويب التوزيع تابع ما تم تنزيله للصيدليات، البونص، والمبالغ المتبقية للتحصيل.',
              pointer: AlignmentDirectional(0.0, 0.08),
              statusPill: '✓ تحصيل ومتابعة التوزيع',
            ),
          ],
        WalkthroughTopic.merchant => const [
            _WalkthroughStep(
              title: '١. إضافة البضاعة بتسعير التجزئة والجملة',
              caption:
                  'من تبويب المخزون أضف الصنف مع سعر التكلفة وسعر البيع وسعر الجملة وحد التنبيه.',
              pointer: AlignmentDirectional(-0.5, -0.8),
              statusPill: 'تجهيز المخزون والأسعار',
            ),
            _WalkthroughStep(
              title: '٢. إنشاء فاتورة بيع أو شراء (نقدي أو آجل)',
              caption:
                  'اختر الأصناف والكميات وحدّد الدفع نقدياً أو آجلاً باسم العميل أو المورد.',
              pointer: AlignmentDirectional(0.0, 0.84),
              statusPill: 'فاتورة ذكية متعددة الأصناف',
            ),
            _WalkthroughStep(
              title: '٣. خصم المخزون وتحديث دفتر الديون (لنا/علينا)',
              caption:
                  'يُخصم المباع من المخزون وتُرحّل المتبقيات الآجلة تلقائياً في حساب العميل أو المورد.',
              pointer: AlignmentDirectional(0.0, 0.05),
              statusPill: 'ترحيل آلي للديون والمخزون',
            ),
            _WalkthroughStep(
              title: '٤. تسجيل السداد ومراجعة صافي ربح الشهر',
              caption:
                  'سجّل الدفعات أو أرسل كشف حساب واتساب، وتابع صافي الربح بعد المصاريف.',
              pointer: AlignmentDirectional(-0.5, 0.42),
              statusPill: '✓ أرباحك واضحة لحظياً',
            ),
          ],
        WalkthroughTopic.timeManagement => const [
            _WalkthroughStep(
              title: '١. إضافة مهمة يومية بالأولوية والوقت',
              caption:
                  'اكتب المهمة، حدد الوقت بالساعة ومدتها بالدقائق والأولوية (عالية / عادية).',
              pointer: AlignmentDirectional(0.7, 0.84),
              statusPill: 'قائمة مهام اليوم',
            ),
            _WalkthroughStep(
              title: '٢. تشغيل مؤقّت التركيز (بومودورو)',
              caption:
                  'اختر مدة الجلسة (مثلاً 25 دقيقة) واضغط «ابدأ التركيز» بدون تشتيت.',
              pointer: AlignmentDirectional(0.0, 0.56),
              statusPill: 'جلسة تركيز نشطة',
            ),
            _WalkthroughStep(
              title: '٣. إتمام المهمة وإشعار انتهاء الجلسة',
              caption:
                  'بعد انتهاء الوقت يصدر تنبيه ويمكنك تأشير المهمة كمكتملة مباشرة.',
              pointer: AlignmentDirectional(0.0, 0.35),
              statusPill: 'تحديث الإنجاز',
            ),
            _WalkthroughStep(
              title: '٤. متابعة عداد الجلسات والدقائق اليومية',
              caption:
                  'تظهر إحصائيات إنجازك اليومي وتُحفظ مع حسابك في النسخة الاحتياطية.',
              pointer: AlignmentDirectional(0.0, -0.35),
              statusPill: '✓ 4 جلسات · 100 دقيقة',
            ),
          ],
        WalkthroughTopic.cloudBackup => const [
            _WalkthroughStep(
              title: '١. فتح النسخ الاحتياطي وربط حساب Google',
              caption:
                  'من القائمة أعلى اليسار أو الإعدادات اضغط «تسجيل الدخول بحساب Google».',
              pointer: AlignmentDirectional(0.0, 0.36),
              statusPill: 'الربط الآمن بـ Drive',
            ),
            _WalkthroughStep(
              title: '٢. جمع كل بيانات المساحات في نسخة موحّدة',
              caption:
                  'النسخة تشمل: وثائقي، العيادة، الصيدلي، التاجر والمبيعات، والمهام.',
              pointer: AlignmentDirectional(0.0, -0.58),
              statusPill: 'ملف JSON واحد مشفّر لحسابك',
            ),
            _WalkthroughStep(
              title: '٣. الضغط على «رفع نسخة الآن»',
              caption:
                  'تُحفظ النسخة في مجلد التطبيق الخاص داخل Google Drive خلال ثوانٍ.',
              pointer: AlignmentDirectional(-0.5, 0.5),
              statusPill: 'جارٍ الرفع إلى السحابة',
            ),
            _WalkthroughStep(
              title: '٤. استعادة البيانات في أي جهاز جديد',
              caption:
                  'عند تغيير جوالك سجّل دخولك واضغط «استعادة النسخة» (دمج أو استبدال).',
              pointer: AlignmentDirectional(0.0, 0.0),
              statusPill: '✓ استرجاع كامل بضغطة زر',
            ),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final steps = _stepsFor(_topic);
    final current = steps[_stepIndex];
    final accent = _topic.accentColor;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.play_circle_outline_rounded,
                  color: accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'عرض تفاعلي متحرك (بدون إنترنت)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(
                      'اختر أي مساحة وشاهد طريقة الاستخدام خطوة بخطوة',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Topic Selector Strip
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: WalkthroughTopic.values.map((t) {
                final selected = t == _topic;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    avatar: Icon(
                      t.icon,
                      size: 16,
                      color: selected ? Colors.white : t.accentColor,
                    ),
                    label: Text(
                      t.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: selected ? Colors.white : null,
                      ),
                    ),
                    selected: selected,
                    selectedColor: t.accentColor,
                    showCheckmark: false,
                    onSelected: (_) => _selectTopic(t),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          // Compact Realistic Phone Frame
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0F172A)
                      : const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.45),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(21),
                  child: Container(
                    height: 276,
                    color: theme.scaffoldBackgroundColor,
                    child: Column(
                      children: [
                        // Mini Phone Status Bar + Dynamic Island Pill
                        Container(
                          height: 22,
                          color: accent,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                '9:41',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Container(
                                width: 44,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.signal_cellular_alt,
                                      size: 11, color: Colors.white),
                                  SizedBox(width: 2),
                                  Icon(Icons.battery_full,
                                      size: 11, color: Colors.white),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // Simulated Workspace Header Bar
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          color: accent.withValues(alpha: 0.12),
                          child: Row(
                            children: [
                              Icon(_topic.icon, size: 15, color: accent),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _topic.label,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: accent,
                                  ),
                                ),
                              ),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                child: Container(
                                  key: ValueKey(current.statusPill),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accent,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    current.statusPill,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Dynamic Animated Scene Canvas with Scoped Touch Cursor
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Stack(
                              children: [
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 300),
                                  child: KeyedSubtree(
                                    key: ValueKey('${_topic.name}_$_stepIndex'),
                                    child: _buildSceneContent(
                                      _topic,
                                      _stepIndex,
                                      accent,
                                      isDark,
                                    ),
                                  ),
                                ),
                                AnimatedAlign(
                                  duration: const Duration(milliseconds: 650),
                                  curve: Curves.easeInOutCubic,
                                  alignment: current.pointer,
                                  child: _AnimatedTouchCursor(
                                    color: accent,
                                    pulse: _pulseCtrl,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Step Description Card
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Container(
              key: ValueKey('caption_${_topic.name}_$_stepIndex'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    current.title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    current.caption,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Step Dots + Playback Controls
          Row(
            children: [
              IconButton.outlined(
                tooltip: 'الخطوة السابقة',
                visualDensity: VisualDensity.compact,
                onPressed: () => _goStep(_stepIndex - 1),
                icon: const Icon(Icons.arrow_back_rounded, size: 19),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                tooltip: _isPlaying ? 'إيقاف العرض' : 'تشغيل تلقائي',
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  backgroundColor: accent.withValues(alpha: 0.14),
                  foregroundColor: accent,
                ),
                onPressed: _togglePlayPause,
                icon: Icon(
                  _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
              ),
              const SizedBox(width: 4),
              IconButton.outlined(
                tooltip: 'الخطوة التالية',
                visualDensity: VisualDensity.compact,
                onPressed: () => _goStep(_stepIndex + 1),
                icon: const Icon(Icons.arrow_forward_rounded, size: 19),
              ),
              const Spacer(),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(steps.length, (i) {
                  final active = i == _stepIndex;
                  return GestureDetector(
                    onTap: () => _goStep(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: active ? 20 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: active
                            ? accent
                            : Colors.grey.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Direct Action Button: Jump straight into the real workspace
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _tryNow,
            icon: Icon(
              _topic.workspace != null
                  ? Icons.open_in_new_rounded
                  : Icons.cloud_upload_outlined,
              size: 18,
            ),
            label: Text(
              _topic.workspace != null
                  ? 'انتقل إلى «${_topic.label}» وطبّق الآن'
                  : 'افتح إعدادات Google Drive الآن',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSceneContent(
    WalkthroughTopic topic,
    int step,
    Color accent,
    bool isDark,
  ) {
    return switch (topic) {
      WalkthroughTopic.documents => _sceneDocuments(step, accent, isDark),
      WalkthroughTopic.doctor => _sceneDoctor(step, accent, isDark),
      WalkthroughTopic.pharmacist => _scenePharmacist(step, accent, isDark),
      WalkthroughTopic.merchant => _sceneMerchant(step, accent, isDark),
      WalkthroughTopic.timeManagement =>
        _sceneTimeManagement(step, accent, isDark),
      WalkthroughTopic.cloudBackup => _sceneCloudBackup(step, accent, isDark),
    };
  }

  // --- Scene Builders (Compact Micro-UI Mockups Inside Phone Frame) ---

  Widget _sceneDocuments(int step, Color accent, bool isDark) {
    if (step == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniTile(
            icon: Icons.badge_outlined,
            title: 'جواز السفر',
            subtitle: 'متبقي 14 يوم · التذكير مفعل',
            color: AppColors.statusWarning,
          ),
          _miniTile(
            icon: Icons.directions_car_outlined,
            title: 'رخصة القيادة',
            subtitle: 'سارية · 180 يوم',
            color: accent,
          ),
          const Spacer(),
          Align(
            alignment: AlignmentDirectional.bottomEnd,
            child: _miniFab('وثيقة جديدة', Icons.add, accent, active: true),
          ),
        ],
      );
    }
    if (step == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _miniActionPill(
                  'مسح صورة AI',
                  Icons.document_scanner_outlined,
                  accent,
                  active: true,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _miniActionPill(
                  'جملة سريعة',
                  Icons.auto_awesome,
                  accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _miniField('العنوان', 'تأمين السيارة الشامل', accent, filled: true),
          const SizedBox(height: 6),
          _miniField('الجهة', 'الشركة المتحدة للتأمين', accent, filled: true),
        ],
      );
    }
    if (step == 2) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniField('العنوان', 'تأمين السيارة الشامل', accent, filled: true),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _miniField('التاريخ (ميلادي)', '2027-01-28', accent,
                    filled: true),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _miniField('وقت المنبه', '09:00 صباحاً', accent,
                    filled: true),
              ),
            ],
          ),
          const Spacer(),
          _miniButton('حفظ الوثيقة وجدولة التنبيه', accent, active: true),
        ],
      );
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _miniBanner(
          icon: Icons.notifications_active_rounded,
          title: 'تمت إضافة «تأمين السيارة الشامل»',
          subtitle: 'سيصلك إشعار التذكير قبل الانتهاء بـ 30 يوماً الساعة 9:00 ص.',
          color: AppColors.statusActive,
        ),
        const SizedBox(height: 8),
        _miniTile(
          icon: Icons.verified_user_rounded,
          title: 'تأمين السيارة الشامل',
          subtitle: 'ساري · مع صورة مرفقة و3 خطوات تجديد',
          color: accent,
        ),
      ],
    );
  }

  Widget _sceneDoctor(int step, Color accent, bool isDark) {
    if (step == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniTile(
            icon: Icons.person_outline,
            title: 'أحمد صالح · 42 سنة',
            subtitle: 'خطة ضغط الدم · علاج نشط',
            color: accent,
          ),
          _miniTile(
            icon: Icons.person_outline,
            title: 'فاطمة علي · 31 سنة',
            subtitle: 'متابعة فيتامين د',
            color: accent,
          ),
          const Spacer(),
          Align(
            alignment: AlignmentDirectional.bottomEnd,
            child: _miniFab('مريض جديد', Icons.person_add_alt_1, accent,
                active: true),
          ),
        ],
      );
    }
    if (step == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniField('الخطة العلاجية', 'ضبط الضغط · شهر واحد', accent,
              filled: true),
          const SizedBox(height: 6),
          _miniTile(
            icon: Icons.medication_outlined,
            title: 'أملوديبين 5 ملجم',
            subtitle: 'مرة يومياً مساءً · متبقي 28 يوم',
            color: accent,
          ),
        ],
      );
    }
    if (step == 2) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniButton('ملخص الحالة ورسالة المتابعة (AI)', accent,
              active: true),
          const SizedBox(height: 8),
          _miniBanner(
            icon: Icons.auto_awesome_rounded,
            title: 'ملخص الذكاء الاصطناعي للطبيب',
            subtitle:
                'المريض ملتزم بخطة الضغط، يوصى بقياس القراءة الأسبوعية قبل التجديد.',
            color: accent,
          ),
        ],
      );
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _miniBanner(
          icon: Icons.chat_outlined,
          title: 'رسالة واتساب جاهزة للمريض',
          subtitle:
              '«مرحباً أحمد، تذكير لطيف بأخذ حبة الضغط مساءً وموعد المراجعة القادم ✓»',
          color: AppColors.statusActive,
        ),
        const SizedBox(height: 8),
        _miniButton('إرسال عبر واتساب', AppColors.statusActive, active: true),
      ],
    );
  }

  Widget _scenePharmacist(int step, Color accent, bool isDark) {
    if (step == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniTile(
            icon: Icons.local_pharmacy_outlined,
            title: 'Panadol Extra · 48 علبة',
            subtitle: 'تشغيلة B42 · ينتهي بعد 120 يوم',
            color: accent,
          ),
          _miniTile(
            icon: Icons.warning_amber_rounded,
            title: 'Amoxicillin 500 · 3 علب فقط',
            subtitle: 'مخزون منخفض! يحتاج طلبية',
            color: AppColors.statusExpired,
          ),
          const Spacer(),
          Align(
            alignment: AlignmentDirectional.bottomEnd,
            child: _miniFab('إضافة دواء', Icons.add, accent, active: true),
          ),
        ],
      );
    }
    if (step == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniField('اسم المريض', 'خالد محمد', accent, filled: true),
          const SizedBox(height: 6),
          _miniField('الدواء والجرعة', 'Panadol Extra · قرص كل 8 ساعات', accent,
              filled: true),
          const Spacer(),
          _miniButton('صرف وخصم من أقرب صلاحية (FEFO)', accent, active: true),
        ],
      );
    }
    if (step == 2) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _miniBanner(
            icon: Icons.qr_code_2_rounded,
            title: 'تم الصرف وتضمين رمز الوصفة',
            subtitle:
                'عند نسخ الرسالة في جوال المريض يضغط «استيراد وصفة» في وثائقي لتذكيره بالجرعة.',
            color: accent,
          ),
          const SizedBox(height: 8),
          _miniButton('مشاركة التعليمات بالواتساب', AppColors.statusActive,
              active: true),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _miniStat('تم تنزيله', '40 علبة', accent)),
            const SizedBox(width: 6),
            Expanded(
                child: _miniStat(
                    'متبقي تحصيل', '18,000 ر.ي', AppColors.statusExpired)),
          ],
        ),
        const SizedBox(height: 8),
        _miniTile(
          icon: Icons.local_shipping_outlined,
          title: 'صيدلية الشفاء · عهدة التوزيع',
          subtitle: 'نزل: 20 + 2 بونص · صرف: 12 · متبقي: 10',
          color: accent,
        ),
      ],
    );
  }

  Widget _sceneMerchant(int step, Color accent, bool isDark) {
    if (step == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                  child: _miniActionPill('صنف جديد', Icons.add, accent,
                      active: true)),
              const SizedBox(width: 6),
              Expanded(
                  child: _miniStat('رصيد المخزون', '340 صنف', accent)),
            ],
          ),
          const SizedBox(height: 8),
          _miniTile(
            icon: Icons.inventory_2_outlined,
            title: 'أرز بسمتي 10 كجم · 24 كيس',
            subtitle: 'تكلفة: 5,000 · تجزئة: 6,500 · جملة: 6,000',
            color: accent,
          ),
        ],
      );
    }
    if (step == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniField('العميل والدفع', 'بقالة النور · آجل / دين', accent,
              filled: true),
          const SizedBox(height: 6),
          _miniTile(
            icon: Icons.shopping_cart_outlined,
            title: 'أرز بسمتي × 4 (بسعر الجملة)',
            subtitle: 'الإجمالي: 24,000 · المدفوع: 10,000 · متبقي: 14,000',
            color: accent,
          ),
          const Spacer(),
          _miniButton('اعتماد وحفظ الفاتورة', accent, active: true),
        ],
      );
    }
    if (step == 2) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                  child: _miniStat('لنا (عملاء)', '14,000', accent)),
              const SizedBox(width: 6),
              Expanded(
                  child: _miniStat(
                      'المخزون المحدث', '20 كيس', AppColors.statusActive)),
            ],
          ),
          const SizedBox(height: 8),
          _miniTile(
            icon: Icons.account_balance_wallet_outlined,
            title: 'بقالة النور (عميل)',
            subtitle: 'الرصيد: 14,000 · يستحق السداد خلال 7 أيام',
            color: accent,
          ),
        ],
      );
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _miniBanner(
          icon: Icons.analytics_outlined,
          title: 'تقرير الشهر وصافي الربح',
          subtitle:
              'مبيعات: 185,000 · مصاريف: 20,000 · صافي الربح النهائي: 38,500',
          color: AppColors.statusActive,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
                child: _miniButton('تسجيل سداد', accent, active: true)),
            const SizedBox(width: 6),
            Expanded(
                child: _miniButton('كشف واتساب', AppColors.statusActive)),
          ],
        ),
      ],
    );
  }

  Widget _sceneTimeManagement(int step, Color accent, bool isDark) {
    if (step == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniTile(
            icon: Icons.radio_button_unchecked,
            title: 'مراجعة فواتير اليوم',
            subtitle: '10:00 ص · 25 دقيقة · أولوية عالية',
            color: AppColors.statusExpired,
          ),
          _miniTile(
            icon: Icons.check_circle,
            title: 'الرد على الرسائل',
            subtitle: 'تم الإنجاز',
            color: AppColors.statusActive,
          ),
          const Spacer(),
          Align(
            alignment: AlignmentDirectional.bottomEnd,
            child: _miniFab('مهمة جديدة', Icons.add, accent, active: true),
          ),
        ],
      );
    }
    if (step == 1) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 94,
            height: 94,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accent, width: 5),
              color: accent.withValues(alpha: 0.08),
            ),
            child: Text(
              '24:58',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: accent,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _miniButton('جلسة تركيز قيد التشغيل...', accent, active: true),
        ],
      );
    }
    if (step == 2) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _miniBanner(
            icon: Icons.celebration_outlined,
            title: 'اكتملت جلسة التركيز!',
            subtitle: 'رَنّ منبه انتهاء الجلسة ويمكنك أخذ استراحة 5 دقائق.',
            color: AppColors.statusActive,
          ),
          const SizedBox(height: 8),
          _miniTile(
            icon: Icons.check_circle_rounded,
            title: 'مراجعة فواتير اليوم ✓',
            subtitle: 'مكتملة · +25 دقيقة تركيز',
            color: AppColors.statusActive,
          ),
        ],
      );
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            Expanded(child: _miniStat('جلسات اليوم', '4 جلسات', accent)),
            const SizedBox(width: 6),
            Expanded(
                child: _miniStat(
                    'دقائق التركيز', '100 دقيقة', AppColors.statusActive)),
          ],
        ),
        const SizedBox(height: 10),
        _miniBanner(
          icon: Icons.cloud_done_outlined,
          title: 'محفوظة في قاعدة البيانات المحلية',
          subtitle: 'تشملها النسخة الاحتياطية في Google Drive تلقائياً.',
          color: accent,
        ),
      ],
    );
  }

  Widget _sceneCloudBackup(int step, Color accent, bool isDark) {
    if (step == 0) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _miniBanner(
            icon: Icons.account_circle_outlined,
            title: 'ربط حساب Google Drive',
            subtitle: 'سجّل الدخول بحسابك لحفظ بيانات كل المساحات في السحابة.',
            color: accent,
          ),
          const SizedBox(height: 10),
          _miniButton('تسجيل الدخول بحساب Google', accent, active: true),
        ],
      );
    }
    if (step == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _miniTile(
            icon: Icons.layers_outlined,
            title: 'حزمة النسخة الشاملة',
            subtitle: 'الوثائق + العيادة + الصيدلي + التاجر + المهام',
            color: accent,
          ),
          _miniTile(
            icon: Icons.lock_outline,
            title: 'مجلد التطبيق الخاص (AppData)',
            subtitle: 'آمن وخاص بحسابك فقط في Google Drive',
            color: accent,
          ),
        ],
      );
    }
    if (step == 2) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const LinearProgressIndicator(),
          const SizedBox(height: 10),
          _miniBanner(
            icon: Icons.cloud_upload_rounded,
            title: 'جارٍ رفع النسخة الاحتياطية...',
            subtitle: 'تم تجميع السجلات ورفعها بنجاح إلى حسابك.',
            color: accent,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _miniButton('رفع نسخة الآن', accent, active: true)),
              const SizedBox(width: 6),
              Expanded(child: _miniButton('استعادة', AppColors.primary)),
            ],
          ),
        ],
      );
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _miniBanner(
          icon: Icons.cloud_done_rounded,
          title: 'تمت الاستعادة بنجاح ✓',
          subtitle:
              'بياناتك على جهازك الجديد مطابقة تماماً: دمج أو استبدال كامل.',
          color: AppColors.statusActive,
        ),
      ],
    );
  }

  // --- Tiny Reusable Mockup Primitives ---

  Widget _miniTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: color.withValues(alpha: 0.14),
            child: Icon(icon, size: 14, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11.5,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniField(
    String label,
    String value,
    Color accent, {
    bool filled = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: filled ? accent.withValues(alpha: 0.06) : null,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: filled ? accent : Colors.grey.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 9.5, color: accent),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _miniButton(String label, Color color, {bool active = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? color : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(9),
        boxShadow: active
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: active ? Colors.white : color,
        ),
      ),
    );
  }

  Widget _miniActionPill(
    String label,
    IconData icon,
    Color color, {
    bool active = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: active ? color : color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 14, color: active ? Colors.white : color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: active ? Colors.white : color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniFab(
    String label,
    IconData icon,
    Color color, {
    bool active = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: active ? 0.45 : 0.2),
            blurRadius: active ? 10 : 4,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 9.5, color: AppColors.textSecondary),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniBanner({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11.5,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 10.5, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedTouchCursor extends StatelessWidget {
  final Color color;
  final Animation<double> pulse;

  const _AnimatedTouchCursor({
    required this.color,
    required this.pulse,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: pulse,
        builder: (context, _) {
          final ringScale = 0.8 + (pulse.value * 0.9);
          final ringOpacity = (1.0 - pulse.value).clamp(0.0, 1.0);
          return SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.scale(
                  scale: ringScale,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color.withValues(alpha: ringOpacity * 0.85),
                        width: 2.2,
                      ),
                      color: color.withValues(alpha: ringOpacity * 0.18),
                    ),
                  ),
                ),
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.9),
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.touch_app_rounded,
                    size: 13,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
