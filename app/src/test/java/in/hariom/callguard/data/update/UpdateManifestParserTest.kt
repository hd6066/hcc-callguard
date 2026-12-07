package `in`.hariom.callguard.data.update

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

class UpdateManifestParserTest {

    private val sha = "a".repeat(64)
    private val url = "https://github.com/hd6066/hcc-callguard/releases/download/v0.5.1/hcc-callguard.apk"

    private fun json(
        versionCode: String = "7",
        apkUrl: String = url,
        sha256: String = sha
    ) = """
        {"versionCode": $versionCode, "versionName": "0.5.1",
         "apkUrl": "$apkUrl", "sha256": "$sha256", "notes": "Fixes"}
    """.trimIndent()

    @Test
    fun validManifest_isParsed() {
        val info = UpdateManifestParser.parse(json())
        assertNotNull(info)
        assertEquals(7L, info!!.versionCode)
        assertEquals("0.5.1", info.versionName)
        assertEquals("Fixes", info.notes)
    }

    @Test
    fun sha256_isLowercased() {
        val info = UpdateManifestParser.parse(json(sha256 = "A".repeat(64)))
        assertEquals("a".repeat(64), info!!.sha256)
    }

    @Test
    fun downloadFromAnotherHost_isRejected() {
        assertNull(UpdateManifestParser.parse(json(apkUrl = "https://example.com/hcc-callguard.apk")))
        assertNull(
            UpdateManifestParser.parse(
                json(apkUrl = "http://github.com/hd6066/hcc-callguard/releases/download/v1/a.apk")
            )
        )
    }

    @Test
    fun badChecksum_isRejected() {
        assertNull(UpdateManifestParser.parse(json(sha256 = "abc")))
        assertNull(UpdateManifestParser.parse(json(sha256 = "z".repeat(64))))
    }

    @Test
    fun zeroOrMissingVersion_isRejected() {
        assertNull(UpdateManifestParser.parse(json(versionCode = "0")))
        assertNull(UpdateManifestParser.parse("""{"versionName": "1", "apkUrl": "$url", "sha256": "$sha"}"""))
    }

    @Test
    fun garbage_isRejected() {
        assertNull(UpdateManifestParser.parse("not json"))
        assertNull(UpdateManifestParser.parse(""))
    }
}
