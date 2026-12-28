package com.example.aheeapp

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONObject

object AlarmSoundScheduler {
    private const val PREFS_NAME = "munazzam_native_alarms"
    private const val KEY_ALARMS = "alarms_map"

    private fun buildPendingIntent(
        context: Context,
        id: Int,
        soundId: String
    ): PendingIntent {
        val intent = Intent(context, MedicationAlarmReceiver::class.java).apply {
            action = "com.example.aheeapp.ACTION_PLAY_ALARM"
            putExtra("alarm_id", id)
            putExtra("sound_id", soundId)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, id, intent, flags)
    }

    fun schedule(
        context: Context,
        id: Int,
        triggerAtMillis: Long,
        soundId: String,
        persist: Boolean = true
    ) {
        if (triggerAtMillis <= System.currentTimeMillis()) return

        if (persist) {
            saveEntry(context, id, triggerAtMillis, soundId)
        }

        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val operation = buildPendingIntent(context, id, soundId)

        try {
            val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                alarmManager.canScheduleExactAlarms()
            } else {
                true
            }

            if (canExact && Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                val showIntent = context.packageManager
                    .getLaunchIntentForPackage(context.packageName)
                    ?.let {
                        PendingIntent.getActivity(
                            context,
                            id,
                            it,
                            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                        )
                    }
                val info = AlarmManager.AlarmClockInfo(triggerAtMillis, showIntent ?: operation)
                alarmManager.setAlarmClock(info, operation)
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    operation
                )
            } else {
                alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, operation)
            }
        } catch (_: SecurityException) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        operation
                    )
                } else {
                    alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, operation)
                }
            } catch (_: Exception) {
            }
        } catch (_: Exception) {
        }
    }

    fun cancel(context: Context, id: Int) {
        removeEntry(context, id)
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        try {
            val pending = buildPendingIntent(context, id, "tone_01")
            alarmManager.cancel(pending)
            pending.cancel()
        } catch (_: Exception) {
        }
    }

    fun cancelAll(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_ALARMS, null)
        if (!raw.isNullOrBlank()) {
            try {
                val json = JSONObject(raw)
                val keys = json.keys()
                val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                while (keys.hasNext()) {
                    val id = keys.next().toIntOrNull() ?: continue
                    try {
                        val pending = buildPendingIntent(context, id, "tone_01")
                        alarmManager?.cancel(pending)
                        pending.cancel()
                    } catch (_: Exception) {
                    }
                }
            } catch (_: Exception) {
            }
        }
        prefs.edit().remove(KEY_ALARMS).apply()
    }

    fun removeEntry(context: Context, id: Int) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_ALARMS, null) ?: return
        try {
            val json = JSONObject(raw)
            json.remove(id.toString())
            prefs.edit().putString(KEY_ALARMS, json.toString()).apply()
        } catch (_: Exception) {
        }
    }

    private fun saveEntry(
        context: Context,
        id: Int,
        triggerAtMillis: Long,
        soundId: String
    ) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val json = try {
            val existing = prefs.getString(KEY_ALARMS, null)
            if (existing.isNullOrBlank()) JSONObject() else JSONObject(existing)
        } catch (_: Exception) {
            JSONObject()
        }
        val entry = JSONObject().apply {
            put("time", triggerAtMillis)
            put("sound", soundId)
        }
        json.put(id.toString(), entry)
        prefs.edit().putString(KEY_ALARMS, json.toString()).apply()
    }

    fun rescheduleAllFromStorage(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_ALARMS, null) ?: return
        val now = System.currentTimeMillis()
        try {
            val json = JSONObject(raw)
            val updated = JSONObject()
            val keys = json.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                val id = key.toIntOrNull() ?: continue
                val entry = json.optJSONObject(key) ?: continue
                val time = entry.optLong("time", 0L)
                val sound = entry.optString("sound", "tone_01")
                if (time > now) {
                    updated.put(key, entry)
                    schedule(context, id, time, sound, persist = false)
                }
            }
            prefs.edit().putString(KEY_ALARMS, updated.toString()).apply()
        } catch (_: Exception) {
        }
    }
}
