package com.kidlink.kidlink

import android.content.Context

/**
 * Настройки мониторинга, которые выбирают на телефоне ребёнка: чувствительность и какие
 * категории звуков отслеживать. Хранятся в SharedPreferences этого телефона. Меняются только
 * здесь, родитель их видит, но поменять не может. Сервис подхватывает изменения на лету.
 */
data class MonitorConfig(
    val sensitivity: String = NORMAL,
    val enabled: Set<String> = ALL
) {
    companion object {
        const val LOW = "low"
        const val NORMAL = "normal"
        const val HIGH = "high"
        val SENSITIVITIES = listOf(LOW, NORMAL, HIGH)
        val ALL: Set<String> = DefaultCategories.all.map { it.id }.toSet()

        private const val PREFS = "kidlink_monitor"

        @Volatile var current: MonitorConfig = MonitorConfig()
            private set
        /** Растёт при каждом изменении: цикл сервиса сравнивает и перенастраивает детектор. */
        @Volatile var version: Int = 0
            private set

        fun load(ctx: Context): MonitorConfig {
            val p = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val s = p.getString("sensitivity", NORMAL).takeIf { it in SENSITIVITIES } ?: NORMAL
            val e = p.getStringSet("enabled", null)?.filter { it in ALL }?.toSet() ?: ALL
            val c = MonitorConfig(s, e)
            if (c != current) { current = c; version++ }
            return c
        }

        fun save(ctx: Context, c: MonitorConfig): MonitorConfig {
            val clean = MonitorConfig(
                c.sensitivity.takeIf { it in SENSITIVITIES } ?: NORMAL,
                c.enabled.filter { it in ALL }.toSet()
            )
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString("sensitivity", clean.sensitivity)
                .putStringSet("enabled", clean.enabled)
                .apply()
            if (clean != current) { current = clean; version++ }
            return clean
        }
    }

    fun toMap(): Map<String, Any?> = mapOf("sensitivity" to sensitivity, "enabled" to enabled.toList().sorted())
}
