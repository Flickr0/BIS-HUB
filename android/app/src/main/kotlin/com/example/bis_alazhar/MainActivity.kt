package com.example.bis_alazhar

import android.os.Build
import android.os.Bundle
import android.view.Display
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    preferHighestRefreshRate()
  }

  override fun onResume() {
    super.onResume()
    preferHighestRefreshRate()
  }

  @Suppress("DEPRECATION")
  private fun preferHighestRefreshRate() {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return

    val currentDisplay: Display? =
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) display else windowManager.defaultDisplay

    val bestMode = currentDisplay
      ?.supportedModes
      ?.maxWithOrNull(
        compareBy<Display.Mode> { it.refreshRate }
          .thenBy { it.physicalWidth * it.physicalHeight }
      )
      ?: return

    val params = window.attributes
    var changed = false

    if (params.preferredDisplayModeId != bestMode.modeId) {
      params.preferredDisplayModeId = bestMode.modeId
      changed = true
    }

    if (params.preferredRefreshRate != bestMode.refreshRate) {
      params.preferredRefreshRate = bestMode.refreshRate
      changed = true
    }

    if (changed) {
      window.attributes = params
    }
  }
}
