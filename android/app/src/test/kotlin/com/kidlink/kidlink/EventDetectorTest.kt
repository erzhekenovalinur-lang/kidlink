package com.kidlink.kidlink

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Запуск: из папки android выполните `./gradlew testDebugUnitTest`. */
class EventDetectorTest {

    private val labels = listOf(
        "Speech", "Screaming", "Shout", "Yell", "Children shouting",
        "Crying, sobbing", "Baby cry, infant cry", "Shatter", "Smash, crash", "Dog"
    )
    private val cats = listOf(
        EventCategory("scream", listOf("Screaming", "Shout", "Yell", "Children shouting"),
            threshold = 0.5f, minHits = 2, windowSize = 3, cooldownMs = 10_000),
        EventCategory("glass", listOf("Shatter", "Smash, crash"),
            threshold = 0.4f, minHits = 1, windowSize = 2, cooldownMs = 5_000)
    )

    private fun scores(vararg pairs: Pair<String, Float>): FloatArray {
        val a = FloatArray(labels.size)
        for ((n, v) in pairs) a[labels.indexOf(n)] = v
        return a
    }

    @Test fun silenceProducesNothing() {
        val d = EventDetector(cats, labels)
        assertTrue(d.process(scores(), 0).isEmpty())
    }

    @Test fun singleLoudWindowIsNotEnoughWhenTwoHitsRequired() {
        val d = EventDetector(cats, labels)
        assertTrue(d.process(scores("Screaming" to 0.9f), 0).isEmpty())
    }

    @Test fun twoHitsFireOnceWithBestLabelAndMaxConfidence() {
        val d = EventDetector(cats, labels)
        d.process(scores("Yell" to 0.6f), 0)
        val ev = d.process(scores("Screaming" to 0.8f), 500)
        assertEquals(1, ev.size)
        assertEquals("scream", ev[0].type)
        assertEquals("Screaming", ev[0].label)
        assertEquals(0.8f, ev[0].confidence, 1e-6f)
    }

    @Test fun cooldownSuppressesRepeatsThenAllowsAgain() {
        val d = EventDetector(cats, labels)
        d.process(scores("Shatter" to 0.9f), 0)               // событие
        assertTrue(d.process(scores("Shatter" to 0.9f), 1_000).isEmpty()) // пауза
        assertEquals(1, d.process(scores("Shatter" to 0.9f), 6_000).size) // пауза прошла
    }

    @Test fun unknownClassNamesAreReported() {
        val d = EventDetector(
            listOf(EventCategory("x", listOf("Nope", "Shatter"), 0.4f, 1, 1, 0)), labels)
        assertEquals(listOf("Nope"), d.unmatched)
    }

    @Test fun belowThresholdNeverFires() {
        val d = EventDetector(cats, labels)
        repeat(20) { assertTrue(d.process(scores("Shatter" to 0.3f), it * 500L).isEmpty()) }
    }

    @Test fun exactThresholdCountsAsHit() {
        val d = EventDetector(cats, labels)
        assertEquals(1, d.process(scores("Shatter" to 0.4f), 0).size)
    }

    @Test fun hitsOutsideWindowAreForgotten() {
        // scream: 2 попадания из последних 3 окон. Попадания через 3 тихих окна не складываются.
        val d = EventDetector(cats, labels)
        d.process(scores("Screaming" to 0.9f), 0)
        repeat(3) { d.process(scores(), 500L * (it + 1)) }
        assertTrue(d.process(scores("Screaming" to 0.9f), 2_000).isEmpty())
    }

    @Test fun afterFiringHistoryStartsOver() {
        // После события история очищается: нужно снова minHits окон, даже когда пауза прошла.
        val d = EventDetector(cats, labels)
        d.process(scores("Yell" to 0.9f), 0)
        assertEquals(1, d.process(scores("Yell" to 0.9f), 500).size)
        assertTrue(d.process(scores("Yell" to 0.9f), 20_000).isEmpty())
        assertEquals(1, d.process(scores("Yell" to 0.9f), 20_500).size)
    }

    @Test fun cooldownIsPerCategory() {
        val d = EventDetector(cats, labels)
        assertEquals(1, d.process(scores("Shatter" to 0.9f), 0).size)
        d.process(scores("Shout" to 0.9f), 100)
        val ev = d.process(scores("Shout" to 0.9f, "Shatter" to 0.9f), 200)
        assertEquals(listOf("scream"), ev.map { it.type })
    }

