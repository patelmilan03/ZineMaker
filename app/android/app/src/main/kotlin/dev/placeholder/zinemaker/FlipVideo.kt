package dev.placeholder.zinemaker

import android.app.Activity
import android.media.Image
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/** Channel `zinemaker/video` (lib/platform/video/video_encoder.dart): RGBA pictures in, one MP4 out. */
class FlipVideo(private val activity: Activity, messenger: BinaryMessenger) {
    // Its own thread, so a film never holds up saving or page pictures.
    private val thread = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var film: Film? = null // only touched on [thread]

    init {
        MethodChannel(messenger, "zinemaker/video").setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> work(result) { start(call) }
                "frame" -> work(result) {
                    film!!.add(call.argument<ByteArray>("rgba")!!, call.argument<Int>("repeat")!!)
                    null
                }
                "finish" -> work(result) { film!!.finish().also { drop() } }
                "cancel" -> work(result) {
                    drop()
                    null
                }
                else -> result.notImplemented()
            }
        }
    }

    fun close() {
        thread.execute { drop() }
        thread.shutdown()
    }

    private fun work(result: MethodChannel.Result, block: () -> Any?) = thread.execute {
        try {
            val answer = block()
            main.post { result.success(answer) }
        } catch (e: Throwable) {
            drop()
            main.post { result.error("video_failed", e.toString(), null) }
        }
    }

    private fun start(call: MethodCall): Boolean {
        drop()
        val width = call.argument<Int>("width")!!
        val height = call.argument<Int>("height")!!
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
            setInteger(MediaFormat.KEY_FRAME_RATE, call.argument<Int>("fps")!!)
            setInteger(MediaFormat.KEY_BIT_RATE, width * height * 4) // 8 Mbit/s at 1080p
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
            // What toYuv() below makes; without these some players guess washed-out colours.
            setInteger(MediaFormat.KEY_COLOR_STANDARD, MediaFormat.COLOR_STANDARD_BT709)
            setInteger(MediaFormat.KEY_COLOR_RANGE, MediaFormat.COLOR_RANGE_LIMITED)
            setInteger(MediaFormat.KEY_COLOR_TRANSFER, MediaFormat.COLOR_TRANSFER_SDR_VIDEO)
        }
        val encoder = MediaCodecList(MediaCodecList.REGULAR_CODECS).findEncoderForFormat(format) ?: return false
        film = Film(encoder, format, File(activity.cacheDir, "flip-video.mp4"))
        keepScreenOn(true)
        return true
    }

    private fun drop() {
        film?.close()
        film = null
        keepScreenOn(false)
    }

    private fun keepScreenOn(on: Boolean) = main.post {
        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        if (on) activity.window.addFlags(flag) else activity.window.clearFlags(flag)
    }
}

private class Film(encoder: String, format: MediaFormat, private val file: File) {
    private val width = format.getInteger(MediaFormat.KEY_WIDTH)
    private val height = format.getInteger(MediaFormat.KEY_HEIGHT)
    private val fps = format.getInteger(MediaFormat.KEY_FRAME_RATE)
    private val luma = ByteArray(width * height)
    private val blue = ByteArray(width * height / 4)
    private val red = ByteArray(width * height / 4)

    private val codec = MediaCodec.createByCodecName(encoder)
    private val muxer: MediaMuxer
    private val info = MediaCodec.BufferInfo()
    private var track = -1
    private var frames = 0L

    init {
        try {
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
            muxer = MediaMuxer(file.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        } catch (e: Throwable) {
            codec.release()
            throw e
        }
    }

    fun add(rgba: ByteArray, repeat: Int) {
        require(rgba.size == width * height * 4) { "wrong frame size" }
        toYuv(rgba)
        repeat(repeat) {
            val i = input()
            // The whole buffer, which is larger than the picture where rows have gaps.
            // Asked for first: it may not be used together with the image.
            val size = codec.getInputBuffer(i)!!.capacity()
            val image = codec.getInputImage(i) ?: error("no input image")
            put(luma, width, image.planes[0])
            put(blue, width / 2, image.planes[1])
            put(red, width / 2, image.planes[2])
            codec.queueInputBuffer(i, 0, size, frames++ * 1_000_000 / fps, 0)
        }
    }

    fun finish(): ByteArray {
        codec.queueInputBuffer(input(), 0, 0, frames * 1_000_000 / fps, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
        val patience = System.nanoTime() + PATIENCE_NS
        while (!drain(10_000)) check(System.nanoTime() < patience) { "the encoder stopped" }
        muxer.stop()
        return file.readBytes()
    }

    fun close() {
        // After a failure each of these may throw as well; all must be tried.
        runCatching { codec.stop() }
        runCatching { codec.release() }
        runCatching { muxer.release() }
        file.delete()
    }

    /** A free input buffer. Output is taken out meanwhile, or the encoder stands still. */
    private fun input(): Int {
        val patience = System.nanoTime() + PATIENCE_NS
        while (true) {
            drain(0)
            val i = codec.dequeueInputBuffer(10_000)
            if (i >= 0) return i
            check(System.nanoTime() < patience) { "the encoder stopped" }
        }
    }

    /** Writes what is ready to the file. True at the end of the film. */
    private fun drain(waitUs: Long): Boolean {
        while (true) {
            val i = codec.dequeueOutputBuffer(info, waitUs)
            if (i == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                track = muxer.addTrack(codec.outputFormat)
                muxer.start()
            } else if (i >= 0) {
                val config = info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0 // already in the track's format
                if (info.size > 0 && !config) muxer.writeSampleData(track, codec.getOutputBuffer(i)!!, info)
                codec.releaseOutputBuffer(i, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return true
            } else {
                return false
            }
        }
    }

    /** RGBA to BT.709 video levels; colour is averaged over 2 by 2 pixels. */
    private fun toYuv(rgba: ByteArray) {
        var at = 0
        for (i in luma.indices) {
            val r = rgba[at].toInt() and 255
            val g = rgba[at + 1].toInt() and 255
            val b = rgba[at + 2].toInt() and 255
            at += 4
            luma[i] = (16 + ((11966 * r + 40254 * g + 4064 * b + 32768) shr 16)).toByte()
        }
        val row = width * 4
        var out = 0
        for (y in 0 until height step 2) {
            var p = y * row
            for (x in 0 until width step 2) {
                var r = 0
                var g = 0
                var b = 0
                for (q in intArrayOf(p, p + 4, p + row, p + row + 4)) {
                    r += rgba[q].toInt() and 255
                    g += rgba[q + 1].toInt() and 255
                    b += rgba[q + 2].toInt() and 255
                }
                p += 8
                blue[out] = (128 + ((-6596 * r - 22189 * g + 28784 * b + 131072) shr 18)).toByte()
                red[out] = (128 + ((28784 * r - 26145 * g - 2639 * b + 131072) shr 18)).toByte()
                out++
            }
        }
    }

    /** Phones lay the planes out differently: with gaps after a row, or two colours interleaved. */
    private fun put(from: ByteArray, w: Int, plane: Image.Plane) {
        val buffer = plane.buffer
        val step = plane.pixelStride
        for (y in 0 until from.size / w) {
            val start = y * plane.rowStride
            if (step == 1) {
                buffer.position(start)
                buffer.put(from, y * w, w)
            } else {
                for (x in 0 until w) buffer.put(start + x * step, from[y * w + x])
            }
        }
    }

    private companion object {
        const val PATIENCE_NS = 10_000_000_000L
    }
}
