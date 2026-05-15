package com.example.bis_alazhar.focus

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent

class FocusBlockerService : AccessibilityService() {
  private var lastPackage: String? = null
  private var lastBlockedAt: Long = 0

  override fun onServiceConnected() {
    super.onServiceConnected()
    isConnected = true
  }

  override fun onUnbind(intent: Intent?): Boolean {
    isConnected = false
    return super.onUnbind(intent)
  }

  override fun onDestroy() {
    isConnected = false
    super.onDestroy()
  }

  override fun onAccessibilityEvent(event: AccessibilityEvent?) {
    if (event == null) return
    if (event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
    if (!FocusBlockerPrefs.isActive(this)) return
    val packageName = event.packageName?.toString() ?: return
    if (packageName == applicationContext.packageName) return

    val blocked = FocusBlockerPrefs.blockedPackages(this)
    if (!blocked.contains(packageName)) return

    val now = SystemClock.elapsedRealtime()
    if (packageName == lastPackage && now - lastBlockedAt < 1500) return

    lastPackage = packageName
    lastBlockedAt = now
    FocusBlockerPrefs.setLastBlocked(this, packageName)
    FocusBlockerBridge.emitBlocked(packageName)

    val launchIntent = packageManager.getLaunchIntentForPackage(applicationContext.packageName)
    launchIntent?.addFlags(
      Intent.FLAG_ACTIVITY_NEW_TASK or
        Intent.FLAG_ACTIVITY_CLEAR_TOP or
        Intent.FLAG_ACTIVITY_SINGLE_TOP
    )
    launchIntent?.putExtra("blocked_app", packageName)
    if (launchIntent != null) {
      startActivity(launchIntent)
    }
  }

  override fun onInterrupt() {
    // No-op
  }

  companion object {
    @Volatile
    var isConnected: Boolean = false
  }
}
