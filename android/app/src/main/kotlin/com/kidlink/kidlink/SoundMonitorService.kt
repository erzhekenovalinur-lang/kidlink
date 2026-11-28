package com.kidlink.kidlink

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import kotlin.math.abs
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.sqrt

/**
 * Мониторинг звуков. Микрофон и нейросеть работают только пока виден сервис с
 * постоянным уведомлением «Микрофон ВКЛЮЧЁН» и кнопкой «Выключить».
 * Звук живёт только в оперативной памяти: обрабатывается окном ~1 с и стирается.
 * Ни на диск, ни в сеть он не попадает: наружу идут только события.
 */
class SoundMonitorService : Service() {

    companion object {
        const val ACTION_STOP = "com.kidlink.kidlink.STOP_MONITOR"
        private const val CHANNEL = "kidlink_monitor"
        private const val NOTIF_ID = 1002
        private const val HOP = 8000 // 0,5 с между окнами

        @Volatile var running = false
            private set
        @Volatile private var info: Map<String, Any?> = emptyMap()
        @Volatile private var startingAt = 0L
        /** Когда мониторинг включили (время телефона, мс). 0 - не работает. */
        @Volatile private var startedAtMs = 0L

        fun status(): Map<String, Any?> = HashMap(info).apply {
            put("running", running)
            if (running && startedAtMs > 0) put("startedAt", startedAtMs)
            put("config", MonitorConfig.current.toMap())
        }

        /** Вызывается из Activity по нажатию пользователя. Проверки и загрузка модели здесь. */
        fun start(activity: Activity): Map<String, Any?> {
            if (running) return status()
            // Повторное нажатие, пока сервис ещё стартует: модель уже загружена и передана
            // сервису. Вторая загрузка заменила бы её и оставила первую незакрытой.
            val pending = MonitorBus.classifier
            if (pending != null) {
                if (SystemClock.elapsedRealtime() - startingAt < 10_000) {
                    return HashMap(info).apply { put("running", true) }
                }
                // Сервис так и не стартовал: закрываем зависшую модель и пробуем заново.
                pending.close()
                MonitorBus.classifier = null
            }

            if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED
            ) throw MonitorException("mic_permission", "нет разрешения на микрофон")

            // Без видимого уведомления режим запускать нельзя.
            val nm = activity.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= 24 && !nm.areNotificationsEnabled()) {
                throw MonitorException("notifications_disabled", "уведомления выключены")
            }

