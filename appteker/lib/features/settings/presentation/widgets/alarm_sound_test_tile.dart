import 'package:flutter/material.dart';

import 'package:aheeapp/core/services/local_notification_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';

class AlarmSoundTestTile extends StatefulWidget {
  final String soundId;
  final Color accentColor;
  final bool enabled;

  const AlarmSoundTestTile({
    super.key,
    required this.soundId,
    this.accentColor = AppColors.primary,
    this.enabled = true,
  });

  @override
  State<AlarmSoundTestTile> createState() => _AlarmSoundTestTileState();
}

class _AlarmSoundTestTileState extends State<AlarmSoundTestTile> {
  bool _scheduling = false;

  Future<void> _runTest() async {
    if (_scheduling || !widget.enabled) return;
    setState(() => _scheduling = true);
    try {
      final volumeInfo = await LocalNotificationService.getAlarmVolumeInfo();
      final alarmVolume = volumeInfo?['alarmVolume'];
      final ringerMode = volumeInfo?['ringerMode'];

      if (alarmVolume != null && alarmVolume <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'صوت المنبّه في هاتفك مضبوط على الصفر (صامت تماماً) — ارفع «مستوى صوت المنبّه» في إعدادات الصوت أولاً.',
              ),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 4),
            ),
          );
        }
        return;
      }

      await LocalNotificationService.scheduleTestNotificationIn5Seconds(
        sound: widget.soundId,
      );

      if (mounted) {
        final modeLabel = switch (ringerMode) {
          0 => 'الهاتف الآن في وضع الصامت',
          1 => 'الهاتف الآن في وضع الهزاز',
          _ => 'يمكنك وضع الهاتف على الهزاز أو قفل الشاشة الآن',
        };
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'سيصل التنبيه ويرن بصوت المنبّه بعد 5 ثوانٍ ($modeLabel)',
            ),
            backgroundColor: widget.accentColor,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _scheduling = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: widget.accentColor.withValues(alpha: 0.08),
        border: Border.all(
          color: widget.accentColor.withValues(alpha: 0.28),
        ),
      ),
      child: ListTile(
        enabled: widget.enabled && !_scheduling,
        leading: Icon(
          Icons.alarm_on_rounded,
          color: widget.enabled ? widget.accentColor : Colors.grey,
        ),
        title: const Text(
          'اختبار صوت المنبّه بعد 5 ثوانٍ',
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
        ),
        subtitle: const Text(
          'اضغط ثم ضع الهاتف على الهزاز أو أغلق الشاشة للتأكد من الرنين',
          style: TextStyle(fontSize: 11.5),
        ),
        trailing: _scheduling
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                Icons.play_arrow_rounded,
                color: widget.enabled ? widget.accentColor : Colors.grey,
              ),
        onTap: _runTest,
      ),
    );
  }
}
