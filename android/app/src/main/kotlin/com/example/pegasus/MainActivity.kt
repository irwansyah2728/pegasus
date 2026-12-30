package com.example.pegasus

import android.content.Intent
import android.os.Build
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
                    else -> result.notImplemented()
                }
            }
    }
}
