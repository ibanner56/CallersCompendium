package org.callerscompendium.compendiumApp

import java.io.File
import java.io.FileOutputStream
import java.io.InputStream

// The decision logic behind MainActivity's share intake, kept free of any
// Android framework type so the JVM unit tests in src/test can exercise it
// directly (post-audit finding platform-7). MainActivity only adapts Intent,
// Uri, ContentResolver and MethodChannel onto the seams below.

/** Outcome of staging an incoming file. */
internal sealed class StagedCopy {
    class Copied(val path: String) : StagedCopy()
    object TooLarge : StagedCopy()
    object Failed : StagedCopy()
}

/**
 * Copies an incoming file into [dir], refusing to write more than [maxBytes] —
 * or, for a file whose first bytes open a full backup's envelope
 * ([startsWithBackupEnvelope]), more than [backupMaxBytes], so Dart can name it
 * a backup and send the user to Restore rather than call it too large.
 *
 * The copy is counted as it streams, so a source that under-reports (or does
 * not report) its length is still bounded, and the partial file is deleted on
 * rejection or error. [StagedCopy.Failed] on any other error (intake then
 * simply does nothing — the native side never crashes the app).
 */
internal class IncomingFileStager(
    private val maxBytes: Long = MAX_INCOMING_BYTES,
    private val backupMaxBytes: Long = MAX_BACKUP_BYTES,
    private val bufferBytes: Int = COPY_BUFFER_BYTES,
    private val nanoTime: () -> Long = System::nanoTime,
) {
    /**
     * Stages the stream [open] returns under [dir]. [lastPathSegment] is the
     * source URI's last path segment, used for the copy's file name (after its
     * last `/`), or `bundle.json` when there is none. [open] returning `null`
     * is [StagedCopy.Failed]; so is it throwing.
     */
    fun stage(dir: File, lastPathSegment: String?, open: () -> InputStream?): StagedCopy {
        val name = lastPathSegment?.substringAfterLast('/') ?: "bundle.json"
        val dest = File(dir, "${nanoTime()}-$name")
        return try {
            dir.mkdirs()
            val input = open() ?: return StagedCopy.Failed
            var tooLarge = false
            input.use {
                FileOutputStream(dest).use { output ->
                    val buffer = ByteArray(bufferBytes)
                    val head = ByteArray(BACKUP_SNIFF_BYTES)
                    var headLength = 0
                    var total = 0L
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        if (headLength < head.size) {
                            val take = minOf(read, head.size - headLength)
                            System.arraycopy(buffer, 0, head, headLength, take)
                            headLength += take
                        }
                        total += read
                        val limit = if (total > maxBytes &&
                            startsWithBackupEnvelope(head, headLength)
                        ) {
                            backupMaxBytes
                        } else {
                            maxBytes
                        }
                        if (total > limit) {
                            tooLarge = true
                            break
                        }
                        output.write(buffer, 0, read)
                    }
                }
            }
            if (tooLarge) {
                deleteStagedCopy(dest.absolutePath)
                StagedCopy.TooLarge
            } else {
                StagedCopy.Copied(dest.absolutePath)
            }
        } catch (e: Exception) {
            deleteStagedCopy(dest.absolutePath)
            StagedCopy.Failed
        }
    }

    companion object {
        /** Must equal `kMaxIncomingArchiveBytes` in
         * `lib/src/data/archive_intake_service.dart` (25 MiB); a Dart test
         * (`incoming_native_limits_test.dart`) fails if they drift. */
        const val MAX_INCOMING_BYTES = 26214400L

        /** Must equal `kMaxBackupFileBytes` in `lib/src/data/backup_io.dart`
         * (50 MiB): how far a full backup is staged, so Dart can name it a
         * backup; pinned by the same Dart test. */
        const val MAX_BACKUP_BYTES = 52428800L

        /** Must equal `kBackupEnvelopeSniffBytes` in
         * `lib/src/data/import_io.dart`; pinned by the same Dart test. */
        const val BACKUP_SNIFF_BYTES = 1024
        const val COPY_BUFFER_BYTES = 8192
    }
}

private val BACKUP_ENVELOPE_KEY = "\"backupContainer\"".toByteArray(Charsets.US_ASCII)

/**
 * Whether the first [length] bytes of [head] open a full backup's envelope:
 * optional JSON whitespace, `{`, `"backupContainer"` as the first key, then
 * `:`. The same rule as `startsWithBackupEnvelope` in
 * `lib/src/data/import_io.dart`, which decides what the user is told; this
 * copy only decides how far a file is staged.
 */
internal fun startsWithBackupEnvelope(head: ByteArray, length: Int): Boolean {
    val end = minOf(length, head.size)
    fun skipSpace(from: Int): Int {
        var i = from
        while (i < end) {
            val b = head[i].toInt()
            if (b != 0x20 && b != 0x09 && b != 0x0A && b != 0x0D) break
            i++
        }
        return i
    }
    var i = skipSpace(0)
    if (i >= end || head[i] != '{'.code.toByte()) return false
    i = skipSpace(i + 1)
    if (i + BACKUP_ENVELOPE_KEY.size > end) return false
    for (b in BACKUP_ENVELOPE_KEY) {
        if (head[i++] != b) return false
    }
    i = skipSpace(i)
    return i < end && head[i] == ':'.code.toByte()
}

