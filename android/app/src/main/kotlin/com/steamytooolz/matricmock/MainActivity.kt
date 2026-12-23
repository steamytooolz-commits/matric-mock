package com.steamytooolz.matricmock

import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.content.pm.ApplicationInfo
import android.database.ContentObserver
import android.hardware.display.DisplayManager
import android.net.Uri
import android.os.Build
import android.os.Debug
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import android.view.KeyEvent
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Native security and proctoring bridge.
 *
 * Provides FLAG_SECURE, screenshot detection (ContentObserver + Android 14
 * ScreenCaptureCallback), overlay/multi-window/PiP/debugger/root signals and
 * volume-key reporting. No network, no analytics.
 */
class MainActivity : FlutterActivity() {

    private val channelName = "com.steamytooolz.matricmock/security"
    private var channel: MethodChannel? = null
    private var secureEnabled = false
    private var captureCallback: Any? = null
    private var screenshotObserver: ContentObserver? = null
    private var observerRegistered = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "setSecure" -> {
                    secureEnabled = call.arguments == true
                    applySecureFlag()
                    result.success(true)
                }
                "isSecure" -> result.success(secureEnabled)
                "startScreenshotDetection" -> {
                    startScreenshotDetection()
                    result.success(true)
                }
                "stopScreenshotDetection" -> {
                    stopScreenshotDetection()
                    result.success(true)
                }
                "isDebuggerAttached" -> result.success(Debug.isDebuggerConnected() || Debug.waitingForDebugger())
                "isRooted" -> result.success(isRooted())
                "isOverlayActive" -> result.success(canDrawOverlays())
                "isMultiWindow" -> result.success(isInMultiWindowMode)
                "isPictureInPicture" -> result.success(if (Build.VERSION.SDK_INT >= 26) isInPictureInPictureMode else false)
                "isEmulator" -> result.success(isEmulator())
                "deviceInfo" -> result.success(mapOf(
                    "model" to Build.MODEL,
                    "manufacturer" to Build.MANUFACTURER,
                    "sdk" to Build.VERSION.SDK_INT
                ))
                else -> result.notImplemented()
            }
        }
    }

    private fun applySecureFlag() {
        runOnUiThread {
            if (secureEnabled) {
                window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            }
        }
    }

    private fun emit(type: String, detail: String) {
        runOnUiThread { channel?.invokeMethod("nativeEvent", mapOf("type" to type, "detail" to detail)) }
    }

    private fun canDrawOverlays(): Boolean {
        return if (Build.VERSION.SDK_INT >= 23) Settings.canDrawOverlays(this) else false
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (secureEnabled && event.action == KeyEvent.ACTION_DOWN) {
            when (event.keyCode) {
                KeyEvent.KEYCODE_VOLUME_UP -> emit("volumeKey", "Volume up pressed")
                KeyEvent.KEYCODE_VOLUME_DOWN -> emit("volumeKey", "Volume down pressed")
            }
        }
        return super.dispatchKeyEvent(event)
    }

    private fun isRooted(): Boolean {
        val paths = arrayOf(
            "/system/app/Superuser.apk", "/sbin/su", "/system/bin/su", "/system/xbin/su",
            "/data/local/xbin/su", "/data/local/bin/su", "/system/sd/xbin/su",
            "/system/bin/failsafe/su", "/data/local/su", "/su/bin/su"
        )
        if (paths.any { File(it).exists() }) return true
        val tags = Build.TAGS ?: ""
        if (tags.contains("test-keys")) return true
        return try {
            val process = Runtime.getRuntime().exec(arrayOf("which", "su"))
            val out = process.inputStream.bufferedReader().readText().trim()
            out.isNotEmpty()
        } catch (e: Exception) {
            false
        }
    }

    private fun isEmulator(): Boolean {
        return (Build.FINGERPRINT.startsWith("generic") || Build.FINGERPRINT.contains("emulator") ||
            Build.MODEL.contains("google_sdk") || Build.MODEL.contains("Emulator") ||
            Build.HARDWARE.contains("goldfish") || Build.HARDWARE.contains("ranchu"))
    }

    private fun startScreenshotDetection() {
        if (Build.VERSION.SDK_INT >= 34 && captureCallback == null) {
            try {
                val callback = Activity.ScreenCaptureCallback {
                    emit("screenshotAttempt", "Screen capture attempt detected (Android 14 callback)")
                }
                registerScreenCaptureCallback(mainExecutor, callback)
                captureCallback = callback
            } catch (_: Throwable) {
            }
        }
        if (!observerRegistered) {
            try {
                val handler = Handler(Looper.getMainLooper())
                val observer = object : ContentObserver(handler) {
                    override fun onChange(selfChange: Boolean, uri: Uri?) {
                        super.onChange(selfChange, uri)
                        emit("screenshotAttempt", "New image in media store while exam was active")
                    }
                }
                contentResolver.registerContentObserver(
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI, true, observer
                )
                screenshotObserver = observer
                observerRegistered = true
            } catch (_: Throwable) {
            }
        }
    }

    private fun stopScreenshotDetection() {
        if (Build.VERSION.SDK_INT >= 34 && captureCallback != null) {
            try {
                unregisterScreenCaptureCallback(captureCallback as Activity.ScreenCaptureCallback)
            } catch (_: Throwable) {
            }
            captureCallback = null
        }
        if (observerRegistered) {
            try {
                screenshotObserver?.let { contentResolver.unregisterContentObserver(it) }
            } catch (_: Throwable) {
            }
            screenshotObserver = null
            observerRegistered = false
        }
    }

    override fun onDestroy() {
        stopScreenshotDetection()
        runOnUiThread { window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE) }
        channel?.setMethodCallHandler(null)
        channel = null
        super.onDestroy()
    }
}
