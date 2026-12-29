package com.todone.habit

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val HEALTH_CHANNEL = "com.todone.habit/health_connect"
        private const val HEALTH_CONNECT_PACKAGE = "com.google.android.apps.healthdata"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HEALTH_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isAvailable" -> {
                        val available = isHealthConnectAvailable()
                        result.success(available)
                    }
                    "openHealthConnectSettings" -> {
                        val opened = openHealthConnectSettings()
                        result.success(opened)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun isHealthConnectAvailable(): Boolean {
        // Android 14+ (API 34+) ships Health Connect as a framework module; Android 13- uses APK
        if (Build.VERSION.SDK_INT >= 34) return true
        return try {
            packageManager.getPackageInfo(HEALTH_CONNECT_PACKAGE, 0)
            true
        } catch (_: PackageManager.NameNotFoundException) {
            false
        }
    }

    private fun openHealthConnectSettings(): Boolean {
        return try {
            val hcIntent = Intent("androidx.health.ACTION_HEALTH_CONNECT_SETTINGS").apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (hcIntent.resolveActivity(packageManager) != null) {
                startActivity(hcIntent)
                true
            } else {
                val marketIntent = Intent(
                    Intent.ACTION_VIEW,
                    Uri.parse("market://details?id=$HEALTH_CONNECT_PACKAGE")
                ).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(marketIntent)
                true
            }
        } catch (_: Exception) {
            false
        }
    }
}
