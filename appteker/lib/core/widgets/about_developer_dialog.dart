import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:aheeapp/core/theme/app_colors.dart';

class DeveloperInfo {
  static const String name = 'سلمان الصباحي';
  static const String title =
      'مطور برمجيات متكامل (Full-Stack Developer) ومطور تطبيقات Flutter';
  static const String bio =
      'متخصص في تصميم وتطوير المواقع والأنظمة الإلكترونية وحلول الذكاء الاصطناعي والأتمتة، وتحويل الأفكار إلى منتجات رقمية مبتكرة تجمع بين الكفاءة وسهولة الاستخدام.';
  static const String phone = '774974712';
  static const String whatsappInternational = '967774974712';
  static const String email = 'salmanalsabahi775@gmail.com';
}

Future<void> shareMunazzamApp() async {
  const message =
      'أنصحك بتجربة تطبيق «مُنظّم» — منصة عربية ذكية لإدارة الوثائق والمواعيد، العيادة والمرضى، الصيدلية، وإدارة الوقت مع تنبيهات دقيقة وذكاء اصطناعي.\n\n'
      'تطوير: ${DeveloperInfo.name}\n'
      'للتواصل: ${DeveloperInfo.phone} | ${DeveloperInfo.email}';

  await SharePlus.instance.share(
    ShareParams(
      text: message,
      subject: 'مشاركة تطبيق مُنظّم',
    ),
  );
}

Future<void> _launchExternal(BuildContext context, Uri uri, String fallbackCopy) async {
  try {
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
  } catch (_) {}

  await Clipboard.setData(ClipboardData(text: fallbackCopy));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم النسخ: $fallbackCopy')),
    );
  }
}

Future<void> showAppRatingDialog(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    builder: (_) => _AppRatingDialog(
      prefs: prefs,
      parentContext: context,
    ),
  );
}

class _AppRatingDialog extends StatefulWidget {
  final SharedPreferences prefs;
  final BuildContext parentContext;

  const _AppRatingDialog({
    required this.prefs,
    required this.parentContext,
  });

  @override
  State<_AppRatingDialog> createState() => _AppRatingDialogState();
}

class _AppRatingDialogState extends State<_AppRatingDialog> {
  static const _ratingLabels = <int, String>{
    1: 'يحتاج تحسين',
    2: 'مقبول',
    3: 'جيد',
    4: 'جيد جداً',
    5: 'ممتاز',
  };

  late int _selectedStars;
  late final TextEditingController _notesCtrl;

