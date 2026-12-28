import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/widgets/interactive_workspace_walkthrough.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';

const String onboardingTourSeenPrefKey = 'onboarding_tour_seen_v1';

Future<void> showWelcomeTourIfNeeded(BuildContext context) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(onboardingTourSeenPrefKey) == true) return;
    await prefs.setBool(onboardingTourSeenPrefKey, true);
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const WelcomeTourScreen(),
      ),
    );
  } catch (_) {}
}

Future<void> openWelcomeTour(BuildContext context) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const WelcomeTourScreen(fromUserGuide: true),
    ),
  );
}

Future<void> openAppUserGuide(
  BuildContext context, {
  AppWorkspace? initialWorkspace,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => AppUserGuideScreen(initialWorkspace: initialWorkspace),
    ),
  );
}

class _TourSlide {
  final String badge;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final List<String> highlights;

  const _TourSlide({
    required this.badge,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.highlights,
  });
}

class _GuideStep {
  final int number;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<String> steps;
  final String tip;

  const _GuideStep({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.steps,
    required this.tip,
  });
}

const List<_TourSlide> _welcomeSlides = [
  _TourSlide(
    badge: '1 من 5 · البداية',
    title: 'مرحباً بك في «مُنظّم»',
    description:
        'منصة واحدة متكاملة تجمع بين إدارة الوثائق، العيادة والمرضى، الصيدلية، وتنظيم الوقت بأسلوب عربي سهل وواضح.',
    icon: Icons.grid_view_rounded,
    color: AppColors.primary,
    highlights: [
      'بدّل بين المساحات الأربع من الشريط العلوي',
      'أظهر أو أخفِ المساحات التي تناسب عملك فقط',
      'بياناتك محفوظة محلياً بأمان وخصوصية تامة',
    ],
  ),
  _TourSlide(
    badge: '2 من 5 · وثائقي والذكاء الاصطناعي',
    title: 'وثائقك وتنبيهاتك بذكاء',
    description:
        'لا تملأ البيانات يدوياً! صوّر الوثيقة أو اكتب جملة واحدة ليقوم الذكاء الاصطناعي بتعبئة الموعد وخطوات التجديد تلقائياً.',
    icon: Icons.auto_awesome_rounded,
    color: Color(0xFF0F766E),
    highlights: [
      'مسح صورة الوثيقة أو الروشتة وحفظها محلياً',
      'فهم جملة سريعة مثل: «ذكرني بحبة الضغط يومياً 8 مساءً»',
      'دعم التاريخ الهجري والميلادي وتقويم الجهاز',
    ],
  ),
  _TourSlide(
    badge: '3 من 5 · العيادة والصيدلي',
    title: 'متابعة المرضى وربط الوصفات',
    description:
        'أدر خطط العلاج ومخزون الأدوية، واحصل على ملخص ذكي لحالة المريض مع رسالة متابعة جاهزة عبر واتساب.',
    icon: Icons.medical_services_outlined,
    color: Color(0xFF7C3AED),
    highlights: [
      'ملخص طبي ذكي للمريض + رسالة واتساب جاهزة بضغطة زر',
      'تنبيهات نقص المخزون وانتهاء صلاحية الأدوية',
      'مشاركة الوصفة واستيرادها في «وثائقي» كمنبّه يومي تلقائي',
    ],
  ),
  _TourSlide(
    badge: '4 من 5 · إدارة الوقت',
    title: 'ركّز وأنجز مهامك اليومية',
    description:
        'خطّط ليومك عبر قائمة مهام مرتبة حسب الأولوية مع مؤقّت تركيز (بومودورو) يتتبّع ساعات إنجازك.',
    icon: Icons.timer_outlined,
    color: Color(0xFFD97706),
    highlights: [
      'إضافة المهام وتحديد الأولوية وحالة الإنجاز',
      'جلسات تركيز واستراحة محسوبة يومياً',
      'إحصائيات واضحة لعدد الجلسات والدقائق المنجزة',
    ],
  ),
  _TourSlide(
    badge: '5 من 5 · الأمان والنسخ الاحتياطي',
    title: 'منبّهات دقيقة ونسخة احتياطية شاملة',
    description:
        'احمِ بيانات كل المساحات عبر النسخ الاحتياطي على Google Drive أو ملف خارجي، وتأكد من عمل المنبهات بدون قيود البطارية.',
    icon: Icons.verified_user_outlined,
    color: Color(0xFF059669),
    highlights: [
      'نسخة شاملة تحفظ العيادة والوثائق والصيدلية والمهام',
      'قفل التطبيق بالرمز السري أو البصمة',
      'فحص قيود البطارية لأندرويد من الإعدادات',
    ],
  ),
];

