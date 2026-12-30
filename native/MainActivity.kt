package com.example.pegasus

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pegasus/share")
            .setMethodCallHandler { call, result ->
                val service = Intent(this, ShareService::class.java)
                when (call.method) {
                    "start" -> {
                        // Jawab setelah service benar-benar jalan.
                        ShareService.onStarted = { result.success(null) }
                        if (Build.VERSION.SDK_INT >= 26) startForegroundService(service)
                        else startService(service)
                    }
                    "stop" -> {
                        stopService(service)
                        result.success(null)
                    }
                    "controlOn" -> result.success(RemoteService.instance != null)
                    "openSettings" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        result.success(null)
                    }
                    "input" -> {
                        val remote = RemoteService.instance
                        if (remote != null) {
                            if (call.argument<String>("type") == "global") {
                                val action = when (call.argument<String>("action")) {
                                    "back" -> AccessibilityService.GLOBAL_ACTION_BACK
                                    "home" -> AccessibilityService.GLOBAL_ACTION_HOME
                                    "recents" -> AccessibilityService.GLOBAL_ACTION_RECENTS
                                    else -> null
                                }
                                if (action != null) remote.performGlobalAction(action)
                            } else {
                                remote.gesture(
                                    call.argument<Number>("x1")!!.toDouble(),
                                    call.argument<Number>("y1")!!.toDouble(),
                                    call.argument<Number>("x2")!!.toDouble(),
                                    call.argument<Number>("y2")!!.toDouble(),
                                    call.argument<Number>("ms")!!.toLong()
                                )
                            }
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
