package com.example.aheeapp

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import java.util.concurrent.atomic.AtomicBoolean

class MedicationAlarmReceiver : BroadcastReceiver() {
    companion object {
        @Volatile
        private var activePlayer: MediaPlayer? = null

        fun playToneWithAlarmUsage(
            context: Context,
            soundId: String,
            loops: Int = 2,
            onFinished: (() -> Unit)? = null
        ): Boolean {
            val cleanSound = soundId.trim().ifEmpty { "tone_01" }
            var resId = context.resources.getIdentifier(cleanSound, "raw", context.packageName)
            if (resId == 0) {
                resId = context.resources.getIdentifier("tone_01", "raw", context.packageName)
            }
            if (resId == 0) {
                onFinished?.invoke()
                return false
            }

            try {
                activePlayer?.let {
                    if (it.isPlaying) it.stop()
                    it.release()
                }
            } catch (_: Exception) {
            } finally {
                activePlayer = null
            }

            return try {
                val afd = context.resources.openRawResourceFd(resId)
                if (afd == null) {
                    onFinished?.invoke()
                    return false
                }

                val player = MediaPlayer()
                activePlayer = player
                player.setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                afd.close()

                var remainingLoops = loops.coerceIn(1, 3)
                player.setOnCompletionListener { mp ->
                    remainingLoops -= 1
                    if (remainingLoops > 0) {
                        try {
                            mp.seekTo(0)
                            mp.start()
                            return@setOnCompletionListener
                        } catch (_: Exception) {
                        }
                    }
                    try {
                        mp.release()
                    } catch (_: Exception) {
                    }
                    if (activePlayer === mp) {
                        activePlayer = null
                    }
                    onFinished?.invoke()
                }
                player.setOnErrorListener { mp, _, _ ->
                    try {
                        mp.release()
                    } catch (_: Exception) {
                    }
                    if (activePlayer === mp) {
                        activePlayer = null
                    }
                    onFinished?.invoke()
                    true
                }
                player.prepare()
                player.start()
                true
            } catch (_: Exception) {
                onFinished?.invoke()
                false
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val alarmId = intent.getIntExtra("alarm_id", -1)
        if (alarmId != -1) {
            AlarmSoundScheduler.removeEntry(context, alarmId)
        }
        val soundId = intent.getStringExtra("sound_id") ?: "tone_01"

        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wakeLock = pm?.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "munazzam:AlarmSoundWakeLock"
        )?.apply {
            setReferenceCounted(false)
            acquire(8_000L)
        }

        val pendingResult = goAsync()
        val finished = AtomicBoolean(false)
        val cleanup: () -> Unit = {
            if (finished.compareAndSet(false, true)) {
                try {
                    if (wakeLock?.isHeld == true) {
                        wakeLock.release()
                    }
                } catch (_: Exception) {
                }
                try {
                    pendingResult.finish()
                } catch (_: Exception) {
                }
            }
        }

        // Safety timeout guard so goAsync() never exceeds receiver window
        Handler(Looper.getMainLooper()).postDelayed(cleanup, 6_500L)
        playToneWithAlarmUsage(context.applicationContext, soundId, loops = 2, onFinished = cleanup)
    }
}
