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

    @Test fun csvNameWithComma() {
        assertEquals("Baby cry, infant cry",
            YamnetClassifier.parseDisplayName("20,/m/07qz6j3,\"Baby cry, infant cry\""))
        assertEquals("Speech", YamnetClassifier.parseDisplayName("0,/m/09x0r,Speech"))
    }
}