  @override
  void initState() {
    super.initState();
    _selectedStars = widget.prefs.getInt('app_user_rating') ?? 5;
    _notesCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      title: const Row(
        children: [
          Icon(Icons.star_rounded, color: AppColors.statusWarning, size: 26),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'تقييم التطبيق والمطور',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'رأيك يهمني لتطوير «مُنظّم» وتقديم أفضل تجربة لك:',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 2,
              children: List.generate(5, (index) {
                final starValue = index + 1;
                final active = starValue <= _selectedStars;
                return IconButton(
                  onPressed: () => setState(() => _selectedStars = starValue),
                  icon: Icon(
                    active ? Icons.star_rounded : Icons.star_border_rounded,
                    color: active ? Colors.amber : Colors.grey,
                    size: 32,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  constraints: const BoxConstraints(),
                );
              }),
            ),
            const SizedBox(height: 6),
            Text(
              _ratingLabels[_selectedStars] ?? '',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'ملاحظاتك أو اقتراحك للمطور (اختياري)',
                hintText: 'اكتب تقييمك أو ميزة تتمنى إضافتها...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final notes = _notesCtrl.text.trim();
                    final stars = _selectedStars;
                    await widget.prefs.setInt('app_user_rating', stars);
                    final msg =
                        'تقييم تطبيق مُنظّم: $stars/5 نجوم (${_ratingLabels[stars] ?? ''})\n'
                        '${notes.isNotEmpty ? 'الملاحظات: $notes' : ''}';
                    if (!context.mounted) return;
                    FocusScope.of(context).unfocus();
                    Navigator.pop(context);
                    if (!widget.parentContext.mounted) return;
                    await _launchExternal(
                      widget.parentContext,
                      Uri.parse(
                        'https://wa.me/${DeveloperInfo.whatsappInternational}?text=${Uri.encodeComponent(msg)}',
                      ),
                      DeveloperInfo.phone,
                    );
                  },
                  icon: const Icon(Icons.wechat, color: Colors.green, size: 18),
                  label: const Text('إرسال واتساب'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final notes = _notesCtrl.text.trim();
                    final stars = _selectedStars;
                    await widget.prefs.setInt('app_user_rating', stars);
                    final subject = Uri.encodeComponent(
                      'تقييم تطبيق مُنظّم ($stars/5)',
                    );
                    final body = Uri.encodeComponent(
                      'التقييم: $stars/5 (${_ratingLabels[stars] ?? ''})\n'
                      '${notes.isNotEmpty ? 'الملاحظات: $notes' : ''}',
                    );
                    if (!context.mounted) return;
                    FocusScope.of(context).unfocus();
                    Navigator.pop(context);
                    if (!widget.parentContext.mounted) return;
                    await _launchExternal(
                      widget.parentContext,
                      Uri.parse(
                        'mailto:${DeveloperInfo.email}?subject=$subject&body=$body',
                      ),
                      DeveloperInfo.email,
                    );
                  },
                  icon: const Icon(Icons.email_outlined, size: 18),
                  label: const Text('إرسال بريد'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton(
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    Navigator.pop(context);
                  },
                  child: const Text('إلغاء'),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: () async {
                    final stars = _selectedStars;
                    await widget.prefs.setInt('app_user_rating', stars);
                    if (!context.mounted) return;
                    FocusScope.of(context).unfocus();
                    Navigator.pop(context);
                    if (widget.parentContext.mounted) {
                      ScaffoldMessenger.of(widget.parentContext).showSnackBar(
                        SnackBar(
                          content: Text(
                            'شكراً لتقييمك ($stars/5) — تقديرك يدعمنا لتطوير التطبيق!',
                          ),
                          backgroundColor: AppColors.statusActive,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('حفظ التقييم'),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

Future<void> showPrivacyAndAboutDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: const Row(
        children: [
          Icon(Icons.verified_user_outlined, color: AppColors.primary),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'عن التطبيق والمطور والخصوصية',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'مُنظّم — منصة متكاملة للوثائق والعيادة والصيدلي وإدارة الوقت.',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
            ),
            const SizedBox(height: 10),
            const Text(
              '• خصوصية البيانات: جميع بياناتك وسجلات المرضى والوثائق والأدوية تُحفظ محلياً في قاعدة بيانات SQLite على جهازك ولا تُرفع لأي خادم خارجي بدون اختيارك.',
              style: TextStyle(fontSize: 12.5, height: 1.5),
            ),
            const SizedBox(height: 6),
            const Text(
              '• النسخ الاحتياطي السحابي: عند تفعيل Google Drive اختيارياً يتم حفظ نسخة خاصة بك فقط داخل مساحة تطبيقك في Drive.',
              style: TextStyle(fontSize: 12.5, height: 1.5),
            ),
            const SizedBox(height: 6),
            const Text(
              '• الأذونات المستخدمة: الإشعارات والمنبهات الدقيقة لتنبيهات الدواء والوثائق، والبصمة لقفل التطبيق عند تفعيلها، والتقويم عند طلب المزامنة.',
              style: TextStyle(fontSize: 12.5, height: 1.5),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.22),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: AppColors.primary,
                        child: Icon(
                          Icons.code_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'عن المطور: ${DeveloperInfo.name}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              DeveloperInfo.title,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    DeveloperInfo.bio,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(
                          Icons.phone_outlined,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        label: const Text(
                          DeveloperInfo.phone,
                          style: TextStyle(fontSize: 12),
                        ),
                        onPressed: () => _launchExternal(
                          ctx,
                          Uri.parse('tel:${DeveloperInfo.phone}'),
                          DeveloperInfo.phone,
                        ),
                      ),
                      ActionChip(
                        avatar: const Icon(
                          Icons.wechat,
                          size: 16,
                          color: Colors.green,
                        ),
                        label: const Text(
                          'واتساب',
                          style: TextStyle(fontSize: 12),
                        ),
                        onPressed: () => _launchExternal(
                          ctx,
                          Uri.parse(
                            'https://wa.me/${DeveloperInfo.whatsappInternational}',
                          ),
                          DeveloperInfo.phone,
                        ),
                      ),
                      ActionChip(
                        avatar: const Icon(
                          Icons.email_outlined,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        label: const Text(
                          DeveloperInfo.email,
                          style: TextStyle(fontSize: 11.5),
                        ),
                        onPressed: () => _launchExternal(
                          ctx,
                          Uri.parse('mailto:${DeveloperInfo.email}'),
                          DeveloperInfo.email,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: shareMunazzamApp,
                    icon: const Icon(Icons.share_outlined, size: 17),
                    label: const Text(
                      'مشاركة التطبيق',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      showAppRatingDialog(context);
                    },
                    icon: const Icon(
                      Icons.star_rate_rounded,
                      size: 18,
                      color: Colors.amber,
                    ),
                    label: const Text(
                      'تقييم التطبيق',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('إغلاق'),
        ),
      ],
    ),
  );
}
