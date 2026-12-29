package com.flclashtier

import android.app.AppOpsManager
import android.app.KeyguardManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.os.PowerManager
import android.os.Process
import android.os.SystemClock
import com.flclashtier.common.GlobalState
import com.flclashtier.service.ServiceConfig
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive

internal object OfficeMode {
    private val context get() = GlobalState.application
    private val preferences by lazy { context.getSharedPreferences("office_mode", Context.MODE_PRIVATE) }
    private val packages get() = preferences.getStringSet("packages", emptySet()).orEmpty()
    private val enabled get() = preferences.getBoolean("enabled", false)

    @Suppress("DEPRECATION")
    private fun hasAccess(): Boolean = context.getSystemService(AppOpsManager::class.java)
        ?.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName) ==
        AppOpsManager.MODE_ALLOWED

    fun settings() = mapOf(
        "enabled" to enabled,
        "packages" to packages.toList(),
        "granted" to hasAccess(),
        "paused" to ServiceConfig.officePaused.value,
    )

    fun save(enable: Boolean, names: List<String>) {
        preferences.edit()
            .putBoolean("enabled", enable)
            .putStringSet("packages", names.toSet() - context.packageName)
            .apply()
        ServiceState.refreshOfficeMode()
    }

    fun selected(): Set<String> = if (enabled) packages else emptySet()

    suspend fun observe(selected: Set<String>, change: suspend (Boolean) -> Unit) {
        val usage = requireNotNull(context.getSystemService(UsageStatsManager::class.java))
        val power = requireNotNull(context.getSystemService(PowerManager::class.java))
        val keyguard = requireNotNull(context.getSystemService(KeyguardManager::class.java))
        val event = UsageEvents.Event()
        var session = OfficeSession(selected)
        var cursor = System.currentTimeMillis() - 60_000
        var paused = ServiceConfig.officePaused.value
        while (currentCoroutineContext().isActive) {
            val active = power.isInteractive && !keyguard.isKeyguardLocked && hasAccess()
            val end = System.currentTimeMillis() + 1
            if (active) {
                if (cursor > end || end - cursor > 60_000) {
                    session = OfficeSession(selected)
                    cursor = end - 60_000
                }
                val events = usage.queryEvents(cursor, end) ?: error("Usage events unavailable")
                while (events.hasNextEvent()) {
                    events.getNextEvent(event)
                    val resumed = event.eventType == UsageEvents.Event.ACTIVITY_RESUMED
                    if (resumed || event.eventType == UsageEvents.Event.ACTIVITY_PAUSED) {
                        cursor = event.timeStamp
                        session.foregroundChanged(
                            event.packageName ?: continue,
                            resumed,
                            SystemClock.elapsedRealtime() - (end - event.timeStamp).coerceAtLeast(0),
                        )
                    }
                }
                cursor = maxOf(cursor, end - 3000)
            } else {
                session = OfficeSession(selected)
                cursor = end - 60_000
            }
            val next = active && session.shouldPause(SystemClock.elapsedRealtime())
            if (paused != next) {
                change(next)
                paused = next
            }
            delay(if (active) 100L else 1000L)
        }
    }
}
