package app.roomy.core

import kotlinx.serialization.json.*
import java.io.File
import kotlin.test.*

/** Runs the shared JSON test vectors that the Swift port also runs, so both apps behave the same. */
class VectorTests {
    private fun load(name: String): JsonObject {
        val dir = System.getProperty("vectors.dir") ?: "../../shared/test-vectors"
        return Json.parseToJsonElement(File(dir, name).readText()).jsonObject
    }
    private val JsonElement.s get() = jsonPrimitive.content
    private val JsonElement.l get() = jsonPrimitive.long
    private val JsonElement.d get() = jsonPrimitive.double

    @Test fun screenshotClassify() {
        for (c in load("screenshots.json")["classify"]!!.jsonArray.map { it.jsonObject }) {
            assertEquals(ScreenshotRules.Kind.valueOf(c["kind"]!!.s), ScreenshotRules.classify(c["text"]!!.s), c["text"]!!.s)
        }
    }

    @Test fun screenshotExpiry() {
        for (c in load("screenshots.json")["expired"]!!.jsonArray.map { it.jsonObject }) {
            val kind = ScreenshotRules.Kind.valueOf(c["kind"]!!.s)
            assertEquals(c["expired"]!!.jsonPrimitive.boolean, ScreenshotRules.isExpired(kind, c["createdAt"]!!.l, c["now"]!!.l), c.toString())
        }
    }

    @Test fun cloudSavings() {
        for (c in load("cloud.json")["cases"]!!.jsonArray.map { it.jsonObject }) {
            val plans = if (c["plans"]!!.s == "ICLOUD") CloudPlans.ICLOUD else CloudPlans.GOOGLE_ONE
            val got = CloudPlans.saving(c["used"]!!.l, c["freed"]!!.l, plans)
            val exp = c["expected"]!!
            if (exp is JsonNull) assertNull(got, c.toString()) else {
                val e = exp.jsonObject
                assertNotNull(got, c.toString())
                assertEquals(e["before"]!!.s, got.before.name)
                assertEquals(e["after"]!!.s, got.after.name)
                assertEquals(e["centsPerYear"]!!.jsonPrimitive.int, got.usdCentsPerYear)
            }
        }
    }

    @Test fun formatBytes() {
        for (c in load("format.json")["cases"]!!.jsonArray.map { it.jsonObject }) {
            assertEquals(c["s"]!!.s, Format.bytes(c["n"]!!.l), "n=${c["n"]}")
        }
    }

    @Test fun clustering() {
        for (c in load("clustering.json")["cases"]!!.jsonArray.map { it.jsonObject }) {
            val items = c["items"]!!.jsonArray.map { val a = it.jsonArray; Clusterable(a[0].s, a[1].l) }
            val pairs = c["similar"]!!.jsonArray.map { val a = it.jsonArray; setOf(a[0].s, a[1].s) }.toSet()
            val got = clusterSimilar(items, c["maxGap"]!!.l) { x, y -> setOf(x, y) in pairs }
            val exp = c["expected"]!!.jsonArray.map { g -> g.jsonArray.map { it.s } }
            assertEquals(exp, got, c["name"]!!.s)
        }
    }

    @Test fun bestShot() {
        for (c in load("bestshot.json")["cases"]!!.jsonArray.map { it.jsonObject }) {
            val group = c["group"]!!.jsonArray.map { it.jsonObject }.map { p ->
                BestShot.Candidate(
                    MediaItem(
                        id = p["id"]!!.s, kind = MediaItem.Kind.PHOTO, bytes = 1, createdAtEpochSec = p["t"]!!.l,
                        width = p["w"]!!.jsonPrimitive.int, height = p["h"]!!.jsonPrimitive.int,
                        isFavorite = p["favorite"]?.jsonPrimitive?.boolean ?: false,
                    ),
                    QualitySignals(sharpness = p["sharpness"]!!.d, aesthetics = p["aesthetics"]?.d, eyesOpen = p["eyes"]?.d),
                )
            }
            val r = BestShot.pick(group)
            assertEquals(c["keep"]!!.s, r.keepId, c["name"]!!.s)
            assertEquals(c["delete"]!!.jsonArray.map { it.s }, r.deleteIds, c["name"]!!.s)
        }
    }
}
