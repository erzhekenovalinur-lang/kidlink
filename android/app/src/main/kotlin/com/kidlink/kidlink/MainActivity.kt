package com.kidlink.kidlink

import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // Мониторинг звуков: управление и поток событий.
        MethodChannel(messenger, "kidlink/monitor").setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> try {
                    result.success(SoundMonitorService.start(this))
                } catch (e: MonitorException) {
                    result.error(e.code, e.message, null)
                } catch (e: Exception) {
                    result.error("fgs_failed", e.message, null)
                }
                "stop" -> {
                    SoundMonitorService.stop(this)
                    result.success(null)
                }
                "status" -> result.success(SoundMonitorService.status())
                "getConfig" -> result.success(MonitorConfig.load(this).toMap())
                "setConfig" -> {
                    val s = call.argument<String>("sensitivity") ?: MonitorConfig.NORMAL
                    val e = call.argument<List<String>>("enabled") ?: MonitorConfig.ALL.toList()
                    result.success(MonitorConfig.save(this, MonitorConfig(s, e.toSet())).toMap())
                }
                else -> result.notImplemented()
            }
        }
        EventChannel(messenger, "kidlink/monitor/events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    MonitorBus.attach(events)
                }
                override fun onCancel(arguments: Any?) {
                    MonitorBus.detach()
                }
            }
        )

        MethodChannel(messenger, "kidlink/native")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "startService" -> {
                            val i = Intent(this, MicService::class.java)
                            i.putExtra("text", call.argument<String>("text") ?: "")
                            if (Build.VERSION.SDK_INT >= 26) startForegroundService(i) else startService(i)
                            result.success(null)
                        }
                        "updateService" -> {
                            MicService.updateStatus(this, call.argument<String>("text") ?: "")
                            result.success(null)
                        }
                        "stopService" -> {
                            stopService(Intent(this, MicService::class.java))
                            result.success(null)
                        }
                        "alert" -> {
                            MicService.showAlert(
                                this,
                                call.argument<String>("title") ?: "KidLink",
                                call.argument<String>("text") ?: ""
                            )
                            result.success(null)
                        }
                        "cancelAlert" -> {
                            MicService.cancelAlert(this)
                            result.success(null)
                        }
                        "battery" -> {
                            // Липкий broadcast: читается без регистрации приёмника и без разрешений.
                            val b = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                            val level = b?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
                            val scale = b?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
                            val status = b?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
                            if (level < 0 || scale <= 0) {
                                result.success(null)
                            } else {
                                result.success(mapOf(
                                    "level" to (level * 100 / scale).coerceIn(0, 100),
                                    "charging" to (status == BatteryManager.BATTERY_STATUS_CHARGING ||
                                        status == BatteryManager.BATTERY_STATUS_FULL)
                                ))
                            }
                        }
                        "keepScreenOn" -> {
                            // Зарядка KidMove: ребёнок не касается экрана, экран не должен гаснуть.
                            val flag = android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                            if (call.argument<Boolean>("on") == true) window.addFlags(flag) else window.clearFlags(flag)
                            result.success(null)
                        }
                        "openBatterySettings" -> {
                            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("native_error", e.message, null)
                }
            }
    }
}
