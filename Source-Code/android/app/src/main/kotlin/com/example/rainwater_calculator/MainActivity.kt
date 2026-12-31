package com.example.rainwater_calculator

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val PERMISSIONS_CHANNEL = "com.example.rainwater_calculator/permissions"
        private const val AUDIO_CAPTURE_CHANNEL = "com.example.rainwater_calculator/audio_capture"
        private const val AUDIO_EVENTS_CHANNEL = "com.example.rainwater_calculator/audio_capture_events"
        private const val TEST_TONE_CHANNEL = "com.example.rainwater_calculator/test_tone"
        private const val REQUEST_RECORD_AUDIO_CODE = 4102
    }

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var eventSink: EventChannel.EventSink? = null
    private var captureManager: AudioCaptureManager? = null
    private var testTonePlayer: TestTonePlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        captureManager = AudioCaptureManager(this) { event ->
            eventSink?.success(event)
        }
        testTonePlayer = TestTonePlayer()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PERMISSIONS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "checkMicrophonePermission" -> result.success(currentMicrophoneStatus())
                    "requestMicrophonePermission" -> requestMicrophonePermission(result)
                    "openAppSettings" -> {
                        openApplicationSettings()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CAPTURE_CHANNEL)
            .setMethodCallHandler { call, result ->
                val manager = captureManager
                if (manager == null) {
                    result.error("UNAVAILABLE", "Audio capture manager is unavailable.", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "start" -> manager.start()
                        .onSuccess { result.success(it) }
                        .onFailure { err ->
                            val code = if (err is SecurityException) "PERMISSION_DENIED" else "CAPTURE_ERROR"
                            result.error(code, err.message ?: "Failed to start audio capture.", null)
                        }
                    "stop" -> result.success(manager.stop())
                    "getStatus" -> result.success(manager.statusSnapshot())
                    "getOutputRoute" -> result.success(manager.getOutputRoute())
                    "setProcessingParams" -> {
                        val amplification = (call.argument<Double>("amplification"))
                            ?: AudioCaptureManager.DEFAULT_GAIN_LEVEL
                        val noiseReduction = (call.argument<Double>("noiseReduction"))
                            ?: AudioCaptureManager.DEFAULT_NOISE_REDUCTION
                        val limiterEnabled = (call.argument<Boolean>("limiterEnabled")) ?: true
                        val speechFocus = (call.argument<Boolean>("speechFocus")) ?: true
                        val mode = (call.argument<String>("mode")) ?: "Conversation"
                        val bassDb = (call.argument<Double>("bassDb")) ?: 0.0
                        val midDb = (call.argument<Double>("midDb")) ?: 0.0
                        val trebleDb = (call.argument<Double>("trebleDb")) ?: 0.0
                        manager.setProcessingParams(
                            amplification = amplification,
                            noiseReduction = noiseReduction,
                            limiterEnabled = limiterEnabled,
                            speechFocus = speechFocus,
                            mode = mode,
                            bassDb = bassDb,
                            midDb = midDb,
                            trebleDb = trebleDb,
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_EVENTS_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TEST_TONE_CHANNEL)
            .setMethodCallHandler { call, result ->
                val player = testTonePlayer
                if (player == null) {
                    result.error("UNAVAILABLE", "Test tone player is unavailable.", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "playTone" -> {
                        val frequencyHz = call.argument<Double>("frequencyHz") ?: 1000.0
                        val ear = call.argument<String>("ear") ?: "Left ear"
                        val level = call.argument<Double>("level") ?: 0.45
                        val durationMs = (call.argument<Int>("durationMs") ?: 1200).toLong()
                        player.playTone(frequencyHz, ear, level, durationMs)
                        result.success(null)
                    }
                    "stopTone" -> {
                        player.stop()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onPause() {
        captureManager?.pause()
        testTonePlayer?.stop()
        super.onPause()
    }

    override fun onDestroy() {
        captureManager?.release()
        captureManager = null
        testTonePlayer?.release()
        testTonePlayer = null
        eventSink = null
        pendingPermissionResult = null
        super.onDestroy()
    }

    private fun currentMicrophoneStatus(): String {
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED
        return if (granted) "granted" else "denied"
    }

    private fun requestMicrophonePermission(result: MethodChannel.Result) {
        if (currentMicrophoneStatus() == "granted") {
            result.success("granted")
            return
        }
        if (pendingPermissionResult != null) {
            result.error("IN_PROGRESS", "A permission request is already in progress.", null)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.RECORD_AUDIO),
            REQUEST_RECORD_AUDIO_CODE,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_RECORD_AUDIO_CODE) return

        val pending = pendingPermissionResult
        pendingPermissionResult = null
        if (pending == null) return

        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted) {
            pending.success("granted")
            return
        }

        val canAskAgain = ActivityCompat.shouldShowRequestPermissionRationale(
            this,
            Manifest.permission.RECORD_AUDIO,
        )
        pending.success(if (canAskAgain) "denied" else "permanentlyDenied")
    }

    private fun openApplicationSettings() {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.fromParts("package", packageName, null)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }
}
