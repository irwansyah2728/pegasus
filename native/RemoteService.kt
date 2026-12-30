package com.example.pegasus

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.graphics.Path
import android.util.DisplayMetrics
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent

/** Menjalankan ketukan dan usapan yang dikirim laptop. */
class RemoteService : AccessibilityService() {
    companion object {
        var instance: RemoteService? = null
    }

    override fun onServiceConnected() {
        instance = this
    }

    override fun onDestroy() {
        instance = null
        super.onDestroy()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {}

    override fun onInterrupt() {}

    /** Posisi x dan y berupa pecahan 0..1 dari layar. */
    fun gesture(x1: Double, y1: Double, x2: Double, y2: Double, ms: Long) {
        val size = DisplayMetrics()
        @Suppress("DEPRECATION")
        getSystemService(WindowManager::class.java).defaultDisplay.getRealMetrics(size)
        fun px(v: Double, max: Int) = (v * max).toFloat().coerceIn(0f, max - 1f)

        val path = Path()
        path.moveTo(px(x1, size.widthPixels), px(y1, size.heightPixels))
        path.lineTo(px(x2, size.widthPixels), px(y2, size.heightPixels))
        val stroke = GestureDescription.StrokeDescription(path, 0, ms.coerceIn(1, 1500))
        dispatchGesture(GestureDescription.Builder().addStroke(stroke).build(), null, null)
    }
}