const List<_GuideStep> _guideSteps = [
  _GuideStep(
    number: 1,
    title: 'التنقل بين المساحات وتخصيص الواجهة',
    subtitle: 'وثائقي · العيادة · الصيدلي · التاجر · إدارة الوقت',
    icon: Icons.tune_rounded,
    color: AppColors.primary,
    steps: [
      'اضغط على اسم المساحة أعلى اليمين للتنقل السريع بين المساحات المفعّلة.',
      'اختر «تخصيص المساحات» لإظهار الأنظمة التي تستخدمها فقط وإخفاء الباقي.',
      'من قائمة حسابك أعلى اليسار تصل فوراً للدليل، قفل التطبيق، أو النسخ الاحتياطي.',
    ],
    tip: 'يمكنك تشغيل مساحة «وثائقي» فقط للاستخدام الشخصي، أو تفعيل جميع المساحات للعمل.',
  ),
  _GuideStep(
    number: 2,
    title: 'إضافة وثيقة أو تذكير ذكي في «وثائقي»',
    subtitle: 'مسح الصور · جملة سريعة AI · هجري وميلادي · مرفقات',
    icon: Icons.folder_special_outlined,
    color: Color(0xFF0F766E),
    steps: [
      'افتح «وثائقي» واضغط «وثيقة جديدة» لإضافة جواز، هوية، فاتورة، أو موعد علاج.',
      'استخدم زر «مسح صورة» لقراءة الوثيقة بالذكاء الاصطناعي وإرفاقها محلياً، أو اكتب جملة تذكير واضغط «تحويل».',
      'حدّد التاريخ (هجري أو ميلادي) ووقت التذكير بالساعة ثم احفظ لإضافتها لجدول المنبهات.',
    ],
    tip: 'يمكنك فتح صفحة أي وثيقة لتكبير الصورة المرفقة أو إضافة خطوات التجديد ومزامنتها مع تقويم الجهاز.',
  ),
  _GuideStep(
    number: 3,
    title: 'متابعة المرضى والملخص الذكي في «العيادة»',
    subtitle: 'المرضى · خطط العلاج · ملخص AI · تجديد الجرعات',
    icon: Icons.local_hospital_outlined,
    color: AppColors.primary,
    steps: [
      'من تبويب «المرضى» أضف ملف المريض ثم أنشئ له خطة علاجية وأضف الأدوية والجرعات.',
      'في صفحة «تفاصيل المريض» اضغط «ملخص الحالة ورسالة المتابعة (AI)» للحصول على ملخص فوري ورسالة واتساب جاهزة.',
      'تابع تنبيهات قرب انتهاء العلاج من الرئيسية واستخدم زر الصرف أو التجديد لتحديث المدة بضغطة زر.',
    ],
    tip: 'ميزة الملخص الذكي ترسل البيانات الطبية دون رقم الهاتف أو الاسم الكامل للحفاظ على خصوصية المريض.',
  ),
  _GuideStep(
    number: 4,
    title: 'إدارة الصيدلية وربط الوصفات مع «وثائقي»',
    subtitle: 'المخزون · الصلاحية · الصرف · استيراد وصفة بضغطة زر',
    icon: Icons.local_pharmacy_outlined,
    color: Color(0xFF7C3AED),
    steps: [
      'سجّل الأدوية في «المخزون» مع الكمية وتاريخ الصلاحية ليظهر لك تنبيه تلقائي عند النقص أو قرب الانتهاء.',
      'عند صرف دواء من «الصيدلي» أو مشاركته من «العيادة» عبر واتساب، يُرفق رمز وصفة جاهز داخل الرسالة.',
      'في جهاز المريض، عند نسخ الرسالة والضغط على «استيراد وصفة» في شاشة الوثائق يتحول الدواء فوراً إلى منبّه يومي.',
    ],
    tip: 'هذه الحلقة تربط العيادة والصيدلي بالمريض دون الحاجة لأي حساب سحابي مشترك.',
  ),
  _GuideStep(
    number: 5,
    title: 'تنظيم المهام ومؤقت التركيز (إدارة الوقت)',
    subtitle: 'المهام اليومية · مؤقت بومودورو · إحصائيات الإنجاز',
    icon: Icons.timer_outlined,
    color: Color(0xFFD97706),
    steps: [
      'انتقل لمساحة «إدارة الوقت» وأضف مهامك اليومية مع تحديد الأولوية.',
      'اختر مدة التركيز واضغط بدء لتشغيل مؤقّت الجلسة ومتابعة فترات الراحة.',
      'راقب عدد الجلسات المكتملة والدقائق المركّزة يومياً لتحفيز استمراريتك.',
    ],
    tip: 'يتم حفظ مهامك وإحصائياتك مع حسابك وتشملها النسخة الاحتياطية تلقائياً.',
  ),
  _GuideStep(
    number: 6,
    title: 'التاجر والمبيعات والمحاسبة السريعة',
    subtitle: 'الفواتير · المخزون · دفتر الديون لنا/علينا · صافي الأرباح',
    icon: Icons.storefront_rounded,
    color: Color(0xFFD97706),
    steps: [
      'أضف بضاعتك في تبويب «المخزون» مع سعر التكلفة والبيع وسعر الجملة وحد التنبيه.',
      'من تبويب «البيع والفواتير» أنشئ فواتير بيع أو شراء (نقدي أو آجل) ليُخصم المخزون ويُحدّث دين العميل أو المورد تلقائياً.',
      'تابع تبويب «الديون» وسجّل الدفعات أو أرسل كشف حساب عبر واتساب، وراجع صافي ربح الشهر بعد المصاريف في «التقارير».',
    ],
    tip: 'التنبيهات المحلية وملخص اليوم يذكّرانك بمواعيد سداد الديون والأصناف التي قاربت على النفاد.',
  ),
  _GuideStep(
    number: 7,
    title: 'النسخ الاحتياطي الشامل وضمان وصول التنبيهات',
    subtitle: 'Google Drive · ملف JSON · قيود البطارية · القفل بالبصمة',
    icon: Icons.backup_outlined,
    color: Color(0xFF059669),
    steps: [
      'من «الإعدادات ← النسخ الاحتياطي» يمكنك رفع نسخة شاملة على Google Drive أو تصدير ملف لجميع مساحاتك.',
      'تحقق من بطاقة «فحص قيود البطارية للتنبيهات» في الإعدادات واسمح للتطبيق بالعمل بدون قيود بطارية لضمان رنين المنبهات في وقتها.',
      'فعّل قفل التطبيق بالبصمة والرمز السري لحماية السجلات والوثائق الحساسة.',
    ],
    tip: 'التطبيق يحتفظ أيضاً بآخر 5 نسخ احتياطية تلقائية محلياً داخل الجهاز للطوارئ.',
  ),
];

