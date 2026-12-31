package com.example.rainwater_calculator

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaRecorder
import android.media.audiofx.NoiseSuppressor
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import androidx.core.content.ContextCompat
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.pow
import kotlin.math.sqrt

/**
 * Low-latency foreground microphone capture and earphone playback engine.
 *
 * - Never writes audio to disk.
 * - Verifies RECORD_AUDIO permission before opening AudioRecord.
 * - Routes processed audio strictly to wired or supported Bluetooth earphones.
 * - Automatically pauses playback when earphones disconnect to prevent feedback.
 * - Applies speech-band rumble reduction, adjustable dB gain, noise-floor
 *   attenuation, and soft-knee clipping protection with safe default levels.
 */
class AudioCaptureManager(
    private val context: Context,
    private val onEvent: (Map<String, Any>) -> Unit,
) {
    companion object {
        const val DEFAULT_GAIN_LEVEL = 0.35
        const val DEFAULT_NOISE_REDUCTION = 0.55
        const val MAX_GAIN_DB = 18.0
        const val SOFT_KNEE_THRESHOLD = 0.72
        const val HARD_CEILING = 0.94
        private const val SPEECH_HPF_ALPHA = 0.975 // ~180 Hz rumble filter at 48 kHz
    }

    private val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val mainHandler = Handler(Looper.getMainLooper())
    private val isCapturing = AtomicBoolean(false)
    private val stateLock = Any()

    @Volatile
    private var amplification = DEFAULT_GAIN_LEVEL

    @Volatile
    private var noiseReduction = DEFAULT_NOISE_REDUCTION

    @Volatile
    private var limiterEnabled = true

    @Volatile
    private var speechFocus = true

    @Volatile
    private var activeMode = "Conversation"

    @Volatile
    private var bassDb = 0.0

    @Volatile
    private var midDb = 0.0

    @Volatile
    private var trebleDb = 0.0

    @Volatile
    private var earphonesConnected = false

    private var audioRecord: AudioRecord? = null
    private var audioTrack: AudioTrack? = null
    private var hardwareNoiseSuppressor: NoiseSuppressor? = null
    private var captureThread: Thread? = null
    private var focusRequest: AudioFocusRequest? = null
    private var sampleRate = 48000
    private var bufferSizeBytes = 0
    private var wasCapturingBeforeFocusLoss = false
    private var deviceCallbackRegistered = false

    private val deviceCallback = object : AudioDeviceCallback() {
        override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>) {
            notifyOutputRoute()
        }

        override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>) {
            val route = notifyOutputRoute()
            val connected = route["connected"] as? Boolean ?: false
            if (!connected && isCapturing.get()) {
                // Immediately stop output playback to prevent loudspeaker feedback.
                pauseOutputTrack()
                emit(mapOf("type" to "focus", "status" to "feedbackGuard"))
            }
        }
    }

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

    init {
        registerDeviceCallback()
        notifyOutputRoute()
    }

    fun setProcessingParams(
        amplification: Double,
        noiseReduction: Double,
        limiterEnabled: Boolean = true,
        speechFocus: Boolean = true,
        mode: String = "Conversation",
        bassDb: Double = 0.0,
        midDb: Double = 0.0,
        trebleDb: Double = 0.0,
    ) {
        this.amplification = amplification.coerceIn(0.0, 1.0)
        this.noiseReduction = noiseReduction.coerceIn(0.0, 1.0)
        this.limiterEnabled = limiterEnabled
        this.speechFocus = speechFocus
        this.activeMode = mode
        this.bassDb = bassDb.coerceIn(-6.0, 6.0)
        this.midDb = midDb.coerceIn(-6.0, 6.0)
        this.trebleDb = trebleDb.coerceIn(-6.0, 6.0)
        try {
            hardwareNoiseSuppressor?.enabled = this.noiseReduction > 0.05
        } catch (_: IllegalStateException) {
            // Ignore if effect is being released.
        }
    }

    fun getOutputRoute(): Map<String, Any> {
        val route = resolveOutputRoute()
        earphonesConnected = route["connected"] as? Boolean ?: false
        return route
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
        val route = notifyOutputRoute()
        val canPlay = route["connected"] as? Boolean ?: false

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

        val track = createLowLatencyTrack(sampleRate, bufferSizeBytes)
        if (canPlay && track != null) {
            try {
                track.play()
            } catch (_: IllegalStateException) {
                // Keep capture running cleanly with playback muted.
            }
        }

        try {
            record.startRecording()
        } catch (e: IllegalStateException) {
            track?.release()
            record.release()
            abandonAudioFocus()
            emitError("START_FAILED", e.message ?: "Could not start microphone recording.")
            return Result.failure(e)
        }

        audioRecord = record
        audioTrack = track
        hardwareNoiseSuppressor = attachHardwareNoiseSuppressor(record.audioSessionId)
        isCapturing.set(true)
        emit(
            mapOf(
                "type" to "state",
                "state" to "running",
                "sampleRate" to sampleRate,
                "hardwareNoiseSuppressor" to (hardwareNoiseSuppressor != null),
            ),
        )

        captureThread = Thread({
            Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO)
            val samples = ShortArray((bufferSizeBytes / 2).coerceAtLeast(256))
            val output = ShortArray(samples.size)
            var lastEmitTime = 0L
            var hpfPrevIn = 0.0
            var hpfPrevOut = 0.0
            var prevSpeech = 0.0
            var envelope = 0.0
            var noiseFloor = 0.008
            var smoothedGain = 1.0
            var lowBandState = 0.0
            var highBandPrevIn = 0.0
            var highBandPrevOut = 0.0
            val lowAlpha = 1.0 - exp(-2.0 * Math.PI * 250.0 / sampleRate)
            val highCoeff = exp(-2.0 * Math.PI * 2500.0 / sampleRate)
            val attackCoeff = exp(-1.0 / (0.002 * sampleRate))
            val releaseCoeff = exp(-1.0 / (0.070 * sampleRate))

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
                    val gainDb = amplification * MAX_GAIN_DB
                    val linearGain = 10.0.pow(gainDb / 20.0)
                    val bassGain = 10.0.pow(bassDb / 20.0)
                    val midGain = 10.0.pow(midDb / 20.0)
                    val trebleGain = 10.0.pow(trebleDb / 20.0)
                    val suppression = noiseReduction
                    val useLimiter = limiterEnabled
                    var sumSquares = 0.0
                    var limiterEngaged = false

                    for (i in 0 until read) {
                        val rawNorm = samples[i].toDouble() / 32768.0
                        sumSquares += rawNorm * rawNorm

                        // Mild high-pass filter to reduce low rumble below speech fundamentals.
                        val speechNorm = SPEECH_HPF_ALPHA * (hpfPrevOut + rawNorm - hpfPrevIn)
                        hpfPrevIn = rawNorm
                        hpfPrevOut = speechNorm

                        // Zero-delay adaptive noise suppression preserving speech clarity.
                        val denoised: Double
                        if (suppression > 0.01) {
                            val absSpeech = abs(speechNorm)
                            val envCoeff = if (absSpeech > envelope) attackCoeff else releaseCoeff
                            envelope = envCoeff * envelope + (1.0 - envCoeff) * absSpeech

                            noiseFloor = if (envelope < noiseFloor) {
                                0.995 * noiseFloor + 0.005 * envelope
                            } else {
                                (0.99985 * noiseFloor + 0.00015 * envelope).coerceIn(0.001, 0.12)
                            }

                            val threshold = noiseFloor * (1.8 + suppression * 2.2)
                            val minGain = 1.0 - (suppression * 0.78)
                            val targetGain = if (envelope >= threshold || threshold <= 0.0) {
                                1.0
                            } else {
                                val ratio = (envelope / threshold).coerceIn(0.0, 1.0)
                                minGain + (1.0 - minGain) * (ratio * ratio)
                            }
                            val gainSmooth = if (targetGain > smoothedGain) 0.25 else 0.03
                            smoothedGain += (targetGain - smoothedGain) * gainSmooth

                            // Stronger high-frequency presence tilt when speechFocus (e.g. Conversation mode) is active.
                            val presenceWeight = if (speechFocus) 0.20 else 0.10
                            val presence = speechNorm - prevSpeech
                            prevSpeech = speechNorm
                            denoised = (speechNorm + presence * (presenceWeight * suppression * smoothedGain)) * smoothedGain
                        } else {
                            smoothedGain = 1.0
                            prevSpeech = speechNorm
                            denoised = speechNorm
                        }

                        // Zero-delay 3-band EQ (Bass / Midrange / Treble).
                        lowBandState += lowAlpha * (denoised - lowBandState)
                        val highBand = highCoeff * (highBandPrevOut + denoised - highBandPrevIn)
                        highBandPrevIn = denoised
                        highBandPrevOut = highBand
                        val midBand = denoised - lowBandState - highBand
                        val toned = (lowBandState * bassGain) + (midBand * midGain) + (highBand * trebleGain)

                        var amplified = toned * linearGain
                        if (useLimiter && abs(amplified) > SOFT_KNEE_THRESHOLD) {
                            limiterEngaged = true
                            val sign = if (amplified < 0.0) -1.0 else 1.0
                            val headroom = HARD_CEILING - SOFT_KNEE_THRESHOLD
                            val excess = abs(amplified) - SOFT_KNEE_THRESHOLD
                            amplified = sign * (SOFT_KNEE_THRESHOLD + (headroom * (excess / (headroom + excess))))
                        }

                        val safeOut = amplified.coerceIn(-HARD_CEILING, HARD_CEILING)
                        output[i] = (safeOut * 32767.0).toInt().toShort()
                    }

                    // Strict feedback prevention: only write output when earphones are connected.
                    val currentTrack = audioTrack
                    if (earphonesConnected && currentTrack != null) {
                        try {
                            if (currentTrack.playState != AudioTrack.PLAYSTATE_PLAYING) {
                                currentTrack.play()
                            }
                            currentTrack.write(output, 0, read, AudioTrack.WRITE_NON_BLOCKING)
                        } catch (_: IllegalStateException) {
                            // Fail silently without crashing the capture loop.
                        }
                    }

                    val now = System.currentTimeMillis()
                    if (now - lastEmitTime >= 60L) {
                        lastEmitTime = now
                        val rms = sqrt(sumSquares / read).coerceIn(0.0, 1.0)
                        emit(
                            mapOf(
                                "type" to "level",
                                "level" to rms,
                                "limiterActive" to limiterEngaged,
                                "noiseFloor" to noiseFloor,
                                "noiseSuppressionActive" to (suppression > 0.05),
                            ),
                        )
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
        unregisterDeviceCallback()
    }

    fun statusSnapshot(state: String = if (isCapturing.get()) "running" else "idle"): Map<String, Any> {
        return mapOf(
            "state" to state,
            "mode" to activeMode,
            "speechFocus" to speechFocus,
            "sampleRate" to sampleRate,
            "bufferSizeBytes" to bufferSizeBytes,
            "route" to getOutputRoute(),
        )
    }

    private fun pauseOutputTrack() {
        val track = audioTrack ?: return
        try {
            if (track.playState == AudioTrack.PLAYSTATE_PLAYING) {
                track.pause()
                track.flush()
            }
        } catch (_: IllegalStateException) {
            // Safe no-op during teardown.
        }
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

        val track: AudioTrack?
        val suppressor: NoiseSuppressor?
        val record: AudioRecord?
        synchronized(stateLock) {
            track = audioTrack
            audioTrack = null
            suppressor = hardwareNoiseSuppressor
            hardwareNoiseSuppressor = null
            record = audioRecord
            audioRecord = null
        }

        if (track != null) {
            try {
                if (track.playState == AudioTrack.PLAYSTATE_PLAYING) {
                    track.pause()
                    track.flush()
                }
            } catch (_: IllegalStateException) {
                // Safe cleanup.
            } finally {
                track.release()
            }
        }

        if (suppressor != null) {
            try {
                suppressor.release()
            } catch (_: Exception) {
                // Safe cleanup.
            }
        }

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

    private fun attachHardwareNoiseSuppressor(audioSessionId: Int): NoiseSuppressor? {
        if (!NoiseSuppressor.isAvailable()) return null
        return try {
            NoiseSuppressor.create(audioSessionId)?.apply {
                enabled = noiseReduction > 0.05
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun createLowLatencyTrack(rate: Int, captureBufferBytes: Int): AudioTrack? {
        val minOut = AudioTrack.getMinBufferSize(
            rate,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        if (minOut <= 0) return null
        val bufferBytes = maxOf(minOut, captureBufferBytes)

        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
        val format = AudioFormat.Builder()
            .setSampleRate(rate)
            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
            .build()

        return try {
            val builder = AudioTrack.Builder()
                .setAudioAttributes(attrs)
                .setAudioFormat(format)
                .setBufferSizeInBytes(bufferBytes)
                .setTransferMode(AudioTrack.MODE_STREAM)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                builder.setPerformanceMode(AudioTrack.PERFORMANCE_MODE_LOW_LATENCY)
            }
            val track = builder.build()
            if (track.state == AudioTrack.STATE_INITIALIZED) track else {
                track.release()
                null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun resolveOutputRoute(): Map<String, Any> {
        val devices = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        for (device in devices) {
            when (device.type) {
                AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
                AudioDeviceInfo.TYPE_WIRED_HEADSET,
                AudioDeviceInfo.TYPE_USB_HEADSET,
                -> return mapOf(
                    "connected" to true,
                    "routeType" to "wired",
                    "label" to "Wired earphones connected",
                )

                AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
                AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
                -> return mapOf(
                    "connected" to true,
                    "routeType" to "bluetooth",
                    "label" to "Bluetooth earphones connected",
                )
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                device.type == AudioDeviceInfo.TYPE_BLE_HEADSET
            ) {
                return mapOf(
                    "connected" to true,
                    "routeType" to "bluetooth",
                    "label" to "Bluetooth LE earphones connected",
                )
            }
        }

        return mapOf(
            "connected" to false,
            "routeType" to "speaker",
            "label" to "No earphones connected",
        )
    }

    private fun notifyOutputRoute(): Map<String, Any> {
        val route = getOutputRoute()
        emit(
            mapOf(
                "type" to "route",
                "connected" to (route["connected"] ?: false),
                "routeType" to (route["routeType"] ?: "speaker"),
                "label" to (route["label"] ?: "No earphones connected"),
            ),
        )
        return route
    }

    private fun registerDeviceCallback() {
        if (!deviceCallbackRegistered) {
            audioManager.registerAudioDeviceCallback(deviceCallback, mainHandler)
            deviceCallbackRegistered = true
        }
    }

    private fun unregisterDeviceCallback() {
        if (deviceCallbackRegistered) {
            audioManager.unregisterAudioDeviceCallback(deviceCallback)
            deviceCallbackRegistered = false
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
                // Tight buffer reduces round-trip latency while preserving stability.
                val compact = if (minBuffer >= 2048) minBuffer else minBuffer * 2
                return Pair(rate, compact)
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
