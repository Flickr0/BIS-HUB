package com.example.bis_alazhar.focus

import io.flutter.plugin.common.EventChannel

object FocusBlockerBridge {
  @Volatile
  var eventSink: EventChannel.EventSink? = null

  fun emitBlocked(packageName: String) {
    eventSink?.success(
      mapOf(
        "package" to packageName,
        "timestamp" to System.currentTimeMillis()
      )
    )
  }
}
