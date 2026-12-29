package com.flclashtier

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class OfficeSessionTest {
    private val session = OfficeSession(setOf("mail", "calendar"))

    @Test
    fun pausesOnlyForSelectedApps() {
        session.foregroundChanged("browser", true, 10)
        assertFalse(session.shouldPause(10))
        session.foregroundChanged("mail", true, 20)
        assertTrue(session.shouldPause(20))
        assertTrue(session.shouldPause(5_000))
    }

    @Test
    fun toleratesActivityHandoffsAndRapidAppSwitching() {
        session.foregroundChanged("mail", true, 10)
        session.foregroundChanged("mail", false, 20)
        assertTrue(session.shouldPause(1_519))
        session.foregroundChanged("calendar", true, 1_519)
        session.foregroundChanged("mail", false, 1_520)
        assertTrue(session.shouldPause(3_500))
        session.foregroundChanged("launcher", true, 4_000)
        assertTrue(session.shouldPause(5_499))
        assertFalse(session.shouldPause(5_500))
    }

    @Test
    fun resumesWithoutAnotherForegroundEventAndIgnoresUnrelatedPauses() {
        session.foregroundChanged("mail", true, 10)
        session.foregroundChanged("browser", false, 20)
        assertTrue(session.shouldPause(3_000))
        session.foregroundChanged("mail", false, 3_100)
        assertFalse(session.shouldPause(4_600))
    }
}
