import 'package:uuid/uuid.dart';

import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';

class WathaiqiCurrency {
  final String code;
  final String label;
  final String symbol;

  const WathaiqiCurrency({
    required this.code,
    required this.label,
    required this.symbol,
  });
}

const List<WathaiqiCurrency> wathaiqiCurrencies = [
  WathaiqiCurrency(code: 'SAR', label: 'ريال سعودي (SAR)', symbol: 'ر.س'),
  WathaiqiCurrency(code: 'YER', label: 'ريال يمني (YER)', symbol: 'ر.ي'),
  WathaiqiCurrency(code: 'AED', label: 'درهم إماراتي (AED)', symbol: 'د.إ'),
  WathaiqiCurrency(code: 'KWD', label: 'دينار كويتي (KWD)', symbol: 'د.ك'),
  WathaiqiCurrency(code: 'EGP', label: 'جنيه مصري (EGP)', symbol: 'ج.م'),
  WathaiqiCurrency(code: 'JOD', label: 'دينار أردني (JOD)', symbol: 'د.أ'),
  WathaiqiCurrency(code: 'USD', label: 'دولار أمريكي (USD)', symbol: '\$'),
];

WathaiqiCurrency getCurrencyByCode(String code) {
  return wathaiqiCurrencies.firstWhere(
    (c) => c.code == code,
    orElse: () => wathaiqiCurrencies.first,
  );
}

String formatWathaiqiCurrency(double amount, String currencyCode) {
  final curr = getCurrencyByCode(currencyCode);
  final rounded = amount.round();
  final formatted = rounded.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]},',
      );
  return '$formatted ${curr.symbol}';
}

class WathaiqiPreset {
  final String title;
  final WathaiqiCategory category;
  final String holder;
  final String issuer;
  final int reminderDays;
  final String reminderTime;
  final double estimatedCost;
  final double latePenalty;
  final String? renewalUrl;
  final WathaiqiRecurrence recurrence;
  final List<String> checklist;

  const WathaiqiPreset({
    required this.title,
    required this.category,
    required this.holder,
    required this.issuer,
    required this.reminderDays,
    this.reminderTime = 'settings',
    required this.estimatedCost,
    required this.latePenalty,
    this.renewalUrl,
    required this.recurrence,
    required this.checklist,
  });
}

