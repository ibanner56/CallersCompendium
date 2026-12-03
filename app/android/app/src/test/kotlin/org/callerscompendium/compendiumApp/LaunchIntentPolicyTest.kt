package org.callerscompendium.compendiumApp

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** JVM tests for [shouldHandleLaunchIntent]: a re-created activity must not
 * re-open the payload it was first launched with (audit finding E2-05). */
class LaunchIntentPolicyTest {
    @Test
    fun `a fresh launch handles its intent`() {
        assertTrue(shouldHandleLaunchIntent(restoredFromSavedState = false, launchedFromHistory = false))
    }

    @Test
    fun `an activity re-created from saved state skips its launch intent`() {
        assertFalse(shouldHandleLaunchIntent(restoredFromSavedState = true, launchedFromHistory = false))
    }

    @Test
    fun `a launch from Recents with no saved state skips its launch intent`() {
        assertFalse(shouldHandleLaunchIntent(restoredFromSavedState = false, launchedFromHistory = true))
    }

    @Test
    fun `a re-created activity launched from history skips its launch intent`() {
        assertFalse(shouldHandleLaunchIntent(restoredFromSavedState = true, launchedFromHistory = true))
    }
}
