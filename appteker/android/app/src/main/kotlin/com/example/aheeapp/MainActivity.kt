package com.example.aheeapp

import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.CalendarContract
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

// local_auth requires a FragmentActivity: with a plain FlutterActivity the
// plugin fails with NOT_FRAGMENT_ACTIVITY and biometrics silently never work.
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val CALENDAR_CHANNEL = "com.example.aheeapp/calendar"
        private const val SYSTEM_CHANNEL = "com.example.aheeapp/system"
        private const val ALARM_CHANNEL = "com.example.aheeapp/alarm_sound"
        private const val HOME_WIDGET_CHANNEL = "com.example.aheeapp/home_widget"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CALENDAR_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "insertCalendarEvent" -> {
                    try {
                        val title = call.argument<String>("title") ?: ""
                        val description = call.argument<String>("description") ?: ""
                        val beginMillis =
                            call.argument<Number>("beginMillis")?.toLong()
                                ?: System.currentTimeMillis()
                        val endMillis =
                            call.argument<Number>("endMillis")?.toLong()
                                ?: (beginMillis + 3600_000L)
                        val allDay = call.argument<Boolean>("allDay") ?: false
                        val rrule = call.argument<String>("rrule")

                        val intent = Intent(Intent.ACTION_INSERT).apply {
                            data = CalendarContract.Events.CONTENT_URI
                            putExtra(CalendarContract.Events.TITLE, title)
                            putExtra(CalendarContract.Events.DESCRIPTION, description)
                            putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, beginMillis)
                            putExtra(CalendarContract.EXTRA_EVENT_END_TIME, endMillis)
                            putExtra(CalendarContract.EXTRA_EVENT_ALL_DAY, allDay)
                            putExtra(CalendarContract.Events.HAS_ALARM, 1)
                            if (!rrule.isNullOrBlank()) {
                                putExtra(CalendarContract.Events.RRULE, rrule)
                            }
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "openIcsInCalendar" -> {
                    try {
                        val filePath = call.argument<String>("filePath")
                        if (filePath.isNullOrBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val file = File(filePath)
                        if (!file.exists()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val uri = FileProvider.getUriForFile(
                            this,
                            "${applicationContext.packageName}.wathaiqi.fileprovider",
                            file
                        )
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "text/calendar")
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_ACTIVITY_NEW_TASK
                            )
                        }
                        if (intent.resolveActivity(packageManager) != null) {
                            startActivity(intent)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "openDeviceCalendar" -> {
                    try {
                        val timeMillis =
                            call.argument<Number>("timeMillis")?.toLong()
                                ?: System.currentTimeMillis()
                        val calIntent = Intent(Intent.ACTION_VIEW).apply {
                            data = Uri.parse("content://com.android.calendar/time/$timeMillis")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        if (calIntent.resolveActivity(packageManager) != null) {
                            startActivity(calIntent)
                            result.success(true)
                        } else {
                            val appIntent = Intent.makeMainSelectorActivity(
                                Intent.ACTION_MAIN,
                                Intent.CATEGORY_APP_CALENDAR
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(appIntent)
                            result.success(true)
                        }
                    } catch (_: Exception) {
                        try {
                            val fallback = Intent.makeMainSelectorActivity(
                                Intent.ACTION_MAIN,
                                Intent.CATEGORY_APP_CALENDAR
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(fallback)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SYSTEM_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isIgnoringBatteryOptimizations" -> {
                    try {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                            result.success(true)
                        } else {
                            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                            result.success(pm?.isIgnoringBatteryOptimizations(packageName) == true)
                        }
                    } catch (_: Exception) {
                        result.success(null)
                    }
                }

                "openBatteryOptimizationSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        if (intent.resolveActivity(packageManager) != null) {
                            startActivity(intent)
                            result.success(true)
                        } else {
                            val details = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.fromParts("package", packageName, null)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(details)
                            result.success(true)
                        }
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            ALARM_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleAlarm" -> {
                    try {
                        val id = call.argument<Int>("id") ?: 0
                        val triggerAtMillis =
                            call.argument<Number>("triggerAtMillis")?.toLong() ?: 0L
                        val soundId = call.argument<String>("soundId") ?: "tone_01"
                        if (triggerAtMillis > System.currentTimeMillis()) {
                            AlarmSoundScheduler.schedule(
                                applicationContext,
                                id,
                                triggerAtMillis,
                                soundId
                            )
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "cancelAlarm" -> {
                    try {
                        val id = call.argument<Int>("id") ?: 0
                        AlarmSoundScheduler.cancel(applicationContext, id)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "cancelAllAlarms" -> {
                    try {
                        AlarmSoundScheduler.cancelAll(applicationContext)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "playTestAlarm" -> {
                    try {
                        val soundId = call.argument<String>("soundId") ?: "tone_01"
                        val played = MedicationAlarmReceiver.playToneWithAlarmUsage(
                            applicationContext,
                            soundId,
                            loops = 1
                        )
                        result.success(played)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "getAlarmVolumeInfo" -> {
                    try {
                        val audioManager =
                            getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                        if (audioManager == null) {
                            result.success(null)
                        } else {
                            result.success(
                                mapOf(
                                    "alarmVolume" to audioManager.getStreamVolume(AudioManager.STREAM_ALARM),
                                    "maxAlarmVolume" to audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM),
                                    "ringerMode" to audioManager.ringerMode
                                )
                            )
                        }
                    } catch (_: Exception) {
                        result.success(null)
                    }
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            HOME_WIDGET_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidget" -> {
                    try {
                        val todaySales = call.argument<String>("todaySales") ?: "0"
                        val nextTask = call.argument<String>("nextTask") ?: "لا توجد مهام معلقة"
                        val nearestDoc = call.argument<String>("nearestDoc") ?: "جميع الوثائق آمنة"
                        val updatedAt = call.argument<String>("updatedAt") ?: "--:--"
                        MunazzamHomeWidgetProvider.saveAndRefresh(
                            applicationContext,
                            todaySales,
                            nextTask,
                            nearestDoc,
                            updatedAt
                        )
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
