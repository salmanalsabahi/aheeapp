package com.example.aheeapp

import android.content.Intent
import android.net.Uri
import android.provider.CalendarContract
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
    }
}
