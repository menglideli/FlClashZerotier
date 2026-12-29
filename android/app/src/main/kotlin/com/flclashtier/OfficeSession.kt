package com.flclashtier

internal class OfficeSession(private val packages: Set<String>) {
    private var foreground: String? = null
    private var resumeAt = 0L

    fun foregroundChanged(name: String, resumed: Boolean, now: Long) {
        if (resumed && name != "com.android.systemui") {
            if (foreground in packages && name !in packages) resumeAt = now + 1500
            foreground = name
        } else if (!resumed && foreground == name) {
            if (name in packages) resumeAt = now + 1500
            foreground = null
        }
    }

    fun shouldPause(now: Long): Boolean = foreground in packages || now < resumeAt
}
