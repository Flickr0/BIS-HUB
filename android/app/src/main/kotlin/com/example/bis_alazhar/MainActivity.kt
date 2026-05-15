package com.example.bis_alazhar

import android.content.Intent
import android.provider.Settings
import com.example.bis_alazhar.focus.FocusBlockerBridge
import com.example.bis_alazhar.focus.FocusBlockerPackages
import com.example.bis_alazhar.focus.FocusBlockerPrefs
import com.example.bis_alazhar.focus.FocusBlockerService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  private val methodChannelName = "focus_blocker/method"
  private val eventChannelName = "focus_blocker/events"

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)

    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "getInstalledApps" -> {
            Thread {
              val apps = FocusBlockerPackages.getLaunchableApps(this)
              runOnUiThread {
                result.success(apps)
              }
            }.start()
          }
          "setBlockedApps" -> {
            val raw = call.arguments as? List<*>
            val packages = raw?.mapNotNull { it as? String }?.toSet() ?: emptySet()
            FocusBlockerPrefs.setBlockedPackages(this, packages)
            result.success(true)
          }
          "setSessionActive" -> {
            val active = call.arguments as? Boolean ?: false
            FocusBlockerPrefs.setActive(this, active)
            result.success(true)
          }
          "isAccessibilityEnabled" -> {
            result.success(isAccessibilityEnabled())
          }
          "isAccessibilityConnected" -> {
            result.success(FocusBlockerService.isConnected)
          }
          "openAccessibilitySettings" -> {
            val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            result.success(true)
          }
          "consumeLastBlockedApp" -> {
            result.success(FocusBlockerPrefs.consumeLastBlocked(this))
          }
          else -> result.notImplemented()
        }
      }

    EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
      .setStreamHandler(
        object : EventChannel.StreamHandler {
          override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
            FocusBlockerBridge.eventSink = events
          }

          override fun onCancel(arguments: Any?) {
            FocusBlockerBridge.eventSink = null
          }
        }
      )

    handleIntent(intent)
  }

  override fun onNewIntent(intent: Intent) {
    super.onNewIntent(intent)
    setIntent(intent)
    handleIntent(intent)
  }

  private fun handleIntent(intent: Intent?) {
    val packageName = intent?.getStringExtra("blocked_app") ?: return
    FocusBlockerPrefs.setLastBlocked(this, packageName)
    FocusBlockerBridge.emitBlocked(packageName)
  }

  private fun isAccessibilityEnabled(): Boolean {
    val serviceId = "$packageName/${FocusBlockerService::class.java.canonicalName}"
    val enabled =
      Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
    return enabled?.contains(serviceId) == true
  }
}
