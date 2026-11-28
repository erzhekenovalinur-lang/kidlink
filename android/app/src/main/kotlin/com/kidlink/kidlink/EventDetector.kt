package com.kidlink.kidlink

import java.util.ArrayDeque

/**
 * Категория опасного звука: какие классы YAMNet к ней относятся и как решаем,
 * что событие настоящее. Пороги стартовые, их нужно подбирать на реальных записях
 * (см. README, «Калибровка»): без этого точность неизвестна.
 */
data class EventCategory(
    val id: String,                 // совпадает с firestore.rules и lib/core/event_types.dart
    val classNames: List<String>,   // display_name из yamnet_class_map.csv
    val threshold: Float,           // минимальная уверенность в одном окне
    val minHits: Int,               // сколько окон из последних windowSize должны превысить порог
    val windowSize: Int,            // длина истории в окнах (одно окно = один шаг, ~0,5 с)
    val cooldownMs: Long            // пауза между событиями одной категории
)

data class DetectedEvent(
    val type: String,
    val label: String,       // класс YAMNet с максимальной уверенностью
    val confidence: Float,   // максимум среди подтверждающих окон
    val atMs: Long
)

object DefaultCategories {
    /**
     * Категории с учётом настроек ребёнка: выключенные убираются, порог сдвигается.
     * Высокая чувствительность: порог ×0,8 (чаще срабатывает, больше ложных).
     * Низкая: ×1,25 (реже, только уверенные). Порог всегда в [0,05; 0,95].
     */
    fun configured(cfg: MonitorConfig): List<EventCategory> {
        val k = when (cfg.sensitivity) {
            MonitorConfig.HIGH -> 0.8f
            MonitorConfig.LOW -> 1.25f
            else -> 1f
        }
        return all.filter { it.id in cfg.enabled }
            .map { it.copy(threshold = (it.threshold * k).coerceIn(0.05f, 0.95f)) }
    }

    val all: List<EventCategory> = listOf(
        EventCategory("scream",
            listOf("Screaming", "Shout", "Yell", "Children shouting"),
            threshold = 0.45f, minHits = 2, windowSize = 4, cooldownMs = 60_000),
        EventCategory("crying",
            listOf("Crying, sobbing", "Baby cry, infant cry"),
            threshold = 0.45f, minHits = 3, windowSize = 5, cooldownMs = 120_000),
        EventCategory("glass",
            listOf("Shatter", "Smash, crash"),
            threshold = 0.40f, minHits = 1, windowSize = 2, cooldownMs = 30_000),
        EventCategory("alarm",
            listOf("Smoke detector, smoke alarm", "Fire alarm", "Siren", "Civil defense siren"),
            threshold = 0.50f, minHits = 3, windowSize = 5, cooldownMs = 120_000),
        EventCategory("gunshot",
            listOf("Gunshot, gunfire", "Explosion", "Fusillade"),
            threshold = 0.40f, minHits = 1, windowSize = 2, cooldownMs = 30_000),
        EventCategory("impact",
            listOf("Thump, thud", "Bang", "Slam"),
            threshold = 0.65f, minHits = 2, windowSize = 3, cooldownMs = 60_000)
    )
}

/**
 * Чистая логика без Android: из вектора оценок YAMNet (521 класс) делает события.
 * Подтверждение в нескольких окнах и пауза не дают сыпать уведомлениями.
 */
class EventDetector(
    categories: List<EventCategory>,
    private val labels: List<String>
) {
    private var categories: List<EventCategory> = categories
    private class Hit(val score: Float, val classIndex: Int)

    private val indices = HashMap<String, IntArray>()
    private val history = HashMap<String, ArrayDeque<Hit>>()
    private val lastFiredAt = HashMap<String, Long>()

    /** Имена классов, которых нет в списке модели: такая часть категории не работает. */
    var unmatched: List<String> = emptyList()
        private set

    private val byName = HashMap<String, Int>().also { m -> labels.forEachIndexed { i, n -> m[n] = i } }

    init {
        index()
    }

    /**
     * Новые настройки на ходу. Паузы между событиями сохраняются (смена чувствительности
     * не должна прислать повтор), история окон сбрасывается для изменённых категорий.
     */
    fun reconfigure(newCategories: List<EventCategory>) {
        val old = categories.associateBy { it.id }
        categories = newCategories
        for (c in newCategories) if (old[c.id] != c) history.remove(c.id)
        val ids = newCategories.map { it.id }.toSet()
        history.keys.retainAll(ids)
        index()
    }

    /** Какие категории сейчас отслеживаются. */
    val activeIds: List<String> get() = categories.map { it.id }

    private fun index() {
        indices.clear()
        val missing = ArrayList<String>()
        for (c in categories) {
            val found = ArrayList<Int>()
            for (name in c.classNames) {
                val idx = byName[name]
                if (idx == null) missing.add(name) else found.add(idx)
            }
            indices[c.id] = found.toIntArray()
        }
        unmatched = missing
    }

    /** Обрабатывает одно окно. Возвращает события, подтверждённые на этом шаге. */
    fun process(scores: FloatArray, nowMs: Long): List<DetectedEvent> {
        val out = ArrayList<DetectedEvent>()
        for (c in categories) {
            val idxs = indices[c.id] ?: continue
            if (idxs.isEmpty()) continue

            var bestScore = 0f
            var bestIdx = idxs[0]
            for (i in idxs) {
                if (i < scores.size && scores[i] > bestScore) {
                    bestScore = scores[i]
                    bestIdx = i
                }
            }
            val h = history.getOrPut(c.id) { ArrayDeque() }
            h.addLast(Hit(bestScore, bestIdx))
            while (h.size > c.windowSize) h.removeFirst()

            if (bestScore < c.threshold) continue
            var hits = 0
            var maxScore = 0f
            for (x in h) {
                if (x.score >= c.threshold) {
                    hits++
                    if (x.score > maxScore) maxScore = x.score
                }
            }
            if (hits < c.minHits) continue

            val last = lastFiredAt[c.id]
            if (last != null && nowMs - last < c.cooldownMs) continue

            lastFiredAt[c.id] = nowMs
            h.clear()
            out.add(DetectedEvent(c.id, labels[bestIdx], maxScore.coerceIn(0f, 1f), nowMs))
        }
        return out
    }

    fun reset() {
        history.clear()
        lastFiredAt.clear()
    }

    companion object {
        /** Топ-N классов окна, для экрана «Что слышит модель». */
        fun top(scores: FloatArray, labels: List<String>, n: Int = 3): List<Pair<String, Float>> {
            val idx = scores.indices.sortedByDescending { scores[it] }.take(n)
            return idx.map { labels.getOrElse(it) { "#$it" } to scores[it] }
        }
    }
}