            val clf = YamnetClassifier.load(activity) // бросает MonitorException
            MonitorConfig.load(activity)
            val detector = EventDetector(DefaultCategories.all, clf.labels)
            MonitorBus.classifier = clf
            startingAt = SystemClock.elapsedRealtime()
            info = mapOf(
                "model" to "${clf.modelVersion}, классов: ${clf.labels.size}",
                "modelVersion" to clf.modelVersion,
                "unmatched" to detector.unmatched
            )
            try {
                val i = Intent(activity, SoundMonitorService::class.java)
                if (Build.VERSION.SDK_INT >= 26) activity.startForegroundService(i)
                else activity.startService(i)
            } catch (e: Exception) {
                clf.close()
                MonitorBus.classifier = null
                throw MonitorException("fgs_failed", e.message ?: "не удалось запустить сервис")
            }
            return HashMap(info).apply { put("running", true) }
        }

        fun stop(ctx: Context) {
            if (!running) return
            ctx.startService(Intent(ctx, SoundMonitorService::class.java).setAction(ACTION_STOP))
        }

        private fun ensureChannel(ctx: Context) {
            if (Build.VERSION.SDK_INT < 26) return
            val m = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (m.getNotificationChannel(CHANNEL) == null) {
                m.createNotificationChannel(
                    NotificationChannel(CHANNEL, "Мониторинг звуков", NotificationManager.IMPORTANCE_LOW)
                )
            }
        }
    }

    @Volatile private var stopRequested = false
    private var worker: Thread? = null
    private var record: AudioRecord? = null

    override fun onBind(intent: Intent?): IBinder? = null

    @Suppress("DEPRECATION")
    private fun buildNotification(): Notification {
        ensureChannel(this)
        val open = PendingIntent.getActivity(
            this, 10,
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val stop = PendingIntent.getService(
            this, 11,
            Intent(this, SoundMonitorService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL)
        else Notification.Builder(this)
        // Таймер в уведомлении: сколько уже работает микрофон (видно ребёнку в шторке).
        return b.setSmallIcon(R.drawable.ic_stat_mic)
            .setContentTitle("KidLink: микрофон ВКЛЮЧЁН")
            .setContentText("Звуки анализируются на телефоне. Запись не ведётся.")
            .setWhen(if (startedAtMs > 0) startedAtMs else System.currentTimeMillis())
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setOngoing(true)
            .setContentIntent(open)
            .addAction(android.R.drawable.ic_media_pause, "Выключить", stop)
            .build()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            finish("Мониторинг выключен.")
            return START_NOT_STICKY
        }
        if (worker != null) return START_NOT_STICKY

        // Android требует вызвать startForeground в течение 5 секунд после старта сервиса,
        // поэтому сначала уведомление, а уже потом остальные проверки.
        startedAtMs = System.currentTimeMillis()
        try {
            val n = buildNotification()
            if (Build.VERSION.SDK_INT >= 30) {
                startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
            } else {
                startForeground(NOTIF_ID, n)
            }
        } catch (e: Exception) {
            failStart("Android не разрешил фоновый сервис: ${e.message}")
            return START_NOT_STICKY
        }

        val clf = MonitorBus.classifier
        if (clf == null) {
            failStart("Модель не загружена.")
            return START_NOT_STICKY
        }

        val rec = openRecord()
        if (rec == null) {
            failStart("Не удалось открыть микрофон.")
            return START_NOT_STICKY
        }
        record = rec
        running = true
        MonitorBus.emit(mapOf("kind" to "state", "running" to true, "startedAt" to startedAtMs))

        val cfg = MonitorConfig.load(this)
        val detector = EventDetector(DefaultCategories.configured(cfg), clf.labels)
        worker = Thread({ loop(rec, clf, detector) }, "kidlink-sound-monitor").also { it.start() }
        return START_NOT_STICKY
    }

    private fun openRecord(): AudioRecord? {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            return null
        }
        val min = AudioRecord.getMinBufferSize(
            YamnetClassifier.SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT
        )
        if (min <= 0) return null
        val size = max(min * 2, YamnetClassifier.SAMPLE_RATE * 2)
        return try {
            val r = AudioRecord(
                MediaRecorder.AudioSource.MIC,
                YamnetClassifier.SAMPLE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                size
            )
            if (r.state != AudioRecord.STATE_INITIALIZED) {
                r.release()
                null
            } else {
                r.startRecording()
                if (r.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
                    r.release()
                    null
                } else r
            }
        } catch (e: Exception) {
            null
        }
    }

    /** Основной цикл. Звук читается кусками по 0,5 с и сразу превращается в оценки классов. */
    private fun loop(rec: AudioRecord, clf: YamnetClassifier, detector: EventDetector) {
        val window = FloatArray(YamnetClassifier.WINDOW)
        val chunk = ShortArray(HOP)
        var filled = 0
        var step = 0
        var silentSteps = 0
        var silenceReported = false
        var zeroReads = 0
        var failReason: String? = null
        var cfgVersion = MonitorConfig.version

        try {
            while (!stopRequested) {
                var got = 0
                while (got < HOP && !stopRequested) {
                    val n = rec.read(chunk, got, HOP - got)
                    if (n < 0) { failReason = "Ошибка чтения микрофона ($n)."; break }
                    if (n == 0) {
                        // Без паузы цикл крутился бы вхолостую и грел телефон.
                        if (++zeroReads >= 200) { failReason = "Микрофон перестал отдавать данные."; break }
                        Thread.sleep(10)
                        continue
                    }
                    zeroReads = 0
                    got += n
                }
                if (failReason != null || stopRequested) break

                // Сдвигаем окно и дописываем новый кусок.
                System.arraycopy(window, HOP, window, 0, window.size - HOP)
                var peak = 0
                var sumSq = 0.0
                for (i in 0 until HOP) {
                    val v = chunk[i].toInt()
                    val f = v / 32768f
                    window[window.size - HOP + i] = f
                    sumSq += f * f
                    if (abs(v) > peak) peak = abs(v)
                }
                filled = minOf(filled + HOP, window.size)

                // Уровень громкости (дБ относительно максимума микрофона) для индикатора на
                // экране ребёнка. Это одно число, а не звук; родителю оно не отправляется.
                val rms = sqrt(sumSq / HOP)
                val db = if (rms > 1e-6) (20 * log10(rms)).coerceIn(-90.0, 0.0) else -90.0
                MonitorBus.emit(mapOf("kind" to "level", "db" to db))

                // Ребёнок поменял настройки: перенастраиваем детектор, не останавливая микрофон.
                if (cfgVersion != MonitorConfig.version) {
                    cfgVersion = MonitorConfig.version
                    detector.reconfigure(DefaultCategories.configured(MonitorConfig.current))
                }

                // Если микрофон долго отдаёт тишину, скорее всего его заняло другое приложение.
                if (peak == 0) {
                    silentSteps++
                    if (silentSteps >= 20 && !silenceReported) {
                        silenceReported = true
                        MonitorBus.emit(mapOf("kind" to "error", "code" to "silent",
                            "message" to "Микрофон не отдаёт звук: возможно, он занят другим приложением."))
                    }
                } else {
                    silentSteps = 0
                    if (silenceReported) {
                        silenceReported = false
                        MonitorBus.emit(mapOf("kind" to "error_cleared", "code" to "silent"))
                    }
                }

                if (filled < window.size) continue // ждём первое полное окно

                val scores = clf.classify(window)
                step++
                if (step % 2 == 0) {
                    val top = EventDetector.top(scores, clf.labels, 3)
                    MonitorBus.emit(mapOf("kind" to "top", "items" to top.map {
                        mapOf("label" to it.first, "score" to it.second.toDouble())
                    }))
                }
                val now = SystemClock.elapsedRealtime()
                for (e in detector.process(scores, now)) {
                    MonitorBus.emit(mapOf(
                        "kind" to "event",
                        "type" to e.type,
                        "label" to e.label,
                        "confidence" to e.confidence.toDouble(),
                        "ts" to System.currentTimeMillis()
                    ))
                }
            }
        } catch (e: Exception) {
            if (!stopRequested) failReason = "Ошибка анализа звука: ${e.message}"
        } finally {
            // Звук стирается из памяти.
            java.util.Arrays.fill(window, 0f)
            java.util.Arrays.fill(chunk, 0)
            // Микрофон и модель освобождает этот поток, когда точно перестал ими пользоваться:
            // закрыть интерпретатор из другого потока посреди classify() - падение в нативном коде.
            try { rec.stop() } catch (_: Exception) {}
            try { rec.release() } catch (_: Exception) {}
            clf.close()
            if (MonitorBus.classifier === clf) MonitorBus.classifier = null
        }
        if (!stopRequested) {
            // Остановились сами (ошибка): честно сообщаем и выключаем.
            stopRequested = true
            android.os.Handler(mainLooper).post { finish(failReason ?: "Мониторинг остановлен.") }
        }
    }

    private fun failStart(reason: String) {
        MonitorBus.classifier?.close()
        MonitorBus.classifier = null
        running = false
        MonitorBus.emit(mapOf("kind" to "state", "running" to false, "reason" to reason))
        stopForegroundCompat()
        stopSelf()
    }

    private fun finish(reason: String) {
        stopWorker()
        running = false
        startedAtMs = 0L
        MonitorBus.emit(mapOf("kind" to "state", "running" to false, "reason" to reason))
        stopForegroundCompat()
        stopSelf()
    }

    /** Просит поток остановиться и ждёт его. Сами ресурсы поток освобождает в finally. */
    private fun stopWorker() {
        stopRequested = true
        // stop() прерывает блокирующий read(), поток сразу выходит из цикла.
        try { record?.stop() } catch (_: Exception) {}
        try { worker?.join(2000) } catch (_: InterruptedException) {}
        worker = null
        record = null
    }

    @Suppress("DEPRECATION")
    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE)
        else stopForeground(true)
    }

    override fun onDestroy() {
        // Страховка: система остановила сервис (например, пользователь смахнул приложение).
        if (running || worker != null) {
            stopWorker()
            running = false
            startedAtMs = 0L
            MonitorBus.emit(mapOf("kind" to "state", "running" to false,
                "reason" to "Мониторинг остановлен системой."))
        }
        super.onDestroy()
    }
}
