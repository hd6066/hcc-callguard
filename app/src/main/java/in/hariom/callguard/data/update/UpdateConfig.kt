package `in`.hariom.callguard.data.update

object UpdateConfig {
    /** The newest published release always serves this file. */
    const val MANIFEST_URL =
        "https://github.com/hd6066/hcc-callguard/releases/latest/download/update.json"

    /** Downloads are accepted only from this repository's releases. */
    const val ALLOWED_APK_PREFIX = "https://github.com/hd6066/hcc-callguard/releases/download/"

    const val MAX_MANIFEST_BYTES = 64 * 1024
}
