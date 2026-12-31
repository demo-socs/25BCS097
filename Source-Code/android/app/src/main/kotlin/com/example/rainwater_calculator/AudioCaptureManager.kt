package com.example.rainwater_calculator

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import androidx.core.content.ContextCompat
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.sqrt

/**
 * Low-latency foreground microphone capture helper using Android AudioRecord.
 *
 * - Never writes audio to disk.
 * - Verifies RECORD_AUDIO permission before opening AudioRecord.
 * - Requests and listens to AudioFocus changes.
 * - Cleanly pauses/releases on lifecycle events and capture errors.
 */
class AudioCaptureManager(
    private val context: Context,
    private val onEvent: (Map<String, Any>) -> Unit,
) {
    private val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val mainHandler = Handler(Looper.getMainLooper())
    private val isCapturing = AtomicBoolean(false)

    private var audioRecord: AudioRecord? = null
    private var captureThread: Thread? = null
    private var focusRequest: AudioFocusRequest? = null
    private var sampleRate = 48000
    private var bufferSizeBytes = 0
    private var wasCapturingBeforeFocusLoss = false

    private val focusChangeListener = AudioManager.OnAudioFocusChangeListener { focusChange ->
        when (focusChange) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                wasCapturingBeforeFocusLoss = false
                emit(mapOf("type" to "focus", "status" to "lost"))
                stopInternal(notifyState = "paused")
            }

            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                if (isCapturing.get()) {
                    wasCapturingBeforeFocusLoss = true
                    emit(mapOf("type" to "focus", "status" to "lostTransient"))
                    stopInternal(notifyState = "paused")
                }
            }

            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                emit(mapOf("type" to "focus", "status" to "duck"))
            }

            AudioManager.AUDIOFOCUS_GAIN -> {
                emit(mapOf("type" to "focus", "status" to "gained"))
                if (wasCapturingBeforeFocusLoss) {
                    wasCapturingBeforeFocusLoss = false
                    // Wait for explicit user action before resuming microphone capture.
                }
            }
        }
    }

    fun start(): Result<Map<String, Any>> {
        if (isCapturing.get()) {
            return Result.success(statusSnapshot("running"))
        }

        val hasPermission = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED
        if (!hasPermission) {
            emitError("PERMISSION_DENIED", "Microphone permission is required to start capture.")
            return Result.failure(SecurityException("RECORD_AUDIO permission not granted"))
        }

        if (!requestAudioFocus()) {
            emitError("AUDIO_FOCUS_DENIED", "Audio focus is currently unavailable. Try again.")
            return Result.failure(IllegalStateException("Audio focus request denied"))
        }

        val config = selectLowLatencyConfig()
        if (config == null) {
            abandonAudioFocus()
            emitError("UNSUPPORTED_AUDIO", "No supported low-latency microphone configuration found.")
            return Result.failure(IllegalStateException("Unsupported audio configuration"))
        }

        sampleRate = config.first
        bufferSizeBytes = config.second

        val record = try {
            AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                sampleRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                bufferSizeBytes,
            )
        } catch (e: SecurityException) {
            abandonAudioFocus()
            emitError("PERMISSION_DENIED", e.message ?: "Microphone access was denied.")
            return Result.failure(e)
        } catch (e: IllegalArgumentException) {
            abandonAudioFocus()
            emitError("INIT_FAILED", e.message ?: "Failed to initialize microphone capture.")
            return Result.failure(e)
        }

        if (record.state != AudioRecord.STATE_INITIALIZED) {
            record.release()
            abandonAudioFocus()
            emitError("INIT_FAILED", "AudioRecord could not be initialized on this device.")
            return Result.failure(IllegalStateException("AudioRecord state not initialized"))
        }

        try {
            record.startRecording()
        } catch (e: IllegalStateException) {
            record.release()
            abandonAudioFocus()
            emitError("START_FAILED", e.message ?: "Could not start microphone recording.")
            return Result.failure(e)
        }

        audioRecord = record
        isCapturing.set(true)
        emit(mapOf("type" to "state", "state" to "running", "sampleRate" to sampleRate))

        captureThread = Thread({
            Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO)
            val samples = ShortArray((bufferSizeBytes / 2).coerceAtLeast(256))
            var lastEmitTime = 0L

            while (isCapturing.get()) {
                val read = try {
                    record.read(samples, 0, samples.size, AudioRecord.READ_BLOCKING)
                } catch (e: Exception) {
                    emitError("READ_FAILED", e.message ?: "Microphone read error.")
                    stopInternal(notifyState = "error")
                    break
                }

                if (read < 0) {
                    val code = when (read) {
                        AudioRecord.ERROR_DEAD_OBJECT -> "DEVICE_LOST"
                        AudioRecord.ERROR_INVALID_OPERATION -> "INVALID_OPERATION"
                        AudioRecord.ERROR_BAD_VALUE -> "BAD_VALUE"
                        else -> "READ_ERROR"
                    }
                    emitError(code, "Microphone stream interrupted (code $read).")
                    stopInternal(notifyState = "error")
                    break
                }

                if (read > 0) {
                    val now = System.currentTimeMillis()
                    if (now - lastEmitTime >= 60L) {
                        lastEmitTime = now
                        var sumSquares = 0.0
                        for (i in 0 until read) {
                            val normalized = samples[i] / 32768.0
                            sumSquares += normalized * normalized
                        }
                        val rms = sqrt(sumSquares / read).coerceIn(0.0, 1.0)
                        emit(mapOf("type" to "level", "level" to rms))
                    }
                }
            }
        }, "HearMoreAudioCapture").apply {
            isDaemon = true
            start()
        }

        return Result.success(statusSnapshot("running"))
    }

    fun pause() {
        if (isCapturing.get()) {
            stopInternal(notifyState = "paused")
        }
    }

    fun stop(): Map<String, Any> {
        wasCapturingBeforeFocusLoss = false
        stopInternal(notifyState = "idle")
        return statusSnapshot("idle")
    }

    fun release() {
        wasCapturingBeforeFocusLoss = false
        stopInternal(notifyState = "idle")
    }

    fun statusSnapshot(state: String = if (isCapturing.get()) "running" else "idle"): Map<String, Any> {
        return mapOf(
            "state" to state,
            "sampleRate" to sampleRate,
            "bufferSizeBytes" to bufferSizeBytes,
        )
    }

    private fun stopInternal(notifyState: String) {
        val wasRunning = isCapturing.getAndSet(false)
        val thread = captureThread
        captureThread = null
        if (thread != null && thread !== Thread.currentThread()) {
            try {
                thread.join(300L)
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
            }
        }

        val record = audioRecord
        audioRecord = null
        if (record != null) {
            try {
                if (record.recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                    record.stop()
                }
            } catch (_: IllegalStateException) {
                // Safe cleanup during error or teardown.
            } finally {
                record.release()
            }
        }

        abandonAudioFocus()

        if (wasRunning || notifyState == "error") {
            emit(mapOf("type" to "state", "state" to notifyState))
        }
    }

    private fun selectLowLatencyConfig(): Pair<Int, Int>? {
        val preferredRate = audioManager
            .getProperty(AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE)
            ?.toIntOrNull()
        val candidates = listOfNotNull(preferredRate, 48000, 16000).distinct()

        for (rate in candidates) {
            val minBuffer = AudioRecord.getMinBufferSize(
                rate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
            )
            if (minBuffer > 0) {
                // Compact buffer tuned for low latency while avoiding underruns.
                return Pair(rate, minBuffer * 2)
            }
        }
        return null
    }

    @Suppress("DEPRECATION")
    private fun requestAudioFocus(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build()
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE)
                .setAudioAttributes(attrs)
                .setOnAudioFocusChangeListener(focusChangeListener, mainHandler)
                .build()
            focusRequest = request
            audioManager.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        } else {
            audioManager.requestAudioFocus(
                focusChangeListener,
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE,
            ) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }
    }

    @Suppress("DEPRECATION")
    private fun abandonAudioFocus() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { audioManager.abandonAudioFocusRequest(it) }
            focusRequest = null
        } else {
            audioManager.abandonAudioFocus(focusChangeListener)
        }
    }

    private fun emitError(code: String, message: String) {
        emit(mapOf("type" to "error", "code" to code, "message" to message))
    }

    private fun emit(event: Map<String, Any>) {
        mainHandler.post { onEvent(event) }
    }
}
