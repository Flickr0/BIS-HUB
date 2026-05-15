package com.example.bis_alazhar.focus

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.util.Base64
import java.io.ByteArrayOutputStream

object FocusBlockerPackages {
  fun getLaunchableApps(context: Context): List<Map<String, Any?>> {
    val pm = context.packageManager
    val intent = Intent(Intent.ACTION_MAIN, null).apply {
      addCategory(Intent.CATEGORY_LAUNCHER)
    }
    val resolveInfos = pm.queryIntentActivities(intent, 0)
    val results = ArrayList<Map<String, Any?>>(resolveInfos.size)

    for (info in resolveInfos) {
      val packageName = info.activityInfo.packageName
      val label = info.loadLabel(pm)?.toString() ?: packageName
      val icon = info.loadIcon(pm)
      val encodedIcon = drawableToBase64(icon)
      results.add(
        mapOf(
          "package" to packageName,
          "label" to label,
          "icon" to encodedIcon
        )
      )
    }
    results.sortBy { (it["label"] as? String)?.lowercase() ?: "" }
    return results
  }

  private fun drawableToBase64(drawable: Drawable?): String? {
    if (drawable == null) return null
    val bitmap = drawableToBitmap(drawable)
    val output = ByteArrayOutputStream()
    bitmap.compress(Bitmap.CompressFormat.PNG, 100, output)
    return Base64.encodeToString(output.toByteArray(), Base64.NO_WRAP)
  }

  private fun drawableToBitmap(drawable: Drawable): Bitmap {
    if (drawable is BitmapDrawable && drawable.bitmap != null) {
      return drawable.bitmap
    }
    val size = 64
    val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bitmap)
    drawable.setBounds(0, 0, size, size)
    drawable.draw(canvas)
    return bitmap
  }
}
