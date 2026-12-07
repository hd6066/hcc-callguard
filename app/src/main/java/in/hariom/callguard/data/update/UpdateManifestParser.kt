package `in`.hariom.callguard.data.update

import `in`.hariom.callguard.domain.update.AppUpdateInfo
import org.json.JSONException
import org.json.JSONObject

object UpdateManifestParser {

    private val SHA256_PATTERN = Regex("^[0-9a-fA-F]{64}$")

    /** Returns null for anything that is not a complete, trustworthy update description. */
    fun parse(json: String): AppUpdateInfo? = try {
        val root = JSONObject(json)
        val versionCode = root.getLong("versionCode")
        val versionName = root.getString("versionName")
        val apkUrl = root.getString("apkUrl")
        val sha256 = root.getString("sha256")
        val notes = root.optString("notes", "")

        val valid = versionCode > 0 &&
            versionName.isNotBlank() &&
            apkUrl.startsWith(UpdateConfig.ALLOWED_APK_PREFIX) &&
            SHA256_PATTERN.matches(sha256)

        if (valid) {
            AppUpdateInfo(versionCode, versionName, apkUrl, sha256.lowercase(), notes)
        } else {
            null
        }
    } catch (error: JSONException) {
        null
    }
}
