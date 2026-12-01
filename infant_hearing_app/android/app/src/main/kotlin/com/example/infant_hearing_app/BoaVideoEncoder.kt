package com.example.infant_hearing_app

import android.media.Image
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Handler
import android.os.HandlerThread
import android.util.Log
import java.io.File
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.max
import kotlin.math.min

/**
 * Encodes the BOA camera stream (NV21 frames from the Flutter camera plugin)
 * into an H.264 MP4 file.
 *
 * Why this exists: on most Android phones CameraX cannot record video AND
 * stream frames for analysis at the same time (only "LEVEL_3" cameras can), so
 * the camera plugin silently drops the analysis stream while recording. By
 * streaming frames and encoding them ourselves, the stored session video is
 * exactly the footage the motion engine analysed, on every device.
 *
 * Uses COLOR_FormatYUV420Flexible + MediaCodec.getInputImage(), so plane
 * layout (planar vs semi-planar, strides) is handled per-device by the Image
 * API rather than guessed.
 */
class BoaVideoEncoder(
    private val outputPath: String,
    private val srcWidth: Int,
    private val srcHeight: Int,
    private val srcStride: Int,
    private val rotationDegrees: Int,
    private val bitRate: Int,
    private val frameRate: Int,
) {
    // Encoders require dimensions that are multiples of 16 on many devices.
    val width = srcWidth and 15.inv()
    val height = srcHeight and 15.inv()

    private val thread = HandlerThread("BoaVideoEncoder").apply { start() }
    private val handler = Handler(thread.looper)
    private val pending = AtomicInteger(0)
    private val bufferInfo = MediaCodec.BufferInfo()

    private lateinit var codec: MediaCodec
    private lateinit var muxer: MediaMuxer
    private var trackIndex = -1
    private var muxerStarted = false
    private var firstTimestampUs = -1L
    private var lastPtsUs = -1L
    private var framesWritten = 0

    @Volatile private var failure: String? = null

    /** Configures and starts the codec + muxer. Throws on failure. */
    fun start() {
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(
                MediaFormat.KEY_COLOR_FORMAT,
                MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible,
            )
            setInteger(MediaFormat.KEY_BIT_RATE, bitRate)
            setInteger(MediaFormat.KEY_FRAME_RATE, frameRate)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }
        codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        codec.start()
        File(outputPath).parentFile?.mkdirs()
        muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        val rot = ((rotationDegrees % 360) + 360) % 360
        if (rot % 90 == 0) muxer.setOrientationHint(rot)
    }

    /**
     * Queues one NV21 frame. Returns false if it was dropped (encoder busy or
     * failed) — dropping is preferable to stalling the camera stream.
     */
    fun submitFrame(nv21: ByteArray, timestampMs: Long): Boolean {
        if (failure != null) return false
        if (nv21.size < srcStride * srcHeight * 3 / 2) return false
        if (pending.get() >= 3) return false
        pending.incrementAndGet()
        handler.post {
            try {
                encodeFrame(nv21, timestampMs * 1000L)
            } catch (e: Exception) {
                failure = e.toString()
                Log.e(TAG, "encodeFrame failed", e)
            } finally {
                pending.decrementAndGet()
            }
        }
        return true
    }

    private fun encodeFrame(nv21: ByteArray, timestampUs: Long) {
        if (firstTimestampUs < 0) firstTimestampUs = timestampUs
        var pts = timestampUs - firstTimestampUs
        if (pts <= lastPtsUs) pts = lastPtsUs + 1000 // strictly increasing

        val index = codec.dequeueInputBuffer(10_000)
        if (index < 0) {
            drain(false)
            return
        }
        val image = codec.getInputImage(index)
            ?: throw IllegalStateException("Encoder returned no input image")
        fillImage(image, nv21)
        val size = width * height * 3 / 2
        val capacity = codec.getInputBuffer(index)?.capacity() ?: size
        codec.queueInputBuffer(index, 0, min(size, capacity), pts, 0)
        lastPtsUs = pts
        framesWritten++
        drain(false)
    }

    /** Copies NV21 (Y plane, then interleaved V/U) into the codec's Image. */
    private fun fillImage(image: Image, nv21: ByteArray) {
        val planes = image.planes
        val yPlane = planes[0]
        val yBuf = yPlane.buffer
        for (row in 0 until height) {
            val src = row * srcStride
            if (yPlane.pixelStride == 1) {
                yBuf.position(row * yPlane.rowStride)
                yBuf.put(nv21, src, width)
            } else {
                for (col in 0 until width) {
                    yBuf.put(row * yPlane.rowStride + col * yPlane.pixelStride, nv21[src + col])
                }
            }
        }
        val uPlane = planes[1]
        val vPlane = planes[2]
        val uBuf = uPlane.buffer
        val vBuf = vPlane.buffer
        val chromaBase = srcStride * srcHeight
        for (row in 0 until height / 2) {
            val src = chromaBase + row * srcStride
            val uRow = row * uPlane.rowStride
            val vRow = row * vPlane.rowStride
            for (col in 0 until width / 2) {
                val v = nv21[src + col * 2]
                val u = nv21[src + col * 2 + 1]
                uBuf.put(uRow + col * uPlane.pixelStride, u)
                vBuf.put(vRow + col * vPlane.pixelStride, v)
            }
        }
    }

    private fun drain(endOfStream: Boolean) {
        val timeoutUs = if (endOfStream) 10_000L else 0L
        var idleLoops = 0
        while (true) {
            val outIndex = codec.dequeueOutputBuffer(bufferInfo, timeoutUs)
            when {
                outIndex == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                    if (!endOfStream) return
                    if (++idleLoops > 200) return // ~2 s safety
                }
                outIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    if (!muxerStarted) {
                        trackIndex = muxer.addTrack(codec.outputFormat)
                        muxer.start()
                        muxerStarted = true
                    }
                }
                outIndex >= 0 -> {
                    val data = codec.getOutputBuffer(outIndex)
                    if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) {
                        bufferInfo.size = 0 // already in the format via addTrack
                    }
                    if (bufferInfo.size > 0 && muxerStarted && data != null) {
                        data.position(bufferInfo.offset)
                        data.limit(bufferInfo.offset + bufferInfo.size)
                        muxer.writeSampleData(trackIndex, data, bufferInfo)
                    }
                    codec.releaseOutputBuffer(outIndex, false)
                    if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) return
                }
            }
        }
    }

    /**
     * Finishes the file. [onDone] is invoked on the encoder thread with
     * path / frames / durationMs / ok / error.
     */
    fun stop(deleteFile: Boolean, onDone: (Map<String, Any?>) -> Unit) {
        handler.post {
            var error = failure
            try {
                val index = codec.dequeueInputBuffer(100_000)
                if (index >= 0) {
                    codec.queueInputBuffer(
                        index, 0, 0, max(lastPtsUs, 0L) + 1000, MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                    )
                }
                drain(true)
            } catch (e: Exception) {
                if (error == null) error = e.toString()
            }
            try { codec.stop() } catch (_: Exception) {}
            try { codec.release() } catch (_: Exception) {}
            try {
                if (muxerStarted) muxer.stop()
            } catch (e: Exception) {
                if (error == null) error = e.toString()
            }
            try { muxer.release() } catch (_: Exception) {}

            val ok = muxerStarted && framesWritten > 0 && error == null
            if (deleteFile || !ok) File(outputPath).delete()
            thread.quitSafely()
            onDone(
                mapOf(
                    "path" to if (ok && !deleteFile) outputPath else null,
                    "frames" to framesWritten,
                    "durationMs" to max(lastPtsUs, 0L) / 1000L,
                    "width" to width,
                    "height" to height,
                    "ok" to ok,
                    "error" to error,
                ),
            )
        }
    }

    companion object {
        private const val TAG = "BoaVideoEncoder"
    }
}
