package org.callerscompendium.compendiumApp

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

/**
 * Receive-side share import (issues #298 + #343): forwards an incoming shared
 * payload to the Dart intake over the
 * `is.banner.callerscompendium/incoming_files` channel. Two payload kinds:
 *
 * - **File** (#298): a shared CompendiumArchive `.json` bundle (AirDrop-style
 *   share / "Open with"). The native side copies it into the app's private
 *   cache and hands Dart an ownership-marked payload containing the path of
 *   that copy.
 * - **URL** (#343): a web page URL shared as `text/plain` from a browser (an
 *   `ACTION_SEND` with `EXTRA_TEXT`). The native side hands Dart the **raw URL
 *   string** verbatim.
 * - **Dance link** (#2335): an `ACTION_VIEW` of a `ccdance:` URI, from a camera
 *   app that read a dance's QR code. Handed to Dart verbatim, like a URL.
 *
 * The intent the activity was **created** with is routed only on a fresh
 * launch: an activity Android re-creates (after its process died in the
 * background, say) is handed its original launch intent again, and routing it
 * would re-open a payload the user already imported or discarded (audit
 * finding E2-05; the rule is in LaunchIntentPolicy.kt). A new intent delivered
 * to the running activity (`onNewIntent`) is always routed.
 *
 * The native side never parses, trusts, or interprets a payload — Dart owns all
 * validation and import (the file, via `ArchiveIntakeService`, the URL, via
 * `validateSharedContraDbProgramUrl`, and the dance link, via
 * `validateDanceLink`, are all untrusted input).
 *
 * It also answers the `is.banner.callerscompendium/no_backup` channel, which
 * keeps the marker Dart's `restored_copy_check.dart` uses to recognise a
 * library restored from a device backup (sync-spec §3.3), through
 * NoBackupMarker.kt.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "is.banner.callerscompendium/incoming_files"
    private val noBackupChannelName = "is.banner.callerscompendium/no_backup"
    private var channel: MethodChannel? = null

    // The size cap, the copy, and the cold-start vs warm routing live in
    // IncomingFileStager.kt, free of Android types so src/test can unit-test
    // them; this Activity only adapts Intent, Uri and MethodChannel onto them.
    private val stager = IncomingFileStager()
    private val router = IncomingPayloadRouter(
        push = { method, argument -> channel?.invokeMethod(method, argument) },
    )

    // Whether onCreate got saved state, captured before super.onCreate, which
    // is what calls configureFlutterEngine.
    private var restoredFromSavedState = false

    override fun onCreate(savedInstanceState: Bundle?) {
        restoredFromSavedState = savedInstanceState != null
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val methodChannel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialFile" -> result.success(router.pullInitialFile())
                "getInitialUrl" -> result.success(router.pullInitialUrl())
                else -> result.notImplemented()
            }
        }
        channel = methodChannel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, noBackupChannelName)
            .setMethodCallHandler { call, result ->
                val marker = NoBackupMarker(noBackupFilesDir)
                try {
                    when (call.method) {
                        "markerExists" -> result.success(marker.exists())
                        "writeMarker" -> {
                            marker.write()
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: IOException) {
                    result.error("io", e.message, null)
                } catch (e: SecurityException) {
                    result.error("io", e.message, null)
                }
            }
        // The intent that launched the activity may carry a payload to open,
        // unless this is a re-creation handing back the original launch intent
        // (audit finding E2-05).
        val launch = intent
        val launchedFromHistory = launch != null &&
            (launch.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        if (shouldHandleLaunchIntent(restoredFromSavedState, launchedFromHistory)) {
            handleIntent(launch)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent?) {
        if (intent == null) return
        // A text/plain share (issue #343): the URL rides in EXTRA_TEXT, not
        // EXTRA_STREAM. Handle it before the file path so a browser share isn't
        // mistaken for a file. The native side forwards the raw string verbatim;
        // Dart validates it as untrusted input.
        if (intent.action == Intent.ACTION_SEND && intent.type == "text/plain") {
            router.onSharedText(intent.getStringExtra(Intent.EXTRA_TEXT))
            return
        }
        // A dance link (issue #2335), opened from a camera app's QR-code
        // banner, Google Lens or a browser. It goes to Dart as a shared URL,
        // verbatim, and never reaches the file path below: a ccdance: URI has
        // no content to open.
        val danceLink = danceLinkOf(intent.action, intent.data?.scheme, intent.dataString)
        if (danceLink != null) {
            router.onSharedText(danceLink)
            return
        }
        val uri: Uri? = when (intent.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND -> intent.getParcelableExtra(Intent.EXTRA_STREAM)
            else -> null
        }
        if (uri == null) return
        router.onFileStaged(copyToCache(uri))
    }

    /** Copies the content of [uri] into the private `incoming_share` cache
     * directory, through [IncomingFileStager] (which holds the size cap and
     * the cleanup). */
    private fun copyToCache(uri: Uri): StagedCopy =
        stager.stage(File(cacheDir, "incoming_share"), uri.lastPathSegment) {
            contentResolver.openInputStream(uri)
        }
}
