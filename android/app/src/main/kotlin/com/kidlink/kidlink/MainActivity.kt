package com.kidlink.kidlink

import android.content.Intent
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
