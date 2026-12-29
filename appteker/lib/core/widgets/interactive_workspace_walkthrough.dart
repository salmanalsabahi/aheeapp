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
        WalkthroughTopic.doctor => 'الدكتور والعيادة',
        WalkthroughTopic.pharmacist => 'الصيدلي والمندوب',
        WalkthroughTopic.merchant => 'التاجر والمبيعات',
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
        WalkthroughTopic.documents => const Color(0xFF0F5132),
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
    with TickerProviderStateMixin {
  late WalkthroughTopic _topic;
  int _stepIndex = 0;
  bool _isPlaying = true;
  int _secondsPerStep = 5;
  Timer? _autoTimer;

  late final AnimationController _pulseCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  late final AnimationController _stepProgressCtrl = AnimationController(
    vsync: this,
    duration: Duration(seconds: _secondsPerStep),
  );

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
    _stepProgressCtrl.dispose();
    super.dispose();
  }

  void _startTimer() {
    _autoTimer?.cancel();
    _stepProgressCtrl.stop();
    if (!_isPlaying) {
      _stepProgressCtrl.value = 0;
      return;
    }

    _stepProgressCtrl.duration = Duration(seconds: _secondsPerStep);
    _stepProgressCtrl.forward(from: 0);

    _autoTimer = Timer.periodic(Duration(seconds: _secondsPerStep), (_) {
      if (!mounted || !_isPlaying) return;
      final total = _stepsFor(_topic).length;
      setState(() {
        _stepIndex = (_stepIndex + 1) % total;
      });
      _stepProgressCtrl.forward(from: 0);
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

  void _toggleSpeed() {
    setState(() {
      _secondsPerStep = _secondsPerStep == 5 ? 8 : 5;
    });
    _startTimer();
  }

  void _goStep(int index) {
    final total = _stepsFor(_topic).length;
    setState(() {
      _stepIndex = (index + total) % total;
      _isPlaying = false;
    });
    _autoTimer?.cancel();
    _stepProgressCtrl.stop();
    _stepProgressCtrl.value = 1;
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
              title: '١. الشاشة الرئيسية لـ «وثائقي»',
              caption:
                  'تظهر لك بطاقات الحالة (عاجل/منتهي، قريباً، سليم) وحاسبة الادخار. اضغط «إضافة وثيقة» أعلى اليسار للبدء.',
              pointer: AlignmentDirectional(0.70, -0.71),
              statusPill: 'واجهة وثائقي الرئيسية · 6 تبويبات',
            ),
            _WalkthroughStep(
              title: '٢. مسح الصورة أو الجملة السريعة (AI)',
              caption:
                  'في شاشة إضافة وثيقة اختر «مسح بالصورة (AI)» أو اكتب جملة مثل «تأمين السيارة بعد 30 يوم» للتعبئة الفورية.',
              pointer: AlignmentDirectional(-0.10, -0.35),
              statusPill: 'تعبئة تلقائية بالذكاء الاصطناعي',
            ),
            _WalkthroughStep(
              title: '٣. تحديد التاريخ (هجري/ميلادي) وساعة التنبيه',
              caption:
                  'اضبط نوع الوثيقة والتاريخ الهجري أو الميلادي، وساعة التذكير المناسبة ثم اضغط «حفظ الوثيقة» مع المرفق.',
              pointer: AlignmentDirectional(0.0, 0.72),
              statusPill: 'التاريخ الهجري + جدول التنبيه',
            ),
            _WalkthroughStep(
              title: '٤. تبويب «وثائقي» واستيراد وصفة',
              caption:
                  'من شريط التبويب السفلي افتح «وثائقي» لتصفية الوثائق أو البحث، أو لصق وصفة الصيدلي لتتحول لمنبّه جرعات.',
              pointer: AlignmentDirectional(-0.47, 0.90),
              statusPill: 'قائمة الوثائق + استيراد وصفة',
            ),
            _WalkthroughStep(
              title: '٥. تسجيل التجديد ومتابعة الموعد الجديد',
              caption:
                  'عند قرب الانتهاء افتح الوثيقة واضغط «تسجيل تجديد» لحفظ المبلغ المدفوع وتحديث التاريخ القادم في السجل.',
              pointer: AlignmentDirectional(-0.34, 0.42),
              statusPill: 'تحديث الموعد + سجل التجديدات',
            ),
            _WalkthroughStep(
              title: '٦. التقويم والطوارئ وحاسبة المصاريف',
              caption:
                  'تنقّل بين «التقويم»، «الطوارئ» لمشاركة بياناتك الحرجة، و«المصاريف» لحساب تكلفة التجديد والغرامات التي وفّرتها.',
              pointer: AlignmentDirectional(0.47, 0.90),
              statusPill: 'الطوارئ + التقويم + الادخار',
            ),
            _WalkthroughStep(
              title: '٧. البحث الشامل 🔍 وملخص اليوم الذكي 📅',
              caption:
                  'من الشريط العلوي الدائم افتح البحث الشامل للوصول لأي وثيقة فوراً أو «ملخص اليوم» لترى ما يستحق التجديد اليوم.',
              pointer: AlignmentDirectional(0.48, -0.86),
              statusPill: '✓ جولة وثائقي مكتملة',
            ),
          ],
        WalkthroughTopic.doctor => const [
            _WalkthroughStep(
              title: '١. لوحة العيادة ومؤشرات المرضى اليوم',
              caption:
                  'شاشة «الرئيسية» تعرض إجمالي المرضى، الخطط العلاجية، العلاجات النشطة، المنتهية قريباً، وذات الأولوية.',
              pointer: AlignmentDirectional(-0.26, 0.90),
              statusPill: 'لوحة العيادة الرئيسية',
            ),
            _WalkthroughStep(
              title: '٢. شاشة «المرضى» وتسجيل مريض جديد',
              caption:
                  'ابحث باسم المريض أو رقمه، واضغط زر (+) الدائري أسفل اليسار لفتح ملف مريض جديد وربط رقم الواتساب.',
              pointer: AlignmentDirectional(0.76, 0.66),
              statusPill: 'إدارة ملفات المرضى',
            ),
            _WalkthroughStep(
              title: '٣. إنشاء خطة علاجية وإضافة الأدوية',
              caption:
                  'داخل ملف المريض أضف الخطة العلاجية والأدوية بالجرعة والمدة ليحسب التطبيق تلقائياً موعد انتهاء كل دواء.',
              pointer: AlignmentDirectional(0.0, 0.25),
              statusPill: 'بناء الخطة العلاجية والجرعات',
            ),
            _WalkthroughStep(
              title: '٤. تلخيص الحالة الذكي (AI)',
              caption:
                  'اضغط «تلخيص AI» داخل تفاصيل المريض ليقرأ الذكاء الاصطناعي كل الأدوية والحالة ويعطيك خلاصة وتوصية المتابعة.',
              pointer: AlignmentDirectional(0.36, -0.34),
              statusPill: 'تحليل سريري بالذكاء الاصطناعي',
            ),
            _WalkthroughStep(
              title: '٥. مشاركة الخطة مع المريض عبر واتساب',
              caption:
                  'أرسل الخطة والأدوية للمريض برسالة واتساب منسّقة أو برمز استيراد يضعه المريض في «وثائقي» للتذكير بالجرعات.',
              pointer: AlignmentDirectional(-0.34, 0.44),
              statusPill: 'رسالة متابعة جاهزة للمريض',
            ),
            _WalkthroughStep(
              title: '٦. تبويب «التنبيهات» وتجديد العلاج',
              caption:
                  'انتقل لتبويب «التنبيهات» لمراجعة العلاجات المنتهية أو التي تنتهي قريباً وتجديدها للمريض بضغطة واحدة.',
              pointer: AlignmentDirectional(0.26, 0.90),
              statusPill: 'تنبيهات انتهاء العلاجات',
            ),
            _WalkthroughStep(
              title: '٧. النسخ الاحتياطي للعيادة في Google Drive',
              caption:
                  'من تبويب «الإعدادات» اربط حساب Google لحفظ قاعدة بيانات المرضى والخطط العلاجية واستعادتها في أي جهاز.',
              pointer: AlignmentDirectional(0.76, 0.90),
              statusPill: '✓ جولة العيادة مكتملة',
            ),
          ],
        WalkthroughTopic.pharmacist => const [
            _WalkthroughStep(
              title: '١. شاشة «المخزون» ومراقبة الصلاحية والنقص',
              caption:
                  'تظهر الأصناف المتوفرة وتنبيهات قرب الانتهاء ونقص المخزون. اضغط «إضافة دواء» أعلى اليسار لإدخال صنف جديد.',
              pointer: AlignmentDirectional(0.68, -0.71),
              statusPill: 'شاشة الصيدلي — المخزون',
            ),
            _WalkthroughStep(
              title: '٢. إدخال الدواء مع رقم التشغيلة والصلاحية',
              caption:
                  'سجّل الاسم التجاري والعلمي، التشغيلة، الكمية، حد التنبيه، وتاريخ الانتهاء ليظهر تنبيه مسبق قبل التلف.',
              pointer: AlignmentDirectional(0.42, 0.54),
              statusPill: 'نافذة إضافة صنف دوائي',
            ),
            _WalkthroughStep(
              title: '٣. تبويب «صرف الجرعات» والخصم الآلي (FEFO)',
              caption:
                  'اختر تبويب «صرف الجرعات» واضغط «صرف وصفة» لتحديد الدواء والجرعة مع خصم تلقائي من أقرب تشغيلة صلاحية.',
              pointer: AlignmentDirectional(0.68, -0.71),
              statusPill: 'صرف ذكي بأسبقية الصلاحية',
            ),
            _WalkthroughStep(
              title: '٤. فاحص تعارضات الأدوية بالذكاء الاصطناعي',
              caption:
                  'من أيقونة الدرع أعلى الشاشة افحص تداخلات الأدوية الموصوفة للمريض قبل تسليم الدواء لضمان سلامته.',
              pointer: AlignmentDirectional(0.28, -0.71),
              statusPill: 'فحص التعارضات الدوائية (AI)',
            ),
            _WalkthroughStep(
              title: '٥. مشاركة الروشتة PDF + QR أو واتساب',
              caption:
                  'أصدر روشتة PDF برمز QR أو أرسلها عبر واتساب ليستوردها المريض في «وثائقي» وتعمل كمنبّه يومي للجرعات.',
              pointer: AlignmentDirectional(-0.40, 0.30),
              statusPill: 'روشتة PDF + QR وواتساب',
            ),
            _WalkthroughStep(
              title: '٦. تبويب «مندوب التوزيع» وعهدة الصيدليات',
              caption:
                  'انتقل لتبويب «مندوب التوزيع» لمتابعة عدد الصيدليات، العبوات المتبقية لديها، إجمالي المبيعات، والمتبقي للتحصيل.',
              pointer: AlignmentDirectional(0.26, 0.90),
              statusPill: 'متابعة التوزيع والصيدليات',
            ),
            _WalkthroughStep(
              title: '٧. الجرد والتحصيل المالي وكشف الحساب',
              caption:
                  'اضغط «جرد وتحصيل» لتعديل المباع والمرتجع وتسجيل المبلغ المحصّل، ثم أرسل كشف حساب واتساب جاهز للصيدلية.',
              pointer: AlignmentDirectional(-0.28, 0.56),
              statusPill: '✓ جولة الصيدلي والمندوب مكتملة',
            ),
          ],
        WalkthroughTopic.merchant => const [
            _WalkthroughStep(
              title: '١. تبويب «المخزون» وإضافة البضاعة بالأسعار',
              caption:
                  'في تبويب «المخزون» اضغط «إضافة صنف» وسجّل سعر الشراء، التجزئة، الجملة، الكمية، وحد التنبيه للنقص.',
              pointer: AlignmentDirectional(0.62, -0.18),
              statusPill: 'تبويب المخزون — تسعير مزدوج',
            ),
            _WalkthroughStep(
              title: '٢. شاشة «البيع والفواتير» وبطاقات اليوم',
              caption:
                  'تظهر فوق الفواتير 4 بطاقات: مبيعات اليوم، ربح اليوم، لنا (العملاء)، وعلينا (الموردون). اضغط «فاتورة بيع جديدة».',
              pointer: AlignmentDirectional(-0.42, -0.15),
              statusPill: 'مؤشرات المبيعات والربح اللحظي',
            ),
            _WalkthroughStep(
              title: '٣. إنشاء فاتورة بيع (تجزئة/جملة · نقدي/آجل)',
              caption:
                  'أضف الأصناف والكميات، واختر نقدي أو آجل مع تحديد العميل والمدفوع الآن؛ يُخصم المخزون ويُرحّل المتبقي تلقائياً.',
              pointer: AlignmentDirectional(0.42, 0.58),
              statusPill: 'نافذة فاتورة البيع متعددة الأصناف',
            ),
            _WalkthroughStep(
              title: '٤. فاتورة «شراء / توريد» من الموردين',
              caption:
                  'استخدم زر «شراء / توريد» لإدخال بضاعة جديدة فتزداد الكمية في المخزون ويُسجّل أي مبلغ آجل في خانة «علينا».',
              pointer: AlignmentDirectional(0.42, -0.15),
              statusPill: 'توريد المخزون وحساب المورد',
            ),
            _WalkthroughStep(
              title: '٥. مشاركة الفاتورة مع العميل عبر واتساب',
              caption:
                  'من بطاقة أي فاتورة اضغط أيقونة المشاركة لإرسال الأصناف والإجمالي والمدفوع والمتبقي مباشرة لعميلك.',
              pointer: AlignmentDirectional(0.56, 0.48),
              statusPill: 'إيصال واتساب منسّق للعميل',
            ),
            _WalkthroughStep(
              title: '٦. تبويب «الديون (لنا/علينا)» وتسجيل السداد',
              caption:
                  'استعرض رصيد كل عميل ومورد، اضغط «تسجيل دفعة» عند السداد الجزئي أو الكامل، أو أرسل كشف حساب واتساب.',
              pointer: AlignmentDirectional(-0.34, 0.36),
              statusPill: 'دفتر الديون والتحصيل',
            ),
            _WalkthroughStep(
              title: '٧. تبويب «التقارير والإعدادات» وصافي الربح',
              caption:
                  'أضف المصاريف التشغيلية (إيجار/كهرباء/رواتب) ليعرض التطبيق صافي ربح الشهر الحقيقي مع إعدادات العملة والنسخ الاحتياطي.',
              pointer: AlignmentDirectional(0.72, -0.60),
              statusPill: '✓ جولة التاجر والمبيعات مكتملة',
            ),
          ],
        WalkthroughTopic.timeManagement => const [
            _WalkthroughStep(
              title: '١. واجهة «إدارة الوقت والتركيز» اليومية',
              caption:
                  'تعرض لك الشاشة بطاقتي «جلسات التركيز اليوم» و«مهام اليوم»، مؤقت البومودورو، وقائمة المهام. اضغط «مهمة جديدة».',
              pointer: AlignmentDirectional(0.70, -0.71),
              statusPill: 'شاشة إدارة الوقت الرئيسية',
            ),
            _WalkthroughStep(
              title: '٢. نافذة «مهمة جديدة» وتحديد الوقت والأولوية',
              caption:
                  'اكتب عنوان المهمة، اختر الأولوية (عالية/متوسطة/عادية)، واضبط وقت التنفيذ والمدة بالدقائق ثم اضغط «حفظ المهمة».',
              pointer: AlignmentDirectional(0.42, 0.56),
              statusPill: 'نافذة إضافة مهمة يومية',
            ),
            _WalkthroughStep(
              title: '٣. حفظ المهمة فوراً في جدول اليوم',
              caption:
                  'تُحفظ المهمة في قاعدة البيانات المحلية وتظهر مباشرة ضمن قائمة مهام اليوم مع التوقيت والأولوية.',
              pointer: AlignmentDirectional(-0.18, 0.50),
              statusPill: '✓ محفوظة في قاعدة البيانات',
            ),
            _WalkthroughStep(
              title: '٤. اختيار مدة جلسة التركيز (25 / 45 / 5 / 15 د)',
              caption:
                  'اختر نمط الجلسة المناسب من الشرائح فوق المؤقت: تركيز 25 د، عميق 45 د، أو استراحة قصيرة وطويلة.',
              pointer: AlignmentDirectional(-0.10, -0.26),
              statusPill: 'أنماط مؤقّت البومودورو',
            ),
            _WalkthroughStep(
              title: '٥. تشغيل المؤقّت والعمل بدون تشتيت',
              caption:
                  'اضغط «ابدأ التركيز» ليبدأ العداد الدائري بالعمل مع إمكانية الإيقاف المؤقت أو إعادة الضبط في أي لحظة.',
              pointer: AlignmentDirectional(-0.18, 0.22),
              statusPill: 'جلسة تركيز نشطة الآن',
            ),
            _WalkthroughStep(
              title: '٦. إنهاء المهمة واحتساب جلسات الإنجاز',
              caption:
                  'بمجرد وضع علامة ✓ بجانب المهمة أو انتهاء الجلسة يرتفع رصيد الجلسات والدقائق المنجزة تلقائياً.',
              pointer: AlignmentDirectional(-0.78, 0.62),
              statusPill: 'تحديث الإحصائيات اليومية',
            ),
            _WalkthroughStep(
              title: '٧. مزامنة مهامك مباشرة إلى Google Drive',
              caption:
                  'اضغط أيقونة السحابة أعلى الشاشة لرفع مهامك وجلسات التركيز إلى حسابك في Google Drive واستعادتها بأي وقت.',
              pointer: AlignmentDirectional(0.28, -0.71),
              statusPill: '✓ جولة إدارة الوقت مكتملة',
            ),
          ],
        WalkthroughTopic.cloudBackup => const [
            _WalkthroughStep(
              title: '١. فتح النسخ الاحتياطي من الإعدادات أو السحابة',
              caption:
                  'ادخل من تبويب «الإعدادات» في أي مساحة أو أيقونة السحابة ☁️ لفتح لوحة «النسخ الاحتياطي (Google Drive)».',
              pointer: AlignmentDirectional(0.0, 0.26),
              statusPill: 'نقطة الدخول الموحّدة للنسخ',
            ),
            _WalkthroughStep(
              title: '٢. تسجيل الدخول بحساب Google الخاص بك',
              caption:
                  'اضغط «تسجيل الدخول بحساب Google» ووافق على صلاحية مجلد التطبيق الخاص (`drive.appdata`) لحفظ بياناتك.',
              pointer: AlignmentDirectional(0.0, -0.10),
              statusPill: 'ربط آمن بحساب Google الشخصي',
            ),
            _WalkthroughStep(
              title: '٣. تجميع كل المساحات في نسخة واحدة شاملة',
              caption:
                  'النسخة الواحدة تجمع تلقائياً: وثائقي، العيادة والمرضى، الصيدلي والمندوب، التاجر والمبيعات، والمهام.',
              pointer: AlignmentDirectional(0.0, 0.14),
              statusPill: 'نسخة واحدة لكل المساحات الخمس',
            ),
            _WalkthroughStep(
              title: '٤. الضغط على «رفع نسخة الآن» للسحابة',
              caption:
                  'يتم تصدير البيانات بصيغة JSON ورفعها خلال ثوانٍ مباشرة إلى حسابك الشخصي في Google Drive.',
              pointer: AlignmentDirectional(-0.36, 0.42),
              statusPill: 'جارٍ الرفع إلى Google Drive',
            ),
            _WalkthroughStep(
              title: '٥. أين تُخزَّن بياناتك ومن يطّلع عليها؟',
              caption:
                  'الملف يُحفظ داخل مجلد التطبيق المخفي (`appDataFolder`) في Drive العميل نفسه — لا تُرسل لأي خادم خارجي.',
              pointer: AlignmentDirectional(0.0, -0.02),
              statusPill: 'خصوصية كاملة في Drive الخاص بك',
            ),
            _WalkthroughStep(
              title: '٦. متابعة سجل النسخ وآخر تاريخ مزامنة',
              caption:
                  'تظهر أمامك قائمة بالنسخ المحفوظة مع التاريخ والحجم لتتأكد دائماً من حداثة نسختك السحابية.',
              pointer: AlignmentDirectional(0.0, 0.18),
              statusPill: 'تم حفظ النسخة السحابية ✓',
            ),
            _WalkthroughStep(
              title: '٧. الاستعادة على أي هاتف جديد بضغطة واحدة',
              caption:
                  'عند تثبيت التطبيق على جهاز جديد، سجّل دخولك بنفس الحساب واضغط «استعادة آخر نسخة» لتعود كل بياناتك.',
              pointer: AlignmentDirectional(0.36, 0.42),
              statusPill: '✓ استعادة كاملة بدون فقدان بيانات',
            ),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final steps = _stepsFor(_topic);
    final step = steps[_stepIndex.clamp(0, steps.length - 1)];
    final totalDurationSeconds = steps.length * _secondsPerStep;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _topic.accentColor.withValues(alpha: 0.25),
        ),
        boxShadow: [
          BoxShadow(
            color: _topic.accentColor.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header banner
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _topic.accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.ondemand_video_rounded,
                  color: _topic.accentColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'الشرح التفاعلي الكامل خطوة بخطوة',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      'واجهات مطابقة للتطبيق · ${steps.length} خطوات ($totalDurationSeconds ثانية)',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: _toggleSpeed,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _topic.accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _topic.accentColor.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.speed_rounded,
                        size: 13,
                        color: _topic.accentColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _secondsPerStep == 5 ? '5ث/خطوة' : '8ث/خطوة',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: _topic.accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Topic switcher chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: WalkthroughTopic.values.map((t) {
                final selected = t == _topic;
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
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
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : null,
                      ),
                    ),
                    selected: selected,
                    selectedColor: t.accentColor,
                    onSelected: (_) => _selectTopic(t),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          // Realistic Mobile Frame Simulator (1:1 App Mirror)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 344),
              child: Container(
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: isDark ? Colors.grey.shade700 : Colors.grey.shade800,
                    width: 4.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Phone earpiece notch + status bar inside dark bezel
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF020617)
                            : const Color(0xFF1E293B),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Text(
                            '9:41',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: 46,
                            height: 5,
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          const Spacer(),
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.wifi_rounded,
                                  color: Colors.white70, size: 11),
                              SizedBox(width: 4),
                              Icon(Icons.battery_full_rounded,
                                  color: Colors.white70, size: 12),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Clipped App Viewport (Persistent Shell Header + Workspace Screen + Dialogs + BottomNav + Touch Cursor)
                    SizedBox(
                      height: 438,
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(25),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Full 1:1 Simulated App Scaffold
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 280),
                              child: _RealisticAppMirrorStage(
                                key: ValueKey('${_topic.name}_$_stepIndex'),
                                topic: _topic,
                                stepIndex: _stepIndex,
                                isDark: isDark,
                              ),
                            ),

                            // Scoped Animated Touch Cursor over the real target button
                            AnimatedAlign(
                              duration: const Duration(milliseconds: 420),
                              curve: Curves.easeOutCubic,
                              alignment: step.pointer,
                              child: IgnorePointer(
                                child: _AnimatedTouchCursor(
                                  animation: _pulseCtrl,
                                  color: _topic.accentColor,
                                ),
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
          const SizedBox(height: 10),

          // Real-time Step Timer Progress Bar + Step Count
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _topic.accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'خطوة ${_stepIndex + 1} من ${steps.length}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: _topic.accentColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AnimatedBuilder(
                  animation: _stepProgressCtrl,
                  builder: (context, _) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: _isPlaying ? _stepProgressCtrl.value : 1.0,
                        minHeight: 5,
                        backgroundColor: Colors.grey.withValues(alpha: 0.18),
                        color: _topic.accentColor,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              Text(
                step.statusPill,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: _topic.accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Current step explanation box
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _topic.accentColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _topic.accentColor.withValues(alpha: 0.22),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: _topic.accentColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  step.caption,
                  style: const TextStyle(fontSize: 12.2, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Playback controls & numbered step pills
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'الخطوة السابقة',
                onPressed: () => _goStep(_stepIndex - 1),
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                tooltip: _isPlaying ? 'إيقاف مؤقت' : 'تشغيل العرض',
                style: IconButton.styleFrom(
                  backgroundColor: _topic.accentColor,
                ),
                onPressed: _togglePlayPause,
                icon: Icon(
                  _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 20,
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                tooltip: 'الخطوة التالية',
                onPressed: () => _goStep(_stepIndex + 1),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              ),
              const Spacer(),
              Row(
                children: List.generate(steps.length, (i) {
                  final active = i == _stepIndex;
                  return GestureDetector(
                    onTap: () => _goStep(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      width: active ? 20 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: active
                            ? _topic.accentColor
                            : Colors.grey.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Action button: Go straight to that workspace or Google Drive
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _topic.accentColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _tryNow,
            icon: Icon(
              _topic == WalkthroughTopic.cloudBackup
                  ? Icons.cloud_upload_outlined
                  : Icons.open_in_new_rounded,
              size: 18,
            ),
            label: Text(
              _topic == WalkthroughTopic.cloudBackup
                  ? 'افتح النسخ الاحتياطي (Google Drive) الآن'
                  : 'انتقل إلى «${_topic.label}» وطبّق الآن',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedTouchCursor extends StatelessWidget {
  final Animation<double> animation;
  final Color color;

  const _AnimatedTouchCursor({
    required this.animation,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final v = animation.value;
        final ringSize = 26.0 + (v * 20.0);
        final opacity = (1.0 - v).clamp(0.0, 1.0);
        return SizedBox(
          width: 48,
          height: 48,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: ringSize,
                height: ringSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: color.withValues(alpha: opacity * 0.9),
                    width: 2.5,
                  ),
                  color: color.withValues(alpha: opacity * 0.18),
                ),
              ),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: Icon(Icons.touch_app_rounded, size: 15, color: color),
              ),
            ],
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// 1:1 REALISTIC APP MIRROR STAGE (Matches real WorkspaceShellScreen + workspaces)
// -----------------------------------------------------------------------------

class _RealisticAppMirrorStage extends StatelessWidget {
  final WalkthroughTopic topic;
  final int stepIndex;
  final bool isDark;

  const _RealisticAppMirrorStage({
    super.key,
    required this.topic,
    required this.stepIndex,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final subText = isDark ? Colors.white60 : AppColors.textSecondary;

    final String shellTitle = switch (topic) {
      WalkthroughTopic.documents => 'وثائقي',
      WalkthroughTopic.doctor => 'الدكتور والعيادة',
      WalkthroughTopic.pharmacist => 'الصيدلي والمندوب',
      WalkthroughTopic.merchant => 'التاجر والمبيعات',
      WalkthroughTopic.timeManagement => 'إدارة الوقت',
      WalkthroughTopic.cloudBackup => 'وثائقي',
    };
    final IconData shellIcon = topic == WalkthroughTopic.cloudBackup
        ? Icons.verified_user_rounded
        : topic.icon;
    final Color shellColor = topic == WalkthroughTopic.cloudBackup
        ? const Color(0xFF0F5132)
        : topic.accentColor;

    return Container(
      color: bg,
      child: Column(
        children: [
          // 1. EXACT Persistent WorkspaceShellScreen Top Bar
          _ShellTopBarMirror(
            title: shellTitle,
            icon: shellIcon,
            accentColor: shellColor,
            isDark: isDark,
            highlightSearch: topic == WalkthroughTopic.documents && stepIndex == 6,
            highlightBrief: topic == WalkthroughTopic.documents && stepIndex == 6,
          ),

          // 2. Exact Workspace Content + BottomNav / Dialog Overlay
          Expanded(
            child: switch (topic) {
              WalkthroughTopic.documents => _WathaiqiMirror(
                  stepIndex: stepIndex,
                  cardBg: cardBg,
                  subText: subText,
                  isDark: isDark,
                ),
              WalkthroughTopic.doctor => _DoctorMirror(
                  stepIndex: stepIndex,
                  cardBg: cardBg,
                  subText: subText,
                  isDark: isDark,
                ),
              WalkthroughTopic.pharmacist => _PharmacistMirror(
                  stepIndex: stepIndex,
                  cardBg: cardBg,
                  subText: subText,
                  isDark: isDark,
                ),
              WalkthroughTopic.merchant => _MerchantMirror(
                  stepIndex: stepIndex,
                  cardBg: cardBg,
                  subText: subText,
                  isDark: isDark,
                ),
              WalkthroughTopic.timeManagement => _TimeManagementMirror(
                  stepIndex: stepIndex,
                  cardBg: cardBg,
                  subText: subText,
                  isDark: isDark,
                ),
              WalkthroughTopic.cloudBackup => _CloudBackupMirror(
                  stepIndex: stepIndex,
                  cardBg: cardBg,
                  subText: subText,
                  isDark: isDark,
                ),
            },
          ),
        ],
      ),
    );
  }
}

class _ShellTopBarMirror extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accentColor;
  final bool isDark;
  final bool highlightSearch;
  final bool highlightBrief;

  const _ShellTopBarMirror({
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.isDark,
    this.highlightSearch = false,
    this.highlightBrief = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        border: Border(
          bottom: BorderSide(color: Colors.grey.withValues(alpha: 0.22)),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accentColor.withValues(alpha: 0.32)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 12, color: accentColor),
                const SizedBox(width: 4),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.keyboard_arrow_down_rounded,
                    size: 13, color: accentColor),
              ],
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: highlightSearch
                  ? accentColor.withValues(alpha: 0.16)
                  : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.search_rounded, size: 15, color: accentColor),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: highlightBrief
                  ? accentColor.withValues(alpha: 0.16)
                  : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.today_rounded, size: 14, color: accentColor),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 8,
                  backgroundColor: accentColor.withValues(alpha: 0.18),
                  child: Icon(Icons.person_outline, size: 10, color: accentColor),
                ),
                const SizedBox(width: 3),
                const Text('أحمد', style: TextStyle(fontSize: 9)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 1) WATHAIQI (Documents) 1:1 MIRROR
// =============================================================================

class _WathaiqiMirror extends StatelessWidget {
  final int stepIndex;
  final Color cardBg;
  final Color subText;
  final bool isDark;

  const _WathaiqiMirror({
    required this.stepIndex,
    required this.cardBg,
    required this.subText,
    required this.isDark,
  });

  static const _green = Color(0xFF0F5132);

  @override
  Widget build(BuildContext context) {
    final activeNav = switch (stepIndex) {
      0 || 1 || 2 => 0,
      3 || 4 => 1,
      5 => 4,
      _ => 0,
    };

    return Stack(
      children: [
        Column(
          children: [
            // Workspace AppBar matching WathaiqiOverviewScreen / WathaiqiDocumentsScreen
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              color: isDark ? const Color(0xFF111827) : Colors.white,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activeNav == 1
                              ? 'وثائقي والمرفقات'
                              : (activeNav == 4
                                  ? 'المصاريف والادخار'
                                  : 'أهلاً أحمد في وثائقي'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          activeNav == 1
                              ? 'بحث وتصفية واستيراد الوصفات'
                              : 'ملخص حالة الوثائق والمواعيد العاجلة وحاسبة الادخار',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 8.5, color: subText),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.help_rounded, size: 16, color: _green),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _green,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add, size: 12, color: Colors.white),
                        SizedBox(width: 3),
                        Text(
                          'إضافة وثيقة',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Body
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: _buildBody(),
              ),
            ),

            // Real 6-tab Wathaiqi BottomNavigationBar
            _MiniBottomNav(
              accent: _green,
              isDark: isDark,
              currentIndex: activeNav,
              items: const [
                (Icons.home_outlined, 'الرئيسية'),
                (Icons.folder_outlined, 'وثائقي'),
                (Icons.shield_outlined, 'الطوارئ'),
                (Icons.calendar_month_outlined, 'التقويم'),
                (Icons.calculate_outlined, 'المصاريف'),
                (Icons.settings_outlined, 'الإعدادات'),
              ],
            ),
          ],
        ),

        // Dialog / Modal Overlays for steps 1, 2, 4, 6
        if (stepIndex == 1 || stepIndex == 2)
          _DialogOverlay(
            isDark: isDark,
            title: 'إضافة وثيقة جديدة',
            accent: _green,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: stepIndex == 1
                          ? _green
                          : _green.withValues(alpha: 0.3),
                      width: stepIndex == 1 ? 1.5 : 1,
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, size: 15, color: _green),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'مسح بالصورة (AI) أو جملة سريعة:\n«تأمين السيارة ينتهي بعد 30 يوم»',
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const _MockFieldBox(label: 'العنوان', value: 'تأمين السيارة الشامل'),
                const SizedBox(height: 6),
                const Row(
                  children: [
                    Expanded(
                      child: _MockFieldBox(
                          label: 'التاريخ (هجري/ميلادي)', value: '1447/11/15 هـ'),
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: _MockFieldBox(label: 'ساعة التنبيه', value: '09:00 ص'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _green,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'حفظ الوثيقة والمرفق',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

        if (stepIndex == 4)
          _DialogOverlay(
            isDark: isDark,
            title: 'تسجيل تجديد: جواز السفر',
            accent: _green,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'تحديث تاريخ الانتهاء للموعد الجديد وحفظ العملية في السجل:',
                  style: TextStyle(fontSize: 9, color: subText),
                ),
                const SizedBox(height: 7),
                const _MockFieldBox(
                  label: 'تاريخ الانتهاء الجديد',
                  value: '2031-05-12',
                ),
                const SizedBox(height: 6),
                const _MockFieldBox(
                  label: 'المبلغ المدفوع للتجديد (ر.س)',
                  value: '300',
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('إلغاء', style: TextStyle(fontSize: 9.5, color: subText)),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _green,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Text(
                        'تأكيد التجديد',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

        if (stepIndex == 6)
          _DialogOverlay(
            isDark: isDark,
            title: 'ملخص اليوم الذكي والبحث الشامل',
            accent: _green,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const _MockFieldBox(
                  label: 'بحث في كل المساحات',
                  value: 'تأمين السيارة...',
                ),
                const SizedBox(height: 7),
                _MockTileCard(
                  cardBg: cardBg,
                  accent: AppColors.statusWarning,
                  icon: Icons.warning_amber_rounded,
                  title: 'عاجل: تجديد الإقامة',
                  subtitle: 'متبقي 3 أيام · تذكير 09:00 ص',
                  trailing: 'عرض',
                ),
                const SizedBox(height: 5),
                _MockTileCard(
                  cardBg: cardBg,
                  accent: _green,
                  icon: Icons.medication_outlined,
                  title: 'جرعة الضغط المسائية',
                  subtitle: 'الساعة 8:00 م · يومياً',
                  trailing: '✓ تم',
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBody() {
    if (stepIndex == 3 || stepIndex == 4) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search, size: 13, color: subText),
                      const SizedBox(width: 5),
                      Text('ابحث باسم الوثيقة أو الرقم...',
                          style: TextStyle(fontSize: 9.5, color: subText)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: _green.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'استيراد وصفة',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: _green,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _MockTileCard(
            cardBg: cardBg,
            accent: AppColors.statusWarning,
            icon: Icons.badge_outlined,
            title: 'جواز السفر الشخصي',
            subtitle: 'ينتهي خلال 12 يوماً · هجري/ميلادي',
            trailing: 'تسجيل تجديد',
          ),
          const SizedBox(height: 7),
          _MockTileCard(
            cardBg: cardBg,
            accent: _green,
            icon: Icons.directions_car_outlined,
            title: 'تأمين السيارة الشامل',
            subtitle: 'سليم · متبقي 315 يوماً · مرفق PDF',
            trailing: 'تفاصيل',
          ),
          const SizedBox(height: 7),
          _MockTileCard(
            cardBg: cardBg,
            accent: const Color(0xFF0D9488),
            icon: Icons.medication_outlined,
            title: 'وصفة: أموكسيسيلين (مستوردة)',
            subtitle: 'منبّه يومي كل 12 ساعة لمدة 7 أيام',
            trailing: 'نشط',
          ),
        ],
      );
    }

    if (stepIndex == 5) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _green.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _green.withValues(alpha: 0.28)),
            ),
            child: const Row(
              children: [
                Icon(Icons.savings_outlined, color: _green, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('حاسبة الادخار وتجنب الغرامات',
                          style: TextStyle(
                              fontSize: 10.5, fontWeight: FontWeight.bold)),
                      Text('وفّرت 1,450 ر.س غرامات تأخير هذا العام',
                          style: TextStyle(fontSize: 9.5, color: _green)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _MockTileCard(
            cardBg: cardBg,
            accent: Colors.redAccent,
            icon: Icons.medical_information_outlined,
            title: 'بطاقة الطوارئ الطبية',
            subtitle: 'فصيلة الدم O+ · الحساسية · جهة اتصال طوارئ',
            trailing: 'مشاركة',
          ),
          const SizedBox(height: 7),
          _MockTileCard(
            cardBg: cardBg,
            accent: _green,
            icon: Icons.calendar_month_outlined,
            title: 'تقويم التجديدات (هجري + ميلادي)',
            subtitle: '3 مواعيد هذا الشهر · مزامنة تقويم الجهاز',
            trailing: 'فتح',
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Expanded(
              child: _MiniKpiCard(
                title: 'عاجل / منتهي',
                value: '2',
                color: AppColors.statusExpired,
                icon: Icons.error_outline,
              ),
            ),
            SizedBox(width: 6),
            Expanded(
              child: _MiniKpiCard(
                title: 'قريباً',
                value: '3',
                color: AppColors.statusWarning,
                icon: Icons.schedule_rounded,
              ),
            ),
            SizedBox(width: 6),
            Expanded(
              child: _MiniKpiCard(
                title: 'سليم',
                value: '11',
                color: _green,
                icon: Icons.check_circle_outline,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        const Text(
          'الأولويات العاجلة',
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        _MockTileCard(
          cardBg: cardBg,
          accent: AppColors.statusWarning,
          icon: Icons.directions_car_filled_outlined,
          title: 'استمارة المركبة',
          subtitle: 'ينتهي خلال 5 أيام · 1447/10/20 هـ',
          trailing: 'تجديد',
        ),
        const SizedBox(height: 6),
        _MockTileCard(
          cardBg: cardBg,
          accent: _green,
          icon: Icons.home_work_outlined,
          title: 'عقد إيجار الشقة',
          subtitle: 'دفعة ربع سنوية · تذكير 09:00 ص',
          trailing: 'سليم',
        ),
      ],
    );
  }
}

// =============================================================================
// 2) DOCTOR & CLINIC 1:1 MIRROR
// =============================================================================

class _DoctorMirror extends StatelessWidget {
  final int stepIndex;
  final Color cardBg;
  final Color subText;
  final bool isDark;

  const _DoctorMirror({
    required this.stepIndex,
    required this.cardBg,
    required this.subText,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final activeNav = switch (stepIndex) {
      0 => 0,
      1 || 2 || 3 || 4 => 1,
      5 => 2,
      _ => 3,
    };

    return Stack(
      children: [
        Column(
          children: [
            // Exact AppBar per tab
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              color: isDark ? const Color(0xFF111827) : Colors.white,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          switch (activeNav) {
                            0 => 'مرحباً بك د. أحمد',
                            1 => stepIndex >= 2
                                ? 'ملف المريض: محمد العتيبي'
                                : 'المرضى',
                            2 => 'التنبيهات والمتابعة',
                            _ => 'الإعدادات والنسخ الاحتياطي',
                          },
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          switch (activeNav) {
                            0 => 'إليك ملخص حالة المرضى والعلاجات اليوم',
                            1 => stepIndex >= 2
                                ? 'الخطة العلاجية والأدوية والواتساب'
                                : 'إدارة ومتابعة المرضى',
                            2 => 'علاجات تنتهي قريباً ومنتهية',
                            _ => 'حساب Google Drive وتنبيهات العيادة',
                          },
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 8.5, color: subText),
                        ),
                      ],
                    ),
                  ),
                  if (activeNav == 0)
                    Icon(Icons.exit_to_app_rounded, size: 16, color: subText),
                ],
              ),
            ),

            // Body
            Expanded(
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: _buildBody(),
                  ),
                  if (stepIndex == 1)
                    Positioned(
                      left: 12,
                      bottom: 10,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Colors.black26, blurRadius: 6),
                          ],
                        ),
                        child: const Icon(Icons.add,
                            color: Colors.white, size: 18),
                      ),
                    ),
                ],
              ),
            ),

            // Real 4-tab Doctor BottomNavigationBar
            _MiniBottomNav(
              accent: AppColors.primary,
              isDark: isDark,
              currentIndex: activeNav,
              items: const [
                (Icons.dashboard_outlined, 'الرئيسية'),
                (Icons.people_outline, 'المرضى'),
                (Icons.notifications_none_outlined, 'التنبيهات'),
                (Icons.settings_outlined, 'الإعدادات'),
              ],
            ),
          ],
        ),

        if (stepIndex == 3)
          _DialogOverlay(
            isDark: isDark,
            title: 'تلخيص الحالة الذكي (AI)',
            accent: const Color(0xFF7C3AED),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C3AED).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    '• التشخيص: ارتفاع ضغط الدم + التهاب حلق\n'
                    '• أدوية نشطة: أملوديبين 5mg (ينتهي بعد يومين)\n'
                    '• التوصية الآن: مراجعة القراءة وتجديد الوصفة',
                    style: TextStyle(fontSize: 9.5, height: 1.5),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C3AED),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'نسخ أو مشاركة التقرير',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBody() {
    if (stepIndex == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Expanded(
                child: _MiniKpiCard(
                  title: 'إجمالي المرضى',
                  value: '48',
                  color: AppColors.primary,
                  icon: Icons.people_outline,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _MiniKpiCard(
                  title: 'الخطط العلاجية',
                  value: '64',
                  color: AppColors.secondary,
                  icon: Icons.description_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Row(
            children: [
              Expanded(
                child: _MiniKpiCard(
                  title: 'علاجات نشطة',
                  value: '29',
                  color: AppColors.statusActive,
                  icon: Icons.check_circle_outline,
                ),
              ),
              SizedBox(width: 6),
              Expanded(
                child: _MiniKpiCard(
                  title: 'تنتهي قريباً',
                  value: '5',
                  color: AppColors.statusEndingSoon,
                  icon: Icons.warning_amber_rounded,
                ),
              ),
              SizedBox(width: 6),
              Expanded(
                child: _MiniKpiCard(
                  title: 'منتهية',
                  value: '2',
                  color: AppColors.statusExpired,
                  icon: Icons.error_outline,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'العلاجات ذات الأولوية',
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 5),
          _MockTileCard(
            cardBg: cardBg,
            accent: AppColors.statusEndingSoon,
            icon: Icons.medication_outlined,
            title: 'محمد العتيبي · أملوديبين 5mg',
            subtitle: 'تنتهي الجرعة خلال يومين',
            trailing: 'متابعة',
          ),
        ],
      );
    }

    if (stepIndex == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                Icon(Icons.search, size: 13, color: subText),
                const SizedBox(width: 6),
                Text('البحث بالاسم أو رقم الهاتف...',
                    style: TextStyle(fontSize: 9.5, color: subText)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _MockTileCard(
            cardBg: cardBg,
            accent: AppColors.primary,
            icon: Icons.person_outline,
            title: 'محمد العتيبي',
            subtitle: '0551234567 · خطتان علاجيتان',
            trailing: 'نشط',
          ),
          const SizedBox(height: 6),
          _MockTileCard(
            cardBg: cardBg,
            accent: AppColors.statusEndingSoon,
            icon: Icons.person_outline,
            title: 'سارة السالم',
            subtitle: '0509876543 · علاج ينتهي غداً',
            trailing: 'قريباً',
          ),
        ],
      );
    }

    if (stepIndex >= 2 && stepIndex <= 4) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(10),
                    border:
                        Border.all(color: Colors.grey.withValues(alpha: 0.22)),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('خطة الضغط المزمن',
                          style: TextStyle(
                              fontSize: 10.5, fontWeight: FontWeight.bold)),
                      Text('دواءان · المتابعة كل 30 يوم',
                          style: TextStyle(
                              fontSize: 9, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome, size: 12, color: Colors.white),
                    SizedBox(width: 4),
                    Text('تلخيص AI',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _MockTileCard(
            cardBg: cardBg,
            accent: AppColors.primary,
            icon: Icons.medication_rounded,
            title: 'أملوديبين 5 ملغ — حبة مساءً',
            subtitle: 'المدة: 30 يوماً · ينتهي بعد يومين',
            trailing: 'نشط',
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF16A34A),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'إرسال واتساب للمريض',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '+ إضافة دواء للخطة',
                    style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    if (stepIndex == 5) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MockTileCard(
            cardBg: cardBg,
            accent: AppColors.statusExpired,
            icon: Icons.notifications_active_outlined,
            title: 'منتهي: مضاد حيوي — علي القحطاني',
            subtitle: 'انتهى قبل يوم · جاهز للتقييم والتجديد',
            trailing: 'تجديد ↺',
          ),
          const SizedBox(height: 7),
          _MockTileCard(
            cardBg: cardBg,
            accent: AppColors.statusEndingSoon,
            icon: Icons.schedule_rounded,
            title: 'قريباً: منظم السكر — محمد العتيبي',
            subtitle: 'يتبقى يومان على انتهاء الجرعة',
            trailing: 'تواصل',
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MockTileCard(
          cardBg: cardBg,
          accent: const Color(0xFF059669),
          icon: Icons.cloud_done_outlined,
          title: 'النسخ الاحتياطي السحابي (Google Drive)',
          subtitle: 'مربوط بحساب doctor.ahmed@gmail.com',
          trailing: 'مزامنة',
        ),
        const SizedBox(height: 7),
        _MockTileCard(
          cardBg: cardBg,
          accent: AppColors.primary,
          icon: Icons.alarm_outlined,
          title: 'تذكير انتهاء العلاجات للعيادة',
          subtitle: 'التنبيه قبل 3 أيام · الساعة 09:00 صباحاً',
          trailing: 'مفعّل',
        ),
      ],
    );
  }
}

// =============================================================================
// 3) PHARMACIST & REP 1:1 MIRROR
// =============================================================================

class _PharmacistMirror extends StatelessWidget {
  final int stepIndex;
  final Color cardBg;
  final Color subText;
  final bool isDark;

  const _PharmacistMirror({
    required this.stepIndex,
    required this.cardBg,
    required this.subText,
    required this.isDark,
  });

  static const _teal = Color(0xFF0D9488);

  @override
  Widget build(BuildContext context) {
    final activeNav = switch (stepIndex) {
      0 || 1 => 0,
      2 || 3 || 4 => 1,
      5 || 6 => 2,
      _ => 0,
    };

    final appBarTitle = switch (activeNav) {
      0 => 'الصيدلي — المخزون والصلاحية',
      1 => 'الصيدلي — سجل الصرف والجرعات',
      2 => 'مندوب التوزيع — جرد الصيدليات',
      _ => 'إعدادات الصيدلي والمندوب',
    };

    final actionLabel = switch (activeNav) {
      0 => 'إضافة دواء',
      1 => 'صرف وصفة',
      _ => 'تسجيل دفعة',
    };

    return Stack(
      children: [
        Column(
          children: [
            // Exact Pharmacist AppBar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              color: isDark ? const Color(0xFF111827) : Colors.white,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      appBarTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.health_and_safety_outlined,
                    size: 16,
                    color: _teal,
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _teal,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add, size: 12, color: Colors.white),
                        const SizedBox(width: 3),
                        Text(
                          actionLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Body
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: _buildBody(),
              ),
            ),

            // Exact 4-tab Pharmacist BottomNavigationBar
            _MiniBottomNav(
              accent: _teal,
              isDark: isDark,
              currentIndex: activeNav,
              items: const [
                (Icons.inventory_2_outlined, 'المخزون'),
                (Icons.receipt_long_outlined, 'صرف الجرعات'),
                (Icons.local_shipping_outlined, 'مندوب التوزيع'),
                (Icons.settings_outlined, 'الإعدادات'),
              ],
            ),
          ],
        ),

        if (stepIndex == 1)
          _DialogOverlay(
            isDark: isDark,
            title: 'إضافة دواء للمخزون',
            accent: _teal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const _MockFieldBox(
                    label: 'الاسم التجاري *', value: 'أوجمنتين 1 غرام'),
                const SizedBox(height: 6),
                const Row(
                  children: [
                    Expanded(
                      child: _MockFieldBox(
                          label: 'رقم التشغيلة', value: 'B-2026-88'),
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: _MockFieldBox(
                          label: 'الكمية المتوفرة', value: '45 علبة'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const _MockFieldBox(
                    label: 'تاريخ الانتهاء', value: '2027-08-30'),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('إلغاء', style: TextStyle(fontSize: 9.5, color: subText)),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _teal,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Text(
                        'حفظ الدواء',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

        if (stepIndex == 3)
          _DialogOverlay(
            isDark: isDark,
            title: 'فاحص تعارضات الصيدلية (AI)',
            accent: _teal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _teal.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'الأدوية المختارة: وارفارين + أسبرين\n'
                    '⚠️ تنبيه تداخل متوسط: يُنصح بفاصل زمني ومراجعة الطبيب.',
                    style: TextStyle(fontSize: 9.5, height: 1.5),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _teal,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'فهمت · متابعة الصرف',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBody() {
    if (stepIndex == 0 || stepIndex == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Expanded(
                child: _MiniKpiCard(
                  title: 'إجمالي الأصناف',
                  value: '84',
                  color: _teal,
                  icon: Icons.medication_outlined,
                ),
              ),
              SizedBox(width: 6),
              Expanded(
                child: _MiniKpiCard(
                  title: 'قرب الانتهاء',
                  value: '3',
                  color: AppColors.statusWarning,
                  icon: Icons.event_busy_outlined,
                ),
              ),
              SizedBox(width: 6),
              Expanded(
                child: _MiniKpiCard(
                  title: 'نقص مخزون',
                  value: '4',
                  color: AppColors.statusExpired,
                  icon: Icons.warning_amber_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _MockTileCard(
            cardBg: cardBg,
            accent: _teal,
            icon: Icons.inventory_2_outlined,
            title: 'أوجمنتين 1 غرام · تشغيلة B-88',
            subtitle: 'الرصيد: 45 علبة · الانتهاء: 2027-08',
            trailing: 'سليم',
          ),
          const SizedBox(height: 6),
          _MockTileCard(
            cardBg: cardBg,
            accent: AppColors.statusWarning,
            icon: Icons.inventory_2_outlined,
            title: 'فيتامين D3 5000 · تشغيلة V-19',
            subtitle: 'متبقي 18 يوماً على الصلاحية (FEFO أولاً)',
            trailing: 'عاجل',
          ),
        ],
      );
    }

    if (stepIndex >= 2 && stepIndex <= 4) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'فهد الدوسري · أوجمنتين 1 غرام',
                        style: TextStyle(
                            fontSize: 10.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Text('اليوم',
                        style: TextStyle(
                            fontSize: 9, color: AppColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'الجرعة: قرص كل 12 ساعة (لمدة 7 أيام) · خُصم آلياً من FEFO',
                  style: TextStyle(fontSize: 9, color: subText),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: _teal.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.qr_code_2_rounded,
                              size: 13, color: _teal),
                          SizedBox(width: 4),
                          Text(
                            'PDF + QR',
                            style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: _teal),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border:
                            Border.all(color: Colors.grey.withValues(alpha: 0.35)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.share_outlined, size: 12),
                          SizedBox(width: 4),
                          Text('واتساب', style: TextStyle(fontSize: 9.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    // Rep Tab
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Expanded(
              child: _MiniKpiCard(
                title: 'الصيدليات (6) · الدفعات',
                value: '12',
                color: _teal,
                icon: Icons.storefront_outlined,
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: _MiniKpiCard(
                title: 'متبقي للتحصيل',
                value: '3,800 ر.س',
                color: AppColors.statusWarning,
                icon: Icons.account_balance_wallet_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.withValues(alpha: 0.22)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'صيدلية النور · دواء شراب أطفال',
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              const Text(
                'منزّل: 20 (+2 بونص) · مباع: 14 · متبقي: 8',
                style: TextStyle(fontSize: 9),
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: const LinearProgressIndicator(
                  value: 0.70,
                  minHeight: 5,
                  color: _teal,
                ),
              ),
              const SizedBox(height: 7),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _teal.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'جرد وتحصيل',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: _teal,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      border:
                          Border.all(color: Colors.grey.withValues(alpha: 0.35)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text('واتساب', style: TextStyle(fontSize: 9.5)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 4) MERCHANT & SALES 1:1 MIRROR
// =============================================================================

class _MerchantMirror extends StatelessWidget {
  final int stepIndex;
  final Color cardBg;
  final Color subText;
  final bool isDark;

  const _MerchantMirror({
    required this.stepIndex,
    required this.cardBg,
    required this.subText,
    required this.isDark,
  });

  static const _amber = Color(0xFFD97706);

  @override
  Widget build(BuildContext context) {
    final activeTab = switch (stepIndex) {
      0 => 1, // المخزون
      1 || 2 || 3 || 4 => 0, // البيع والفواتير
      5 => 2, // الديون
      _ => 3, // التقارير والإعدادات
    };

    return Stack(
      children: [
        Column(
          children: [
            // Exact Merchant AppBar + 4-Tab TabBar
            Container(
              color: isDark ? const Color(0xFF111827) : Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(10, 6, 10, 4),
                    child: Text(
                      'التاجر والمبيعات',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      _MerchantTabItem(
                        icon: Icons.point_of_sale_rounded,
                        label: 'البيع والفواتير',
                        active: activeTab == 0,
                      ),
                      _MerchantTabItem(
                        icon: Icons.inventory_2_outlined,
                        label: 'المخزون',
                        active: activeTab == 1,
                      ),
                      _MerchantTabItem(
                        icon: Icons.account_balance_wallet_outlined,
                        label: 'الديون (لنا/علينا)',
                        active: activeTab == 2,
                      ),
                      _MerchantTabItem(
                        icon: Icons.analytics_outlined,
                        label: 'التقارير والإعدادات',
                        active: activeTab == 3,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Body
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: _buildBody(activeTab),
              ),
            ),
          ],
        ),

        if (stepIndex == 2)
          _DialogOverlay(
            isDark: isDark,
            title: 'فاتورة بيع جديدة',
            accent: _amber,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const _MockFieldBox(
                    label: 'العميل', value: 'سوبرماركت البركة (آجل)'),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: _amber.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('• أرز بسمتي 10كغ × 4 كرتون = 600 ر.س',
                          style: TextStyle(fontSize: 9.5)),
                      Text('• زيت طبخ 1.5ل × 2 كرتون = 240 ر.س',
                          style: TextStyle(fontSize: 9.5)),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                const Row(
                  children: [
                    Expanded(
                      child: _MockFieldBox(
                          label: 'الإجمالي', value: '840 ر.س'),
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: _MockFieldBox(
                          label: 'المدفوع الآن', value: '500 ر.س'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('إلغاء', style: TextStyle(fontSize: 9.5, color: subText)),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _amber,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Text(
                        'اعتماد وحفظ الفاتورة',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBody(int activeTab) {
    if (activeTab == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: _MiniKpiCard(
                  title: 'أصناف المخزون',
                  value: '36',
                  color: _amber,
                  icon: Icons.inventory_2_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                decoration: BoxDecoration(
                  color: _amber,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.add, size: 13, color: Colors.white),
                    SizedBox(width: 4),
                    Text('إضافة صنف',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _MockTileCard(
            cardBg: cardBg,
            accent: _amber,
            icon: Icons.local_mall_outlined,
            title: 'أرز بسمتي 10كغ (كرتون)',
            subtitle: 'شراء: 120 · تجزئة: 165 · جملة: 150 ر.س',
            trailing: 'متاح: 28',
          ),
          const SizedBox(height: 6),
          _MockTileCard(
            cardBg: cardBg,
            accent: AppColors.statusWarning,
            icon: Icons.local_mall_outlined,
            title: 'زيت طبخ 1.5 لتر',
            subtitle: 'شراء: 95 · تجزئة: 125 · جملة: 118 ر.س',
            trailing: 'ناقص: 3',
          ),
        ],
      );
    }

    if (activeTab == 2) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Expanded(
                child: _MiniKpiCard(
                  title: 'لنا عند العملاء',
                  value: '2,340 ر.س',
                  color: AppColors.primary,
                  icon: Icons.arrow_downward_rounded,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _MiniKpiCard(
                  title: 'علينا للموردين',
                  value: '950 ر.س',
                  color: AppColors.statusExpired,
                  icon: Icons.arrow_upward_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Expanded(
                      child: Text('سوبرماركت البركة (عميل)',
                          style: TextStyle(
                              fontSize: 10.5, fontWeight: FontWeight.bold)),
                    ),
                    Text('340 ر.س',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _amber,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Text('تسجيل دفعة',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        border: Border.all(
                            color: Colors.grey.withValues(alpha: 0.35)),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Text('كشف واتساب',
                          style: TextStyle(fontSize: 9.5)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (activeTab == 3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Expanded(
                child: _MiniKpiCard(
                  title: 'أرباح الشهر',
                  value: '9,400 ر.س',
                  color: AppColors.statusActive,
                  icon: Icons.trending_up_rounded,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _MiniKpiCard(
                  title: 'صافي الربح بعد المصاريف',
                  value: '7,200 ر.س',
                  color: _amber,
                  icon: Icons.account_balance_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _MockTileCard(
            cardBg: cardBg,
            accent: AppColors.statusExpired,
            icon: Icons.receipt_outlined,
            title: 'المصاريف التشغيلية (2,200 ر.س)',
            subtitle: 'إيجار المحل · كهرباء · نقل بضاعة',
            trailing: '+ مصروف',
          ),
          const SizedBox(height: 6),
          _MockTileCard(
            cardBg: cardBg,
            accent: const Color(0xFF059669),
            icon: Icons.cloud_upload_outlined,
            title: 'النسخ الاحتياطي في Google Drive',
            subtitle: 'حفظ الفواتير والمخزون ودفتر الديون',
            trailing: 'نسخ الآن',
          ),
        ],
      );
    }

    // Tab 0: Sales & Invoices (steps 1, 2, 3, 4)
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Expanded(
              child: _MiniKpiCard(
                title: 'مبيعات اليوم',
                value: '1,840 ر.س',
                color: _amber,
                icon: Icons.point_of_sale,
              ),
            ),
            SizedBox(width: 6),
            Expanded(
              child: _MiniKpiCard(
                title: 'ربح اليوم',
                value: '365 ر.س',
                color: AppColors.statusActive,
                icon: Icons.trending_up,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Row(
          children: [
            Expanded(
              child: _MiniKpiCard(
                title: 'لنا (العملاء)',
                value: '2,340 ر.س',
                color: AppColors.primary,
                icon: Icons.arrow_downward_rounded,
              ),
            ),
            SizedBox(width: 6),
            Expanded(
              child: _MiniKpiCard(
                title: 'علينا (الموردون)',
                value: '950 ر.س',
                color: AppColors.statusExpired,
                icon: Icons.arrow_upward_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: _amber,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_shopping_cart,
                        size: 13, color: Colors.white),
                    SizedBox(width: 4),
                    Text('فاتورة بيع جديدة',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _amber),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.local_shipping_outlined,
                        size: 13, color: _amber),
                    SizedBox(width: 4),
                    Text('شراء / توريد',
                        style: TextStyle(
                            color: _amber,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _MockTileCard(
          cardBg: cardBg,
          accent: _amber,
          icon: Icons.receipt_long_rounded,
          title: 'فاتورة بيع · سوبرماركت البركة',
          subtitle: 'الإجمالي: 840 · مدفوع: 500 · متبقي: 340 ر.س',
          trailing: 'واتساب ↗',
        ),
      ],
    );
  }
}

class _MerchantTabItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;

  const _MerchantTabItem({
    required this.icon,
    required this.label,
    required this.active,
  });

  static const _amber = Color(0xFFD97706);

  @override
  Widget build(BuildContext context) {
    final c = active ? _amber : AppColors.textSecondary;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? _amber : Colors.transparent,
              width: 2.2,
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: c),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 7.8,
                fontWeight: active ? FontWeight.bold : FontWeight.normal,
                color: c,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 5) TIME MANAGEMENT 1:1 MIRROR
// =============================================================================

class _TimeManagementMirror extends StatelessWidget {
  final int stepIndex;
  final Color cardBg;
  final Color subText;
  final bool isDark;

  const _TimeManagementMirror({
    required this.stepIndex,
    required this.cardBg,
    required this.subText,
    required this.isDark,
  });

  static const _indigo = Color(0xFF4F46E5);

  @override
  Widget build(BuildContext context) {
    final timerRunning = stepIndex == 4;
    final taskDone = stepIndex >= 5;
    final deepSelected = stepIndex >= 3;

    return Stack(
      children: [
        Column(
          children: [
            // Exact Time Management AppBar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              color: isDark ? const Color(0xFF111827) : Colors.white,
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'إدارة الوقت والتركيز',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.cloud_upload_outlined,
                    size: 16,
                    color: _indigo,
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _indigo,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add, size: 12, color: Colors.white),
                        SizedBox(width: 3),
                        Text(
                          'مهمة جديدة',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Body matching real TimeManagementWorkspaceScreen
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 2-card summary strip
                    Row(
                      children: [
                        Expanded(
                          child: _MiniKpiCard(
                            title: 'جلسات التركيز اليوم',
                            value: taskDone ? '4 جلسة' : '3 جلسة',
                            color: _indigo,
                            icon: Icons.bolt_rounded,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniKpiCard(
                            title: 'مهام اليوم',
                            value: taskDone ? '2 / 3 مكتملة' : '1 / 3 مكتملة',
                            color: AppColors.statusActive,
                            icon: Icons.checklist_rounded,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Focus Timer Card
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border:
                            Border.all(color: Colors.grey.withValues(alpha: 0.22)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _TimerPresetChip('تركيز 25 د', !deepSelected),
                              const SizedBox(width: 4),
                              _TimerPresetChip('عميق 45 د', deepSelected),
                              const SizedBox(width: 4),
                              const _TimerPresetChip('استراحة 5 د', false),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: 78,
                            height: 78,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 78,
                                  height: 78,
                                  child: CircularProgressIndicator(
                                    value: timerRunning ? 0.65 : 1.0,
                                    strokeWidth: 6,
                                    backgroundColor:
                                        _indigo.withValues(alpha: 0.14),
                                    color: _indigo,
                                  ),
                                ),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      timerRunning
                                          ? '29:15'
                                          : (deepSelected ? '45:00' : '25:00'),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: _indigo,
                                      ),
                                    ),
                                    Text(
                                      timerRunning ? 'نشط' : 'جاهز',
                                      style: TextStyle(
                                          fontSize: 8.5, color: subText),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: _indigo,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  timerRunning ? 'إيقاف مؤقت' : 'ابدأ التركيز',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color:
                                          Colors.grey.withValues(alpha: 0.35)),
                                ),
                                child: const Text('إعادة ضبط',
                                    style: TextStyle(fontSize: 9.5)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Task list row
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: Colors.grey.withValues(alpha: 0.22)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            taskDone
                                ? Icons.check_box_rounded
                                : Icons.check_box_outline_blank_rounded,
                            color: taskDone ? AppColors.statusActive : _indigo,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'مراجعة فواتير اليوم والديون',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    decoration: taskDone
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                                Text(
                                  '09:30 ص · 45 دقيقة · أولوية عالية',
                                  style: TextStyle(fontSize: 8.5, color: subText),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.statusExpired
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'عالية',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.statusExpired,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        if (stepIndex == 1)
          _DialogOverlay(
            isDark: isDark,
            title: 'مهمة جديدة',
            accent: _indigo,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const _MockFieldBox(
                    label: 'عنوان المهمة',
                    value: 'مراجعة فواتير اليوم والديون'),
                const SizedBox(height: 6),
                const Row(
                  children: [
                    Expanded(
                      child: _MockFieldBox(label: 'الساعة', value: '09:30 ص'),
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child:
                          _MockFieldBox(label: 'المدة (د)', value: '45 دقيقة'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const _MockFieldBox(label: 'الأولوية', value: 'عالية 🔴'),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('إلغاء', style: TextStyle(fontSize: 9.5, color: subText)),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _indigo,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Text(
                        'حفظ المهمة',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TimerPresetChip extends StatelessWidget {
  final String label;
  final bool selected;

  const _TimerPresetChip(this.label, this.selected);

  @override
  Widget build(BuildContext context) {
    const indigo = Color(0xFF4F46E5);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: selected ? indigo : indigo.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.bold,
          color: selected ? Colors.white : indigo,
        ),
      ),
    );
  }
}

// =============================================================================
// 6) GOOGLE DRIVE CLOUD BACKUP 1:1 MIRROR
// =============================================================================

class _CloudBackupMirror extends StatelessWidget {
  final int stepIndex;
  final Color cardBg;
  final Color subText;
  final bool isDark;

  const _CloudBackupMirror({
    required this.stepIndex,
    required this.cardBg,
    required this.subText,
    required this.isDark,
  });

  static const _emerald = Color(0xFF059669);

  @override
  Widget build(BuildContext context) {
    final signedIn = stepIndex >= 2;

    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'النسخ الاحتياطي (Google Drive)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _emerald.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          signedIn
                              ? Icons.cloud_done_rounded
                              : Icons.cloud_off_rounded,
                          color: _emerald,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            signedIn
                                ? 'مرتبط بحساب: ahmed.dev@gmail.com'
                                : 'لم يتم ربط حساب Google بعد',
                            style: const TextStyle(
                                fontSize: 10.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (!signedIn)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _emerald,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'تسجيل الدخول بحساب Google',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold),
                        ),
                      )
                    else ...[
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _emerald.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'يشمل: وثائقي + العيادة + الصيدلي والمندوب + التاجر + المهام\n'
                          'الموقع: مجلد التطبيق الخاص (appDataFolder) في Drive العميل',
                          style: TextStyle(fontSize: 9, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _emerald,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                stepIndex == 3
                                    ? 'جارٍ الرفع للسحابة...'
                                    : 'رفع نسخة الآن',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: _emerald),
                              ),
                              child: const Text(
                                'استعادة آخر نسخة',
                                style: TextStyle(
                                    color: _emerald,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              _MockTileCard(
                cardBg: cardBg,
                accent: _emerald,
                icon: Icons.history_rounded,
                title: 'monazzem-backup-latest.json',
                subtitle: stepIndex >= 5
                    ? 'آخر مزامنة: اليوم · 142 كيلوبايت'
                    : 'تشفير خاص لحسابك في Google Drive',
                trailing: stepIndex >= 5 ? 'جاهز ✓' : 'آمن',
              ),
            ],
          ),
        ),

        if (stepIndex == 6)
          _DialogOverlay(
            isDark: isDark,
            title: 'تأكيد استعادة النسخة الاحتياطية',
            accent: _emerald,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'سيتم استرجاع جميع الوثائق، المرضى، الصيدلية، المبيعات، والمهام إلى هذا الجهاز.',
                  style: TextStyle(fontSize: 9.5, color: subText, height: 1.4),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('إلغاء', style: TextStyle(fontSize: 9.5, color: subText)),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _emerald,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Text(
                        'تأكيد الاستعادة',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// =============================================================================
// REUSABLE MINI REAL-APP UI BUILDING BLOCKS
// =============================================================================

class _MiniBottomNav extends StatelessWidget {
  final Color accent;
  final bool isDark;
  final int currentIndex;
  final List<(IconData, String)> items;

  const _MiniBottomNav({
    required this.accent,
    required this.isDark,
    required this.currentIndex,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111827) : Colors.white,
        border: Border(
          top: BorderSide(color: Colors.grey.withValues(alpha: 0.22)),
        ),
      ),
      child: Row(
        children: List.generate(items.length, (i) {
          final selected = i == currentIndex;
          final (icon, label) = items[i];
          final color = selected ? accent : AppColors.textSecondary;
          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 15, color: color),
                const SizedBox(height: 1),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: items.length > 4 ? 7.5 : 8.8,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                    color: color,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _MiniKpiCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final IconData icon;

  const _MiniKpiCard({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color),
              const Spacer(),
              Text(
                value,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _MockTileCard extends StatelessWidget {
  final Color cardBg;
  final Color accent;
  final IconData icon;
  final String title;
  final String subtitle;
  final String trailing;

  const _MockTileCard({
    required this.cardBg,
    required this.accent,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: accent),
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
                      fontSize: 10, fontWeight: FontWeight.bold),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 8.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              trailing,
              style: TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.bold,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DialogOverlay extends StatelessWidget {
  final bool isDark;
  final String title;
  final Color accent;
  final Widget child;

  const _DialogOverlay({
    required this.isDark,
    required this.title,
    required this.accent,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.45),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
          boxShadow: const [
            BoxShadow(color: Colors.black26, blurRadius: 16),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.article_outlined, size: 15, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                        fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class _MockFieldBox extends StatelessWidget {
  final String label;
  final String value;

  const _MockFieldBox({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 8,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
