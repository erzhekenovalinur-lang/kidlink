package com.kidlink.kidlink

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import java.util.ArrayDeque

/**
 * Мост «сервис → Flutter». Сервис живёт независимо от Flutter-движка, поэтому события
 * ставятся в очередь, пока Dart не подключился. Остальные сообщения (топ классов,
 * состояние, ошибки) без подписчика отбрасываются.
 */
object MonitorBus {
    private val lock = Any()
    private val main = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null
    private val queue = ArrayDeque<Map<String, Any?>>()
    private const val MAX_QUEUE = 50

    /** Загруженная модель передаётся от Activity (проверка ошибок) к сервису. */
    @Volatile var classifier: YamnetClassifier? = null

    fun attach(s: EventChannel.EventSink) {
        val pending: List<Map<String, Any?>>
        synchronized(lock) {
            sink = s
            pending = queue.toList()
            queue.clear()
        }
        for (m in pending) main.post { s.success(m) }
    }

    fun detach() {
        synchronized(lock) { sink = null }
    }

    fun emit(m: Map<String, Any?>) {
        val s: EventChannel.EventSink?
        synchronized(lock) {
            s = sink
            if (s == null) {
                val kind = m["kind"]
                // Очередь только для событий. Состояние сервиса Dart всегда спрашивает
                // методом status, а старые сообщения о нём только путали бы следующий запуск.
                if (kind == "event") {
                    if (queue.size >= MAX_QUEUE) queue.removeFirst()
                    queue.addLast(m)
                }
            }
        }
        if (s != null) main.post { s.success(m) }
    }
}