    @Test fun resetClearsCooldown() {
        val d = EventDetector(cats, labels)
        d.process(scores("Shatter" to 0.9f), 0)
        d.reset()
        assertEquals(1, d.process(scores("Shatter" to 0.9f), 100).size)
    }

    @Test fun twoCategoriesCanFireInSameWindow() {
        val d = EventDetector(cats, labels)
        d.process(scores("Shout" to 0.9f), 0)
        val ev = d.process(scores("Shout" to 0.9f, "Smash, crash" to 0.7f), 500)
        assertEquals(setOf("scream", "glass"), ev.map { it.type }.toSet())
        assertEquals("Smash, crash", ev.first { it.type == "glass" }.label)
    }

    @Test fun confidenceIsClampedToOne() {
        val d = EventDetector(cats, labels)
        assertEquals(1f, d.process(scores("Shatter" to 1.7f), 0)[0].confidence, 0f)
    }

    @Test fun categoryWithoutKnownClassesNeverFires() {
        val d = EventDetector(listOf(EventCategory("x", listOf("Nope"), 0.1f, 1, 1, 0)), labels)
        assertTrue(d.process(FloatArray(labels.size) { 1f }, 0).isEmpty())
    }

    @Test fun shortScoresArrayDoesNotCrash() {
        val d = EventDetector(cats, labels)
        assertTrue(d.process(FloatArray(2) { 1f }, 0).isEmpty())
    }

    @Test fun defaultCategoriesMatchFirestoreTypes() {
        // Типы должны совпадать со списком в firestore.rules, иначе события будут отклонены.
        val allowed = setOf("scream", "crying", "glass", "alarm", "gunshot", "impact")
        assertEquals(allowed, DefaultCategories.all.map { it.id }.toSet())
    }

    @Test fun csvNameWithComma() {
        assertEquals("Baby cry, infant cry",
            YamnetClassifier.parseDisplayName("20,/m/07qz6j3,\"Baby cry, infant cry\""))
        assertEquals("Speech", YamnetClassifier.parseDisplayName("0,/m/09x0r,Speech"))
    }

    // ---------- настройки ребёнка ----------

    @Test fun highSensitivityLowersThresholdLowRaisesIt() {
        val normal = DefaultCategories.configured(MonitorConfig()).associateBy { it.id }
        val high = DefaultCategories.configured(MonitorConfig(MonitorConfig.HIGH)).associateBy { it.id }
        val low = DefaultCategories.configured(MonitorConfig(MonitorConfig.LOW)).associateBy { it.id }
        for (id in MonitorConfig.ALL) {
            assertTrue(high.getValue(id).threshold < normal.getValue(id).threshold)
            assertTrue(low.getValue(id).threshold > normal.getValue(id).threshold)
            assertTrue(low.getValue(id).threshold <= 0.95f)
        }
    }

    @Test fun disabledCategoriesAreRemoved() {
        val c = DefaultCategories.configured(MonitorConfig(enabled = setOf("glass", "scream")))
        assertEquals(setOf("glass", "scream"), c.map { it.id }.toSet())
        assertTrue(DefaultCategories.configured(MonitorConfig(enabled = emptySet())).isEmpty())
    }

    @Test fun reconfigureStopsDisabledCategory() {
        val d = EventDetector(cats, labels)
        d.reconfigure(cats.filter { it.id != "glass" })
        assertTrue(d.process(scores("Shatter" to 0.9f), 0).isEmpty())
        assertEquals(listOf("scream"), d.activeIds)
    }

    @Test fun reconfigureKeepsCooldown() {
        val d = EventDetector(cats, labels)
        assertEquals(1, d.process(scores("Shatter" to 0.9f), 0).size)
        d.reconfigure(cats.map { if (it.id == "glass") it.copy(threshold = 0.3f) else it })
        assertTrue(d.process(scores("Shatter" to 0.9f), 1_000).isEmpty())
        assertEquals(1, d.process(scores("Shatter" to 0.9f), 6_000).size)
    }

    @Test fun reconfigureWithLowerThresholdCatchesQuieterSound() {
        val d = EventDetector(cats, labels)
        assertTrue(d.process(scores("Shatter" to 0.35f), 0).isEmpty())
        d.reconfigure(cats.map { if (it.id == "glass") it.copy(threshold = 0.3f) else it })
        assertEquals(1, d.process(scores("Shatter" to 0.35f), 500).size)
    }
}