const List<WathaiqiPreset> wathaiqiPresets = [
  WathaiqiPreset(
    title: 'جرعة علاج / دواء',
    category: WathaiqiCategory.health,
    holder: 'شخصي',
    issuer: 'الوصفة الطبية',
    reminderDays: 0,
    reminderTime: '08:00',
    estimatedCost: 0,
    latePenalty: 0,
    recurrence: WathaiqiRecurrence.daily,
    checklist: ['تناول الجرعة في وقتها المحدد', 'التأكد من توفر الدواء قبل نفاده'],
  ),
  WathaiqiPreset(
    title: 'موعد مراجعة طبية / مستشفى',
    category: WathaiqiCategory.health,
    holder: 'شخصي',
    issuer: 'المستشفى / العيادة',
    reminderDays: 2,
    reminderTime: '09:00',
    estimatedCost: 0,
    latePenalty: 0,
    recurrence: WathaiqiRecurrence.none,
    checklist: ['تجهيز التقارير والتحاليل السابقة', 'الحضور قبل الموعد بـ 15 دقيقة'],
  ),
  WathaiqiPreset(
    title: 'موعد شخصي أو مناسبة مهمة',
    category: WathaiqiCategory.appointment,
    holder: 'شخصي',
    issuer: 'عام',
    reminderDays: 3,
    reminderTime: '10:00',
    estimatedCost: 0,
    latePenalty: 0,
    recurrence: WathaiqiRecurrence.none,
    checklist: ['تأكيد الموعد والمكان'],
  ),
  WathaiqiPreset(
    title: 'الهوية الوطنية',
    category: WathaiqiCategory.identity,
    holder: 'شخصي',
    issuer: 'الأحوال المدنية',
    reminderDays: 60,
    estimatedCost: 0,
    latePenalty: 100,
    renewalUrl: 'https://www.absher.sa',
    recurrence: WathaiqiRecurrence.tenYears,
    checklist: ['تحديث الصورة الشخصية عبر أبشر', 'حجز موعد أو طلب التوصيل'],
  ),
  WathaiqiPreset(
    title: 'جواز السفر',
    category: WathaiqiCategory.identity,
    holder: 'شخصي',
    issuer: 'الجوازات',
    reminderDays: 180,
    estimatedCost: 600,
    latePenalty: 0,
    renewalUrl: 'https://www.absher.sa',
    recurrence: WathaiqiRecurrence.tenYears,
    checklist: ['سداد رسوم الجواز', 'التحقق من المخالفات', 'استلام الجواز الجديد'],
  ),
  WathaiqiPreset(
    title: 'تأمين السيارة',
    category: WathaiqiCategory.vehicle,
    holder: 'المركبة',
    issuer: 'شركة التأمين',
    reminderDays: 21,
    estimatedCost: 1150,
    latePenalty: 150,
    renewalUrl: 'https://www.tameeni.com',
    recurrence: WathaiqiRecurrence.yearly,
    checklist: ['مقارنة عروض الأسعار', 'إصدار الوثيقة وربطها بالمرور'],
  ),
  WathaiqiPreset(
    title: 'الفحص الدوري للسيارة',
    category: WathaiqiCategory.vehicle,
    holder: 'المركبة',
    issuer: 'سلامة المركبات',
    reminderDays: 21,
    estimatedCost: 115,
    latePenalty: 300,
    renewalUrl: 'https://vi.vsafety.sa',
    recurrence: WathaiqiRecurrence.yearly,
    checklist: ['حجز موعد الفحص', 'فحص الإطارات والأنوار', 'استلام ملصق الفحص'],
  ),
  WathaiqiPreset(
    title: 'رخصة القيادة',
    category: WathaiqiCategory.vehicle,
    holder: 'شخصي',
    issuer: 'المرور',
    reminderDays: 45,
    estimatedCost: 200,
    latePenalty: 100,
    renewalUrl: 'https://www.absher.sa',
    recurrence: WathaiqiRecurrence.fiveYears,
    checklist: ['إجراء الفحص الطبي', 'سداد الرسوم والتجديد'],
  ),
  WathaiqiPreset(
    title: 'عقد إيجار السكن',
    category: WathaiqiCategory.housing,
    holder: 'السكن',
    issuer: 'منصة إيجار',
    reminderDays: 45,
    estimatedCost: 12000,
    latePenalty: 500,
    renewalUrl: 'https://www.ejar.sa',
    recurrence: WathaiqiRecurrence.semiannual,
    checklist: ['مراجعة شروط التجديد', 'سداد الدفعة وتوثيق العقد'],
  ),
  WathaiqiPreset(
    title: 'فاتورة الإنترنت / الكهرباء',
    category: WathaiqiCategory.subscription,
    holder: 'السكن',
    issuer: 'مزود الخدمة',
    reminderDays: 5,
    estimatedCost: 288,
    latePenalty: 0,
    recurrence: WathaiqiRecurrence.monthly,
    checklist: ['مراجعة الفاتورة والسداد قبل انقطاع الخدمة'],
  ),
];

