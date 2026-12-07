class NotificationSoundItem {
  final String id;
  final String title;
  final String description;

  const NotificationSoundItem({
    required this.id,
    required this.title,
    required this.description,
  });

  String get assetPath => 'assets/sounds/$id.wav';
}

class AppNotificationSounds {
  static const String defaultSoundId = 'tone_01';

  static const List<NotificationSoundItem> sounds = [
    NotificationSoundItem(
      id: 'tone_01',
      title: 'جرس العيادة الهادئ',
      description: 'نغمة جرس ناعمة ومريحة للأذن',
    ),
    NotificationSoundItem(
      id: 'tone_02',
      title: 'رنين نقي متوازن',
      description: 'صوت جرس طبي بنغمات نقية',
    ),
    NotificationSoundItem(
      id: 'tone_03',
      title: 'نبض رقمي طبي',
      description: 'نغمة نبض رقمية مزدوجة وسريعة',
    ),
    NotificationSoundItem(
      id: 'tone_04',
      title: 'صدى بلوري ناعم',
      description: 'رنين كريستالي بلوري مشرق',
    ),
    NotificationSoundItem(
      id: 'tone_05',
      title: 'قيثارة هادئة',
      description: 'تتابع أوتار قيثارة لطيفة ومتناسقة',
    ),
    NotificationSoundItem(
      id: 'tone_06',
      title: 'ماريمبا دافئة',
      description: 'نغمة خشبية رنانة دافئة',
    ),
    NotificationSoundItem(
      id: 'tone_07',
      title: 'رنين إلكتروني أنيق',
      description: 'نغمة عصرية منزلقة وخاطفة',
    ),
    NotificationSoundItem(
      id: 'tone_08',
      title: 'رادار الفحص الطبي',
      description: 'نبضتان متناسقتان كأجهزة المراقبة',
    ),
    NotificationSoundItem(
      id: 'tone_09',
      title: 'نغمات صاعدة ثلاثية',
      description: 'ثلاث نغمات متدرجة صاعدة ومميزة',
    ),
    NotificationSoundItem(
      id: 'tone_10',
      title: 'تنبيه عاجل قوي',
      description: 'نغمة قوية تخترق الصامت وتلفت الانتباه',
    ),
    NotificationSoundItem(
      id: 'tone_11',
      title: 'رنين هادئ وعميق',
      description: 'رنين عميق ومريح للأعصاب',
    ),
    NotificationSoundItem(
      id: 'tone_12',
      title: 'منبه كلاسيكي رنان',
      description: 'رنين جرس مزدوج وواضح في أي مكان',
    ),
  ];

  static NotificationSoundItem getById(String id) {
    return sounds.firstWhere(
      (s) => s.id == id,
      orElse: () => sounds.first,
    );
  }
}