/** Deletes a staged copy, swallowing any error: a failed cleanup must not
 * crash the activity while handling an already-failed or superseded share. */
internal fun deleteStagedCopy(path: String) {
    try {
        val file = File(path)
        if (file.exists()) file.delete()
    } catch (_: Exception) {
        // See above.
    }
}

/**
 * Routes staged payloads to Dart: cold-start (pulled once by `getInitialFile`
 * / `getInitialUrl`) versus warm (pushed as `fileOpened` / `urlShared`).
 *
 * Before Dart pulls the cold-start payload, an incoming payload is the launch
 * payload and is retained for the pull; after it, an incoming payload is a warm
 * event pushed through [push] — so exactly one import happens per payload,
 * never a cold/warm double. [push] receives the method name and its argument.
 *
 * Its state lives as long as one activity instance. An instance Android
 * re-creates gets a new router, so MainActivity keeps the original launch
 * intent away from it (LaunchIntentPolicy.kt); otherwise that intent would
 * route as a launch payload a second time.
 */
internal class IncomingPayloadRouter(
    private val push: (method: String, argument: Any) -> Unit,
    private val discardStagedCopy: (String) -> Unit = ::deleteStagedCopy,
) {
    /** Path captured from a launch (cold-start) intent, consumed once by the
     * `getInitialFile` pull. */
    private var pendingInitialPath: String? = null

    /** Set when a launch (cold-start) file was refused as over the size cap.
     * Consumed by the `getInitialFile` pull only when no staged path is pending,
     * so a rejection never displaces a file that was staged successfully. */
    private var pendingInitialTooLarge = false

    /** URL captured from a launch (cold-start) intent, consumed once by the
     * `getInitialUrl` pull. */
    private var pendingInitialUrl: String? = null

    /** Set once Dart pulls the cold-start payload (either pull). */
    private var initialPayloadPulled = false

    /** The `getInitialFile` reply: the staged-file payload, else the
     * `tooLarge` payload, else `null`. Consumes both, and marks the cold-start
     * payload pulled. */
    fun pullInitialFile(): Map<String, Any>? {
        val path = pendingInitialPath
        val tooLarge = pendingInitialTooLarge
        pendingInitialPath = null
        pendingInitialTooLarge = false
        initialPayloadPulled = true
        return when {
            path != null -> filePayload(path)
            tooLarge -> tooLargePayload()
            else -> null
        }
    }

    /** The `getInitialUrl` reply. Consumes it, and marks the cold-start
     * payload pulled. */
    fun pullInitialUrl(): String? {
        val url = pendingInitialUrl
        pendingInitialUrl = null
        initialPayloadPulled = true
        return url
    }

    /** A `text/plain` share's `EXTRA_TEXT` (issue #343), or a dance link from
     * a `VIEW` of a `ccdance:` URI (issue #2335), forwarded trimmed but
     * otherwise verbatim; blank or absent text is ignored. */
    fun onSharedText(rawText: String?) {
        val text = rawText?.trim()
        if (text.isNullOrEmpty()) return
        if (initialPayloadPulled) {
            push("urlShared", text)
        } else {
            pendingInitialUrl = text
        }
    }

    /** The outcome of staging a shared or opened file. */
    fun onFileStaged(staged: StagedCopy) {
        if (staged is StagedCopy.TooLarge) {
            // Nothing was kept; tell Dart so the user sees the size rejection
            // instead of a share that silently does nothing.
            if (initialPayloadPulled) {
                push("fileOpened", tooLargePayload())
            } else {
                pendingInitialTooLarge = true
            }
            return
        }
        val path = (staged as? StagedCopy.Copied)?.path ?: return
        if (initialPayloadPulled) {
            push("fileOpened", filePayload(path))
        } else {
            // A newer launch file supersedes an unpulled one; the older copy
            // would otherwise never be cleaned up.
            pendingInitialPath?.let(discardStagedCopy)
            pendingInitialPath = path
            pendingInitialTooLarge = false
        }
    }

    companion object {
        fun filePayload(path: String): Map<String, Any> =
            mapOf("path" to path, "appOwned" to true)

        fun tooLargePayload(): Map<String, Any> =
            mapOf("rejected" to "tooLarge")
    }
}

/** The dance-link scheme (issue #2335). Must match `danceLinkPrefix` in
 * `lib/src/export/dance_code.dart` and the BROWSABLE filter in
 * AndroidManifest.xml. */
internal const val DANCE_LINK_SCHEME = "ccdance"

/** The dance link an intent carries, verbatim, or `null` when it is not an
 * `ACTION_VIEW` of a `ccdance:` URI. A scheme is case-insensitive. Takes the
 * intent's parts rather than the Intent so JVM tests can call it; Dart caps
 * and validates the link, so nothing else about it is read here. */
internal fun danceLinkOf(action: String?, scheme: String?, dataString: String?): String? {
    if (action != "android.intent.action.VIEW") return null
    if (!DANCE_LINK_SCHEME.equals(scheme, ignoreCase = true)) return null
    return dataString?.takeIf { it.isNotBlank() }
}