List<WathaiqiDocument> createSampleWathaiqiDocuments(String userId) {
  const uuid = Uuid();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  return [
    WathaiqiDocument(
      id: uuid.v4(),
      userId: userId,
      title: 'الفحص الدوري للسيارة',
      category: WathaiqiCategory.vehicle,
      holder: 'المركبة',
      documentNumber: 'VSI-882419',
      issuer: 'سلامة المركبات',
      expiryDate: today.subtract(const Duration(days: 3)),
      reminderDays: 21,
      estimatedCost: 115,
      latePenalty: 300,
      renewalUrl: 'https://vi.vsafety.sa',
      recurrence: WathaiqiRecurrence.yearly,
      notes: 'تأكد من فحص الإطارات والأنوار قبل الموعد لتجنب إعادة الفحص.',
      checklist: const [
        WathaiqiChecklistItem(id: 'c1', label: 'حجز موعد في محطة الفحص', done: true),
        WathaiqiChecklistItem(id: 'c2', label: 'فحص الإطارات والأنوار والمساحات', done: false),
        WathaiqiChecklistItem(id: 'c3', label: 'إتمام الفحص واستلام الملصق', done: false),
      ],
      createdAt: today,
      updatedAt: today,
    ),
    WathaiqiDocument(
      id: uuid.v4(),
      userId: userId,
      title: 'تأمين السيارة (ضد الغير)',
      category: WathaiqiCategory.vehicle,
      holder: 'المركبة',
      documentNumber: 'INS-2025-4410',
      issuer: 'التعاونية للتأمين',
      expiryDate: today.add(const Duration(days: 8)),
      reminderDays: 25,
      estimatedCost: 1150,
      latePenalty: 150,
      renewalUrl: 'https://www.tameeni.com',
      recurrence: WathaiqiRecurrence.yearly,
      notes: 'تغطية مع خصم عدم وجود مطالبات 20%.',
      checklist: const [
        WathaiqiChecklistItem(id: 'c4', label: 'مقارنة 3 عروض تأمين', done: true),
        WathaiqiChecklistItem(id: 'c5', label: 'التحقق من ربط الوثيقة في المرور', done: false),
      ],
      createdAt: today,
      updatedAt: today,
    ),
    WathaiqiDocument(
      id: uuid.v4(),
      userId: userId,
      title: 'دفعة عقد الإيجار (نصف سنوي)',
      category: WathaiqiCategory.housing,
      holder: 'السكن',
      documentNumber: 'EJ-9041128',
      issuer: 'منصة إيجار',
      expiryDate: today.add(const Duration(days: 26)),
      reminderDays: 45,
      estimatedCost: 12000,
      latePenalty: 500,
      renewalUrl: 'https://www.ejar.sa',
      recurrence: WathaiqiRecurrence.semiannual,
      notes: 'السداد عبر فاتورة سداد في منصة إيجار قبل تاريخ الاستحقاق.',
      checklist: const [
        WathaiqiChecklistItem(id: 'c6', label: 'تأكيد توفر المبلغ في حساب الالتزامات', done: true),
        WathaiqiChecklistItem(id: 'c7', label: 'سداد الفاتورة وحفظ الإيصال', done: false),
      ],
      createdAt: today,
      updatedAt: today,
    ),
    WathaiqiDocument(
      id: uuid.v4(),
      userId: userId,
      title: 'جواز السفر',
      category: WathaiqiCategory.identity,
      holder: 'شخصي',
      documentNumber: 'P49201831',
      issuer: 'الجوازات',
      expiryDate: today.add(const Duration(days: 135)),
      reminderDays: 180,
      estimatedCost: 600,
      latePenalty: 0,
      renewalUrl: 'https://www.absher.sa',
      recurrence: WathaiqiRecurrence.tenYears,
      notes: 'أغلب الدول تشترط صلاحية لا تقل عن 6 أشهر قبل السفر.',
      checklist: const [
        WathaiqiChecklistItem(id: 'c8', label: 'سداد رسوم التجديد لـ 10 سنوات', done: false),
        WathaiqiChecklistItem(id: 'c9', label: 'تقديم الطلب عبر أبشر وتحديد عنوان التوصيل', done: false),
      ],
      createdAt: today,
      updatedAt: today,
    ),
    WathaiqiDocument(
      id: uuid.v4(),
      userId: userId,
      title: 'اشتراك الألياف البصرية المنزلي',
      category: WathaiqiCategory.subscription,
      holder: 'السكن',
      documentNumber: 'FTTH-33910',
      issuer: 'مزود الاتصالات',
      expiryDate: today.add(const Duration(days: 12)),
      reminderDays: 7,
      estimatedCost: 288,
      latePenalty: 0,
      recurrence: WathaiqiRecurrence.monthly,
      createdAt: today,
      updatedAt: today,
    ),
    WathaiqiDocument(
      id: uuid.v4(),
      userId: userId,
      title: 'الهوية الوطنية',
      category: WathaiqiCategory.identity,
      holder: 'شخصي',
      documentNumber: '1084920144',
      issuer: 'الأحوال المدنية',
      expiryDate: today.add(const Duration(days: 245)),
      reminderDays: 60,
      estimatedCost: 0,
      latePenalty: 100,
      renewalUrl: 'https://www.absher.sa',
      recurrence: WathaiqiRecurrence.tenYears,
      createdAt: today,
      updatedAt: today,
    ),
    WathaiqiDocument(
      id: uuid.v4(),
      userId: userId,
      title: 'رخصة القيادة الخاصة',
      category: WathaiqiCategory.vehicle,
      holder: 'شخصي',
      documentNumber: 'DL-772819',
      issuer: 'المرور',
      expiryDate: today.add(const Duration(days: 195)),
      reminderDays: 45,
      estimatedCost: 200,
      latePenalty: 100,
      renewalUrl: 'https://www.absher.sa',
      recurrence: WathaiqiRecurrence.fiveYears,
      checklist: const [
        WathaiqiChecklistItem(id: 'c10', label: 'فحص النظر الطبي', done: false),
        WathaiqiChecklistItem(id: 'c11', label: 'سداد رسوم التجديد', done: false),
      ],
      createdAt: today,
      updatedAt: today,
    ),
  ];
}