class WelcomeTourScreen extends StatefulWidget {
  final bool fromUserGuide;

  const WelcomeTourScreen({
    super.key,
    this.fromUserGuide = false,
  });

  @override
  State<WelcomeTourScreen> createState() => _WelcomeTourScreenState();
}

class _WelcomeTourScreenState extends State<WelcomeTourScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishTour() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(onboardingTourSeenPrefKey, true);
    } catch (_) {}
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final slide = _welcomeSlides[_currentIndex];
    final isLast = _currentIndex == _welcomeSlides.length - 1;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('جولة ترحيبية سريعة'),
        actions: [
          TextButton(
            onPressed: _finishTour,
            child: Text(isLast ? 'إغلاق' : 'تخطي'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _welcomeSlides.length,
                onPageChanged: (index) => setState(() => _currentIndex = index),
                itemBuilder: (context, index) {
                  final item = _welcomeSlides[index];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        Center(
                          child: Container(
                            width: 112,
                            height: 112,
                            decoration: BoxDecoration(
                              color: item.color.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: item.color.withValues(alpha: 0.28),
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              item.icon,
                              size: 54,
                              color: item.color,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: item.color.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              item.badge,
                              style: TextStyle(
                                color: item.color,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          item.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          item.description,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.55,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.grey.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: item.highlights
                                .map(
                                  (point) => Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 5,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          Icons.check_circle_rounded,
                                          size: 18,
                                          color: item.color,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            point,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              height: 1.4,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_welcomeSlides.length, (i) {
                      final active = i == _currentIndex;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active
                              ? slide.color
                              : Colors.grey.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (_currentIndex > 0)
                        OutlinedButton(
                          onPressed: () {
                            _pageController.previousPage(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOut,
                            );
                          },
                          child: const Text('السابق'),
                        )
                      else if (!widget.fromUserGuide)
                        TextButton.icon(
                          onPressed: () async {
                            await _finishTour();
                            if (context.mounted) {
                              await openAppUserGuide(context);
                            }
                          },
                          icon: const Icon(Icons.menu_book_outlined, size: 17),
                          label: const Text('الدليل الكامل'),
                        ),
                      const Spacer(),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: slide.color,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 12,
                          ),
                        ),
                        onPressed: () {
                          if (isLast) {
                            _finishTour();
                          } else {
                            _pageController.nextPage(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOut,
                            );
                          }
                        },
                        icon: Icon(
                          isLast
                              ? Icons.rocket_launch_rounded
                              : Icons.arrow_forward_rounded,
                          size: 18,
                        ),
                        label: Text(isLast ? 'ابدأ الاستخدام' : 'التالي'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppUserGuideScreen extends StatefulWidget {
  final AppWorkspace? initialWorkspace;

  const AppUserGuideScreen({super.key, this.initialWorkspace});

  @override
  State<AppUserGuideScreen> createState() => _AppUserGuideScreenState();
}

class _AppUserGuideScreenState extends State<AppUserGuideScreen> {
  int? _expandedStep = 1;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'كيف تستخدم التطبيق؟',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: Tooltip(
              message: 'إعادة عرض الجولة الترحيبية',
              child: TextButton.icon(
                onPressed: () => openWelcomeTour(context),
                icon: const Icon(Icons.replay_rounded, size: 17),
                label: const Text(
                  'الجولة الترحيبية',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.12),
                  AppColors.secondary.withValues(alpha: 0.08),
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      color: AppColors.primary,
                      size: 24,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'دليل استخدام تطبيق «مُنظّم» التفاعلي',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'شاهد العرض التفاعلي المتحرك لأي مساحة أو استعرض الخطوات المرقّمة أدناه. اضغط على أي بطاقة لفتح التفاصيل.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => openWelcomeTour(context),
                  icon: const Icon(Icons.slideshow_rounded, size: 18),
                  label: const Text('إعادة عرض الجولة الترحيبية'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          InteractiveWorkspaceWalkthrough(
            initialWorkspace: widget.initialWorkspace,
          ),
          const SizedBox(height: 16),
          ..._guideSteps.map((step) {
            final isExpanded = _expandedStep == step.number;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isExpanded
                      ? step.color.withValues(alpha: 0.45)
                      : Colors.grey.withValues(alpha: 0.22),
                ),
              ),
              child: Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  key: ValueKey('guide-step-${step.number}-$isExpanded'),
                  initiallyExpanded: isExpanded,
                  onExpansionChanged: (open) {
                    setState(() {
                      _expandedStep = open ? step.number : null;
                    });
                  },
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: step.color.withValues(alpha: 0.14),
                    child: Text(
                      '${step.number}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: step.color,
                      ),
                    ),
                  ),
                  title: Row(
                    children: [
                      Icon(step.icon, size: 18, color: step.color),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          step.title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(
                    step.subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  children: [
                    const Divider(height: 12),
                    ...step.steps.asMap().entries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: step.color.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '${entry.key + 1}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: step.color,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                entry.value,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: step.color.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lightbulb_outline_rounded,
                            size: 17,
                            color: step.color,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'نصيحة: ${step.tip}',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: step.color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
