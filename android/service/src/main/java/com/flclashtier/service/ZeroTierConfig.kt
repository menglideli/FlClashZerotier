package com.flclashtier.service

import com.google.gson.JsonElement
import com.google.gson.JsonObject
import com.google.gson.JsonParser
import java.io.File

internal object ZeroTierConfig {
    private const val CONFIG_FILE_NAME = "zerotier.json"
    private const val ROUTE_MODE_CLASH = "clash"

    fun isKeepAliveRequired(homeDir: File): Boolean {
        val configFile = File(homeDir, CONFIG_FILE_NAME)
        if (!configFile.isFile) return false
        val content = runCatching { configFile.readText() }.getOrNull() ?: return false
        val root = runCatching { JsonParser.parseString(content) }.getOrNull() ?: return false
        if (!root.isJsonObject) return false
        val config = root.asJsonObject
        if (!hasNetworkId(config)) return false
        return !isClashRouteMode(config.get("route-mode"))
    }

    private fun hasNetworkId(config: JsonObject): Boolean {
        val multi = config.get("network-ids")
        if (multi != null && multi.isJsonArray) {
            if (multi.asJsonArray.any { it.normalizedId() != null }) return true
        } else if (multi.normalizedId() != null) {
            return true
        }
        return config.get("network-id").normalizedId() != null
    }

    private fun JsonElement?.normalizedId(): String? {
        if (this == null || isJsonNull || !isJsonPrimitive) return null
        val primitive = asJsonPrimitive
        if (!primitive.isString && !primitive.isNumber) return null
        return primitive.asString.trim().lowercase().ifEmpty { null }
    }

    private fun isClashRouteMode(element: JsonElement?): Boolean {
        if (element == null || element.isJsonNull || !element.isJsonPrimitive) return false
        val routeMode = element.asJsonPrimitive.asString.trim().lowercase()
        return routeMode == ROUTE_MODE_CLASH
    }
}
