package com.hvideo.padcontrol

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SYSTEM_SETTINGS_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                OPEN_WIFI_SETTINGS_METHOD -> openWifiSettings(result)
                GET_APP_VERSION_METHOD -> getAppVersion(result)
                else -> result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun getAppVersion(result: MethodChannel.Result) {
        try {
            val info = packageManager.getPackageInfo(packageName, 0)
            val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                info.longVersionCode
            } else {
                info.versionCode.toLong()
            }
            val versionName = info.versionName
            if (versionName.isNullOrBlank()) {
                result.error("APP_VERSION_UNAVAILABLE", "App version is missing.", null)
                return
            }
            result.success("$versionName+$versionCode")
        } catch (error: PackageManager.NameNotFoundException) {
            result.error("APP_VERSION_UNAVAILABLE", "Unable to read app version.", null)
        }
    }

    private fun openWifiSettings(result: MethodChannel.Result) {
        try {
            startActivity(Intent(Settings.ACTION_WIFI_SETTINGS))
            result.success(null)
        } catch (error: ActivityNotFoundException) {
            result.error(
                "WIFI_SETTINGS_UNAVAILABLE",
                "This device does not provide a Wi-Fi settings screen.",
                null,
            )
        } catch (error: SecurityException) {
            result.error(
                "WIFI_SETTINGS_DENIED",
                "The device blocked access to Wi-Fi settings.",
                null,
            )
        }
    }

    private companion object {
        const val SYSTEM_SETTINGS_CHANNEL =
            "com.hvideo.padcontrol/system_settings"
        const val OPEN_WIFI_SETTINGS_METHOD = "openWifiSettings"
        const val GET_APP_VERSION_METHOD = "getAppVersion"
    }
}
