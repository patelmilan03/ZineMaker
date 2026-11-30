package dev.placeholder.zinemaker

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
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

    // "Save to…" (ACTION_CREATE_DOCUMENT) for exported PDFs: one at a time.
    private var pendingSave: MethodChannel.Result? = null
    private var pendingBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zinemaker/files").setMethodCallHandler { call, result ->
            if (call.method != "saveDocument") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            if (pendingSave != null) {
                result.error("busy", "A save is already open", null)
                return@setMethodCallHandler
            }
            pendingSave = result
            pendingBytes = call.argument<ByteArray>("bytes")
            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = call.argument<String>("mime") ?: "application/pdf"
                putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
            }
            try {
                startActivityForResult(intent, SAVE_REQUEST)
            } catch (e: Throwable) {
                finishSave { it.error("no_picker", e.toString(), null) }
            }
        }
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

    @Deprecated("FlutterActivity is not a ComponentActivity; this is its result path")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != SAVE_REQUEST) return
        val uri: Uri? = data?.data
        val bytes = pendingBytes
        if (resultCode != Activity.RESULT_OK || uri == null || bytes == null) {
            finishSave { it.success(null) } // the user closed the picker
            return
        }
        encoderThread.execute {
            try {
                contentResolver.openOutputStream(uri, "wt")!!.use { it.write(bytes) }
                mainHandler.post { finishSave { it.success(uri.toString()) } }
            } catch (e: Throwable) {
                mainHandler.post { finishSave { it.error("write_failed", e.toString(), null) } }
            }
        }
    }

    private fun finishSave(reply: (MethodChannel.Result) -> Unit) {
        val r = pendingSave
        pendingSave = null
        pendingBytes = null
        if (r != null) reply(r)
    }

    companion object {
        private const val SAVE_REQUEST = 4701
    }

    override fun onDestroy() {
        encoderThread.shutdown()
        super.onDestroy()
    }
}
