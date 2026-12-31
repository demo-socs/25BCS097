package com.example.rainwater_calculator

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.PI
import kotlin.math.sin

/**
 * Generates short, fade-ramped stereo sine-wave test tones with strict safe
 * playback limits for preliminary (uncalibrated) hearing screening.
 */
class TestTonePlayer {
    companion object {
        const val SAMPLE_RATE = 44100
        const val MAX_SAFE_AMPLITUDE = 0.25 // Hard ceiling (~ -12 dBFS)
        const val MAX_DURATION_MS = 2500L
        const val MIN_FREQUENCY_HZ = 250.0
        const val MAX_FREQUENCY_HZ = 8000.0
    }

    private val isPlaying = AtomicBoolean(false)
    private val trackLock = Any()
    private var playbackThread: Thread? = null
    private var audioTrack: AudioTrack? = null

    fun playTone(
        frequencyHz: Double,
        ear: String,
        level: Double,
        durationMs: Long,
    ) {
        stop()

        val safeFreq = frequencyHz.coerceIn(MIN_FREQUENCY_HZ, MAX_FREQUENCY_HZ)
        val safeLevel = level.coerceIn(0.0, 1.0)
        val amplitude = (safeLevel * MAX_SAFE_AMPLITUDE).coerceIn(0.0, MAX_SAFE_AMPLITUDE)
        val safeDurationMs = durationMs.coerceIn(200L, MAX_DURATION_MS)
        val totalFrames = ((SAMPLE_RATE * safeDurationMs) / 1000L).toInt().coerceAtLeast(1)
        val fadeFrames = (SAMPLE_RATE * 0.03).toInt().coerceAtMost(totalFrames / 4).coerceAtLeast(1)

        val playLeft = ear.lowercase().contains("left")
        val playRight = ear.lowercase().contains("right")
        val leftGain = if (playLeft || !playRight) 1.0 else 0.0
        val rightGain = if (playRight || !playLeft) 1.0 else 0.0

        val stereoSamples = ShortArray(totalFrames * 2)
        val twoPiFOverSr = (2.0 * PI * safeFreq) / SAMPLE_RATE

        for (i in 0 until totalFrames) {
            val env = when {
                i < fadeFrames -> i.toDouble() / fadeFrames
                i > totalFrames - fadeFrames -> (totalFrames - i).toDouble() / fadeFrames
                else -> 1.0
            }
            val sample = sin(twoPiFOverSr * i) * amplitude * env
            stereoSamples[i * 2] = (sample * leftGain * 32767.0).toInt().toShort()
            stereoSamples[i * 2 + 1] = (sample * rightGain * 32767.0).toInt().toShort()
        }

        val minBuffer = AudioTrack.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_OUT_STEREO,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        if (minBuffer <= 0) return

        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val format = AudioFormat.Builder()
            .setSampleRate(SAMPLE_RATE)
            .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
            .build()

        val track = try {
            AudioTrack.Builder()
                .setAudioAttributes(attrs)
                .setAudioFormat(format)
                .setBufferSizeInBytes(maxOf(minBuffer, stereoSamples.size * 2))
                .setTransferMode(AudioTrack.MODE_STATIC)
                .build()
        } catch (_: Exception) {
            return
        }

        if (track.state != AudioTrack.STATE_INITIALIZED) {
            track.release()
            return
        }

        synchronized(trackLock) {
            audioTrack = track
        }
        isPlaying.set(true)

        playbackThread = Thread({
            try {
                track.write(stereoSamples, 0, stereoSamples.size)
                track.play()
                val start = System.currentTimeMillis()
                while (isPlaying.get() && (System.currentTimeMillis() - start) < safeDurationMs + 80L) {
                    Thread.sleep(25L)
                }
            } catch (_: Exception) {
                // Safe cleanup if interrupted or released.
            } finally {
                isPlaying.set(false)
                val toRelease = synchronized(trackLock) {
                    if (audioTrack === track) {
                        audioTrack = null
                        track
                    } else {
                        null
                    }
                }
                toRelease?.let { releaseTrack(it) }
            }
        }, "HearMoreTestTone").apply {
            isDaemon = true
            start()
        }
    }

    fun stop() {
        isPlaying.set(false)
        val thread = playbackThread
        playbackThread = null
        if (thread != null && thread !== Thread.currentThread()) {
            try {
                thread.join(200L)
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
            }
        }
        val toRelease = synchronized(trackLock) {
            val current = audioTrack
            audioTrack = null
            current
        }
        toRelease?.let { releaseTrack(it) }
    }

    fun release() {
        stop()
    }

    private fun releaseTrack(track: AudioTrack) {
        try {
            if (track.playState == AudioTrack.PLAYSTATE_PLAYING) {
                track.stop()
            }
        } catch (_: IllegalStateException) {
            // Ignore teardown errors.
        } finally {
            track.release()
        }
    }
}
