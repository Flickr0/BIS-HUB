package com.example.bis_alazhar.focus

import android.content.Context

object FocusBlockerPrefs {
  private const val PREFS = "focus_blocker_prefs"
  private const val KEY_ACTIVE = "active"
  private const val KEY_BLOCKED = "blocked_packages"
  private const val KEY_LAST_BLOCKED = "last_blocked"

  private fun prefs(context: Context) =
    context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

  fun isActive(context: Context): Boolean =
    prefs(context).getBoolean(KEY_ACTIVE, false)

  fun setActive(context: Context, active: Boolean) {
    prefs(context).edit().putBoolean(KEY_ACTIVE, active).apply()
  }


  fun blockedPackages(context: Context): Set<String> =
    prefs(context).getStringSet(KEY_BLOCKED, emptySet()) ?: emptySet()

  fun setBlockedPackages(context: Context, packages: Set<String>) {
    prefs(context).edit().putStringSet(KEY_BLOCKED, packages).apply()
  }

  fun setLastBlocked(context: Context, packageName: String) {
    prefs(context).edit().putString(KEY_LAST_BLOCKED, packageName).apply()
  }

  fun consumeLastBlocked(context: Context): String? {
    val prefs = prefs(context)
    val last = prefs.getString(KEY_LAST_BLOCKED, null)
    if (last != null) {
      prefs.edit().remove(KEY_LAST_BLOCKED).apply()
    }
    return last
  }

}
