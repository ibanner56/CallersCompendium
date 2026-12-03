package org.callerscompendium.compendiumApp

/**
 * Whether MainActivity should route the intent it was created with to Dart
 * (audit finding E2-05), kept free of Android types so a JVM test can cover
 * every case.
 *
 * Android hands a re-created activity the intent it was first launched
 * with. Routing it again would re-open a payload the user already dealt with:
 * a dance link would bring the import review back for a dance they had already
 * imported or discarded. So the launch intent counts only when the activity
 * starts fresh:
 *
 * - [restoredFromSavedState]: `onCreate` got a non-null saved-instance
 *   `Bundle`. This is the activity coming back after its process died in the
 *   background and the user returned through Recents, or after "Don't keep
 *   activities", or any other re-creation.
 * - [launchedFromHistory]: the intent carries
 *   `Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY`. This is a task reopened
 *   from Recents with no saved state to restore: its activity had finished,
 *   or the device rebooted.
 *
 * The cost: the native side cannot tell a payload the user dealt with from one
 * they had not decided on yet. If the activity is re-created while the import
 * review is still open, the review does not come back; opening the link or
 * share again does. Nothing is lost, because nothing is written until the user
 * imports.
 *
 * A new intent delivered to a live activity (`onNewIntent`) is always a fresh
 * request and does not go through this check.
 */
internal fun shouldHandleLaunchIntent(
    restoredFromSavedState: Boolean,
    launchedFromHistory: Boolean,
): Boolean = !restoredFromSavedState && !launchedFromHistory