const List<String> arabicMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

List<MonthlyForecastBucket> buildWathaiqiForecast(
  List<WathaiqiDocument> documents, {
  int monthsCount = 12,
}) {
  final now = DateTime.now();
  final startMonth = DateTime(now.year, now.month, 1);
  final endMonth = DateTime(now.year, now.month + monthsCount, 0);

  final buckets = <String, List<MonthlyForecastItem>>{};
  final orderedKeys = <String>[];
  final meta = <String, (int, int)>{};

  for (int i = 0; i < monthsCount; i++) {
    final d = DateTime(now.year, now.month + i, 1);
    final key = '${d.year}-${d.month}';
    orderedKeys.add(key);
    buckets[key] = [];
    meta[key] = (d.year, d.month);
  }

  for (final doc in documents) {
    DateTime cursor = DateTime(
      doc.expiryDate.year,
      doc.expiryDate.month,
      doc.expiryDate.day,
    );

    if (cursor.isBefore(startMonth)) {
      buckets[orderedKeys.first]!.add(
        MonthlyForecastItem(
          docId: doc.id,
          title: doc.title,
          holder: doc.holder,
          category: doc.category,
          dueDate: cursor,
          cost: doc.estimatedCost,
        ),
      );
      if (doc.recurrence == WathaiqiRecurrence.none) continue;

      int safety = 0;
      while (cursor.isBefore(startMonth) && safety < 24) {
        cursor = doc.recurrence.addToDate(cursor);
        safety++;
      }
    }

    int iterations = 0;
    while (!cursor.isAfter(endMonth) && iterations < 14) {
      if (!cursor.isBefore(startMonth)) {
        final key = '${cursor.year}-${cursor.month}';
        buckets[key]?.add(
          MonthlyForecastItem(
            docId: doc.id,
            title: doc.title,
            holder: doc.holder,
            category: doc.category,
            dueDate: cursor,
            cost: doc.estimatedCost,
          ),
        );
      }
      if (doc.recurrence == WathaiqiRecurrence.none ||
          ((doc.recurrence == WathaiqiRecurrence.daily ||
                  doc.recurrence == WathaiqiRecurrence.weekly) &&
              doc.estimatedCost <= 0)) {
        break;
      }
      cursor = doc.recurrence.addToDate(cursor);
      iterations++;
    }
  }

  return orderedKeys.map((key) {
    final (y, m) = meta[key]!;
    final monthName = arabicMonths[m - 1];
    return MonthlyForecastBucket(
      year: y,
      month: m,
      shortLabel: monthName,
      fullLabel: '$monthName $y',
      items: buckets[key] ?? const [],
    );
  }).toList();
}
