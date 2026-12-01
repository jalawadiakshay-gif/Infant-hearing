package com.example.infant_hearing_app

import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.util.Log
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.sqrt

/**
 * Measures ambient room noise from the microphone, every 250 ms.
 *
 * Uses the VOICE_RECOGNITION source, which the Android Compatibility
 * Definition (CDD §5.4) requires to have AGC/noise suppression disabled and a
 * flat response, with a 1 kHz tone at 90 dB SPL producing an RMS of 2500
 * (16-bit). That gives an approximate dBFS → dB SPL mapping of +112.35 dB on
 * compliant devices. Reported values are therefore an ESTIMATE, not a
 * calibrated sound-level-meter reading.
 */
class BoaNoiseMeter(private val onLevelDbfs: (Double) -> Unit) {
    private var record: AudioRecord? = null
    private var worker: Thread? = null
    @Volatile private var running = false

    fun start(): Boolean {
        if (running) return true
        val sampleRate = 16000
        val minBuf = AudioRecord.getMinBufferSize(
            sampleRate, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT,
        )
        if (minBuf <= 0) return false
        val rec = try {
            AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                sampleRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                max(minBuf, sampleRate), // ≥ 0.5 s of audio
            )
        } catch (e: SecurityException) {
            Log.w(TAG, "RECORD_AUDIO not granted", e)
            return false
        } catch (e: Exception) {
            Log.w(TAG, "AudioRecord init failed", e)
            return false
        }
        if (rec.state != AudioRecord.STATE_INITIALIZED) {
            rec.release()
            return false
        }
        try {
            rec.startRecording()
        } catch (e: Exception) {
            rec.release()
            return false
        }
        record = rec
        running = true
        worker = Thread {
            val buf = ShortArray(sampleRate / 4) // 250 ms window
            while (running) {
                val n = rec.read(buf, 0, buf.size)
                if (n <= 0) continue
                var mean = 0.0
                for (i in 0 until n) mean += buf[i]
                mean /= n
                var sumSq = 0.0
                for (i in 0 until n) {
                    val v = buf[i] - mean // remove DC offset
                    sumSq += v * v
                }
                val rms = sqrt(sumSq / n)
                onLevelDbfs(20.0 * log10(max(rms, 1.0) / 32768.0))
            }
        }.apply {
            name = "BoaNoiseMeter"
            start()
        }
        return true
    }

    fun stop() {
        running = false
        try { worker?.join(500) } catch (_: InterruptedException) {}
        worker = null
        try { record?.stop() } catch (_: Exception) {}
        record?.release()
        record = null
    }

    companion object {
        private const val TAG = "BoaNoiseMeter"
    }
}
