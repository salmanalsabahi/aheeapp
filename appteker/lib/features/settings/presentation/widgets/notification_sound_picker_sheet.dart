import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/notification_sounds.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../providers/settings_provider.dart';

class NotificationSoundPickerSheet extends ConsumerStatefulWidget {
  final String currentSoundId;
  final ValueChanged<String>? onSoundSelected;
  final Color accentColor;

  const NotificationSoundPickerSheet({
    super.key,
    required this.currentSoundId,
    this.onSoundSelected,
    this.accentColor = AppColors.primary,
  });

  static Future<void> show(
    BuildContext context,
    String currentSoundId, {
    ValueChanged<String>? onSoundSelected,
    Color accentColor = AppColors.primary,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => NotificationSoundPickerSheet(
        currentSoundId: currentSoundId,
        onSoundSelected: onSoundSelected,
        accentColor: accentColor,
      ),
    );
  }

  @override
  ConsumerState<NotificationSoundPickerSheet> createState() =>
      _NotificationSoundPickerSheetState();
}

class _NotificationSoundPickerSheetState
    extends ConsumerState<NotificationSoundPickerSheet> {
  late String _selectedSoundId;
  AudioPlayer? _player;
  String? _currentlyPlayingId;

  @override
  void initState() {
    super.initState();
    _selectedSoundId = widget.currentSoundId;
    _initPlayer();
  }

  void _initPlayer() {
    _player = AudioPlayer();
    _player?.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: true,
          stayAwake: true,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.alarm,
          audioFocus: AndroidAudioFocus.gainTransientMayDuck,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: const {AVAudioSessionOptions.duckOthers},
        ),
      ),
    );
    _player?.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() => _currentlyPlayingId = null);
      }
    });
  }

  Future<void> _playSound(String soundId) async {
    try {
      if (_currentlyPlayingId == soundId) {
        await _player?.stop();
        if (mounted) {
          setState(() => _currentlyPlayingId = null);
        }
        return;
      }

      await _player?.stop();
      setState(() => _currentlyPlayingId = soundId);
      await _player?.play(AssetSource('sounds/$soundId.wav'));
    } catch (_) {
      if (mounted) {
        setState(() => _currentlyPlayingId = null);
      }
    }
  }

  @override
  void dispose() {
    _player?.stop();
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.music_note, color: AppColors.primary),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'نغمة التنبيه والإشعار',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'نغمات واضحة تعمل حتى إذا كان الهاتف صامتاً',
                          style: TextStyle(color: Colors.grey, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            const Divider(height: 1),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: AppNotificationSounds.sounds.length,
                separatorBuilder: (_, _) => const Divider(height: 1, indent: 64),
                itemBuilder: (context, index) {
                  final sound = AppNotificationSounds.sounds[index];
                  final isSelected = sound.id == _selectedSoundId;
                  final isPlaying = sound.id == _currentlyPlayingId;

                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s20,
                      vertical: 4,
                    ),
                    leading: Icon(
                      isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: isSelected ? AppColors.primary : Colors.grey,
                    ),
                    title: Text(
                      sound.title,
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? AppColors.primary : null,
                      ),
                    ),
                    subtitle: Text(
                      sound.description,
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: IconButton(
                      icon: Icon(
                        isPlaying
                            ? Icons.stop_circle
                            : Icons.play_circle_fill,
                        color: AppColors.primary,
                        size: 32,
                      ),
                      tooltip: isPlaying ? 'إيقاف' : 'استماع',
                      onPressed: () => _playSound(sound.id),
                    ),
                    onTap: () {
                      setState(() => _selectedSoundId = sound.id);
                      if (widget.onSoundSelected != null) {
                        widget.onSoundSelected!(sound.id);
                      } else {
                        ref
                            .read(settingsProvider.notifier)
                            .updateNotificationSound(sound.id);
                      }
                      _playSound(sound.id);
                    },
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s20,
                vertical: AppSpacing.s12,
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('تأكيد الاختيار'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

