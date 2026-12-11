package app.roomy.core

import java.math.BigDecimal
import java.math.RoundingMode

/** Human-readable sizes in decimal units (what iOS and Android show in Settings). */
object Format {
    private val units = listOf("bytes", "KB", "MB", "GB", "TB")

    fun bytes(n: Long): String {
        require(n >= 0) { "Negative size" }
        if (n < 1000) return if (n == 1L) "1 byte" else "$n bytes"
        var value = BigDecimal(n)
        var unit = 0
        while (value >= BigDecimal(1000) && unit < units.lastIndex) { value = value.divide(BigDecimal(1000)); unit++ }
        val scale = if (value < BigDecimal(10)) 1 else 0
        var rounded = value.setScale(scale, RoundingMode.HALF_UP)
        if (rounded >= BigDecimal(1000) && unit < units.lastIndex) { unit++; rounded = BigDecimal(1).setScale(1) }
        return "${rounded.stripTrailingZeros().toPlainString()} ${units[unit]}"
    }
}
