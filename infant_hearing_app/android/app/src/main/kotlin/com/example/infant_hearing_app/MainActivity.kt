package com.example.infant_hearing_app

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Hosts the native helpers for the BOA test:
 *  - "baalshravya/boa_native": session video encoder + media volume control
 *  - "baalshravya/boa_noise":  ambient noise level stream (dBFS)
 */
class MainActivity : FlutterActivity() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var encoder: BoaVideoEncoder? = null
    private var noiseMeter: BoaNoiseMeter? = null
    private var noiseSink: EventChannel.EventSink? = null
    private var savedMediaVolume: Int? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "baalshravya/boa_native").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "startRecording" -> {
                        encoder?.stop(deleteFile = true) {}
                        val enc = BoaVideoEncoder(
                            outputPath = call.argument<String>("path")!!,
                            srcWidth = call.argument<Int>("width")!!,
                            srcHeight = call.argument<Int>("height")!!,
                            srcStride = call.argument<Int>("stride")!!,
                            rotationDegrees = call.argument<Int>("rotation") ?: 0,
                            bitRate = call.argument<Int>("bitRate") ?: 1_000_000,
                            frameRate = call.argument<Int>("fps") ?: 15,
                        )
                        enc.start()
                        encoder = enc
                        result.success(mapOf("width" to enc.width, "height" to enc.height))
                    }
                    "addFrame" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val t = call.argument<Number>("t")?.toLong() ?: 0L
                        val enc = encoder
                        result.success(if (enc != null && bytes != null) enc.submitFrame(bytes, t) else false)
                    }
                    "stopRecording", "cancelRecording" -> {
                        val enc = encoder
                        encoder = null
                        if (enc == null) {
                            result.success(mapOf("ok" to false, "path" to null, "error" to "not recording"))
                        } else {
                            enc.stop(deleteFile = call.method == "cancelRecording") { info ->
                                mainHandler.post { result.success(info) }
                            }
                        }
                    }
                    "maximizeMediaVolume" -> {
                        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                        if (savedMediaVolume == null) {
                            savedMediaVolume = am.getStreamVolume(AudioManager.STREAM_MUSIC)
                        }
                        am.setStreamVolume(AudioManager.STREAM_MUSIC, max, 0)
                        val now = am.getStreamVolume(AudioManager.STREAM_MUSIC)
                        result.success(mapOf("volume" to now, "max" to max))
                    }
                    "restoreMediaVolume" -> {
                        val saved = savedMediaVolume
                        if (saved != null) {
                            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                            am.setStreamVolume(AudioManager.STREAM_MUSIC, saved, 0)
                            savedMediaVolume = null
                        }
                        result.success(true)
                    }
                    "keepScreenOn" -> {
                        if (call.argument<Boolean>("on") == true) {
                            window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(true)
                    }
                    "deleteFile" -> {
                        val path = call.argument<String>("path")
                        result.success(path != null && File(path).delete())
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("BOA_NATIVE", e.message ?: e.toString(), null)
            }
        }

        EventChannel(messenger, "baalshravya/boa_noise").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                noiseSink = events
                startNoiseMeterOrRequestPermission()
            }

            override fun onCancel(arguments: Any?) {
                noiseSink = null
                stopNoiseMeter()
            }
        })
    }

    private fun hasMicPermission(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    private fun startNoiseMeterOrRequestPermission() {
        if (!hasMicPermission()) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQ_MIC)
            }
            return
        }
        if (noiseMeter != null) return
        val meter = BoaNoiseMeter { dbfs -> mainHandler.post { noiseSink?.success(dbfs) } }
        if (meter.start()) {
            noiseMeter = meter
        } else {
            noiseSink?.error("UNAVAILABLE", "Microphone unavailable", null)
        }
    }

    private fun stopNoiseMeter() {
        noiseMeter?.stop()
        noiseMeter = null
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQ_MIC) return
        if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            if (noiseSink != null) startNoiseMeterOrRequestPermission()
        } else {
            noiseSink?.error("PERMISSION_DENIED", "Microphone permission denied", null)
        }
    }

    override fun onDestroy() {
        stopNoiseMeter()
        encoder?.stop(deleteFile = false) {}
        encoder = null
        super.onDestroy()
    }

    companion object {
        private const val REQ_MIC = 7311
    }
}
