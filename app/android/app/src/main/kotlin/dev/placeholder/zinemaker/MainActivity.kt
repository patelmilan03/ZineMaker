package dev.placeholder.zinemaker

import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    // One background thread: pages are encoded one at a time, off the UI thread.
    private val encoderThread = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zinemaker/jpeg").setMethodCallHandler { call, result ->
            if (call.method == "deviceInfo") {
                result.success(
                    mapOf(
                        "manufacturer" to android.os.Build.MANUFACTURER,
                        "model" to android.os.Build.MODEL,
                        "sdkInt" to android.os.Build.VERSION.SDK_INT,
                        "cpus" to Runtime.getRuntime().availableProcessors(),
                    ),
                )
                return@setMethodCallHandler
            }
            if (call.method == "externalFilesDir") {
                // Where the export check saves its PDF, so it can be pulled with adb.
                result.success(getExternalFilesDir(null)?.absolutePath)
                return@setMethodCallHandler
            }
            if (call.method != "encodeRgba") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val width = call.argument<Int>("width")!!
            val height = call.argument<Int>("height")!!
            val quality = call.argument<Int>("quality")!!
            val rgba = call.argument<ByteArray>("rgba")!!
            encoderThread.execute {
                try {
                    val start = SystemClock.elapsedRealtimeNanos()
                    // ARGB_8888 stores bytes in memory as R,G,B,A, so the RGBA buffer
                    // from dart:ui copies in directly. Pages are opaque, so the
                    // premultiplied-alpha difference does not matter.
                    val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                    bitmap.copyPixelsFromBuffer(ByteBuffer.wrap(rgba))
                    val out = ByteArrayOutputStream(rgba.size / 8)
                    bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
                    bitmap.recycle()
                    val bytes = out.toByteArray()
                    val nativeMicros = (SystemClock.elapsedRealtimeNanos() - start) / 1000
                    mainHandler.post { result.success(mapOf("jpeg" to bytes, "nativeMicros" to nativeMicros)) }
                } catch (e: Throwable) {
                    mainHandler.post { result.error("encode_failed", e.toString(), null) }
                }
            }
        }
    }

    override fun onDestroy() {
        encoderThread.shutdown()
        super.onDestroy()
    }
}
