package dev.placeholder.zinemaker

import android.app.Activity
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import android.print.PageRange
import android.print.PrintAttributes
import android.print.PrintDocumentAdapter
import android.print.PrintDocumentInfo
import android.print.PrintJob
import android.print.PrintManager
import android.provider.MediaStore
import android.view.KeyEvent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.Executors

/** Hands the share sheet's files to other apps. Its own class, so it can't clash with a plugin's provider. */
class ShareProvider : FileProvider()

private class OutFile(val name: String, val mime: String, val bytes: ByteArray)

class MainActivity : FlutterActivity() {
    // One background thread: pages are encoded one at a time, off the UI thread.
    private val encoderThread = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    // "Save to…" (ACTION_CREATE_DOCUMENT) for exported PDFs: one at a time.
    private var pendingSave: MethodChannel.Result? = null
    private var pendingBytes: ByteArray? = null

    private var flipVideo: FlipVideo? = null
    private var handsFree: HandsFree? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flipVideo = FlipVideo(this, flutterEngine.dartExecutor.binaryMessenger)
        handsFree = HandsFree(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zinemaker/files").setMethodCallHandler { call, result ->
            when (call.method) {
                "saveDocument" -> saveDocument(call, result)
                "shareFiles" -> inBackground(result) {
                    val shared = writeShared(call)
                    mainHandler.post { openShare(shared, result) }
                }
                "saveToGallery" -> inBackground(result) {
                    saveToGallery(call)
                    mainHandler.post { result.success(true) }
                }
                "printPdf" -> printPdf(call, result)
                else -> result.notImplemented()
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

    private fun saveDocument(call: MethodCall, result: MethodChannel.Result) {
        if (pendingSave != null) {
            result.error("busy", "A save is already open", null)
            return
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

    private fun inBackground(result: MethodChannel.Result, work: () -> Unit) = encoderThread.execute {
        try {
            work()
        } catch (e: Throwable) {
            mainHandler.post { result.error("failed", e.toString(), null) }
        }
    }

    private fun filesOf(call: MethodCall): List<OutFile> =
        call.argument<List<Map<String, Any>>>("files")!!.map {
            OutFile(File(it["name"] as String).name, it["mime"] as String, it["bytes"] as ByteArray)
        }

    /** Copies for the share sheet, in a cache folder only ShareProvider can hand out. */
    private fun writeShared(call: MethodCall): List<Pair<Uri, String>> {
        val dir = File(cacheDir, "shared").apply {
            deleteRecursively() // the last share's copies
            mkdirs()
        }
        return filesOf(call).map {
            val file = File(dir, it.name).apply { writeBytes(it.bytes) }
            FileProvider.getUriForFile(this, "$packageName.share", file) to it.mime
        }
    }

    private fun openShare(files: List<Pair<Uri, String>>, result: MethodChannel.Result) {
        val uris = ArrayList(files.map { it.first })
        val send = Intent(if (uris.size == 1) Intent.ACTION_SEND else Intent.ACTION_SEND_MULTIPLE).apply {
            type = files.first().second
            if (uris.size == 1) putExtra(Intent.EXTRA_STREAM, uris.first()) else putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
            // The preview and the chosen app both read the files through this.
            clipData = ClipData.newUri(contentResolver, null, uris.first()).apply { uris.drop(1).forEach { addItem(ClipData.Item(it)) } }
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        try {
            startActivity(Intent.createChooser(send, null))
            result.success(true)
        } catch (e: Throwable) {
            result.error("no_share", e.toString(), null)
        }
    }

    /** Into the AmaaZine album. Needs Android 10, where apps add pictures and videos without a permission. */
    private fun saveToGallery(call: MethodCall) {
        check(Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) { "needs Android 10" }
        for (file in filesOf(call)) {
            val video = file.mime.startsWith("video/")
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, file.name)
                put(MediaStore.MediaColumns.MIME_TYPE, file.mime)
                put(MediaStore.MediaColumns.RELATIVE_PATH, if (video) "Movies/AmaaZine" else "Pictures/AmaaZine")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(
                if (video) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                values,
            )!!
            try {
                contentResolver.openOutputStream(uri)!!.use { it.write(file.bytes) }
            } catch (e: Throwable) {
                contentResolver.delete(uri, null, null)
                throw e
            }
            contentResolver.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
        }
    }

    private fun printPdf(call: MethodCall, result: MethodChannel.Result) {
        val name = call.argument<String>("name")!!
        val bytes = call.argument<ByteArray>("bytes")!!
        val size = when (call.argument<String>("paper")) {
            "letter" -> PrintAttributes.MediaSize.NA_LETTER
            "a3" -> PrintAttributes.MediaSize.ISO_A3
            "a5" -> PrintAttributes.MediaSize.ISO_A5
            else -> PrintAttributes.MediaSize.ISO_A4
        }
        val attributes = PrintAttributes.Builder()
            .setMediaSize(size.asLandscape())
            .setMinMargins(PrintAttributes.Margins.NO_MARGINS)
            .setColorMode(PrintAttributes.COLOR_MODE_COLOR)
            .setDuplexMode(if (call.argument<Boolean>("twoSided") == true) PrintAttributes.DUPLEX_MODE_SHORT_EDGE else PrintAttributes.DUPLEX_MODE_NONE)
            .build()
        var job: PrintJob? = null
        val adapter = object : PrintDocumentAdapter() {
            override fun onLayout(old: PrintAttributes?, new: PrintAttributes, cancel: CancellationSignal, callback: LayoutResultCallback, extras: Bundle?) {
                if (cancel.isCanceled) callback.onLayoutCancelled()
                else callback.onLayoutFinished(PrintDocumentInfo.Builder(name).setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).build(), true)
            }

            override fun onWrite(pages: Array<PageRange>, target: ParcelFileDescriptor, cancel: CancellationSignal, callback: WriteResultCallback) {
                try {
                    ParcelFileDescriptor.AutoCloseOutputStream(target).use { it.write(bytes) }
                    callback.onWriteFinished(arrayOf(PageRange.ALL_PAGES))
                } catch (e: Throwable) {
                    callback.onWriteFailed(e.message)
                }
            }

            // The print screen closed. A closed screen without printing is a cancelled job.
            override fun onFinish() {
                mainHandler.postDelayed({ result.success(job?.isCancelled == false) }, 300)
            }
        }
        try {
            job = (getSystemService(PRINT_SERVICE) as PrintManager).print(name, adapter, attributes)
        } catch (e: Throwable) {
            result.error("no_print", e.toString(), null)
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

    override fun dispatchKeyEvent(event: KeyEvent): Boolean = handsFree?.onKey(event) == true || super.dispatchKeyEvent(event)

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        handsFree?.onPermission(requestCode, grantResults)
    }

    override fun onDestroy() {
        flipVideo?.close()
        handsFree?.close()
        encoderThread.shutdown()
        super.onDestroy()
    }
}
