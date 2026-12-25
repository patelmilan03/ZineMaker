package dev.placeholder.zinemaker

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.speech.RecognitionListener
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.view.KeyEvent
import android.view.WindowManager
import androidx.annotation.RequiresApi
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * Channel `zinemaker/hands` (lib/data/services/hands_free.dart): folding without touching the phone.
 * Speech goes only to the recogniser that runs on the phone itself; without one there is no voice.
 * What it hears is passed to Dart and never stored or logged.
 */
class HandsFree(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "zinemaker/hands")
    private val main = Handler(Looper.getMainLooper())
    private var volumeKeys = false

    private var recognizer: SpeechRecognizer? = null
    private var language = "en-US"
    private var failures = 0
    private var asking: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "voiceAvailable" -> result.success(voiceAvailable())
                "listen" -> listen(result)
                "stopListening" -> {
                    stopListening()
                    result.success(null)
                }
                "volumeKeys" -> {
                    volumeKeys = call.arguments as Boolean
                    result.success(null)
                }
                "keepAwake" -> {
                    val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                    if (call.arguments as Boolean) activity.window.addFlags(flag) else activity.window.clearFlags(flag)
                    result.success(null)
                }
                "openSettings" -> {
                    activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", activity.packageName, null)))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** True when the key was a volume button we use, so the volume stays as it is. */
    fun onKey(event: KeyEvent): Boolean {
        val up = event.keyCode == KeyEvent.KEYCODE_VOLUME_UP
        if (!volumeKeys || (!up && event.keyCode != KeyEvent.KEYCODE_VOLUME_DOWN)) return false
        // Holding the button down is one press.
        if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) channel.invokeMethod("volume", up)
        return true
    }

    fun onPermission(requestCode: Int, grants: IntArray) {
        if (requestCode != MIC_REQUEST) return
        val result = asking ?: return
        asking = null
        when {
            grants.firstOrNull() == PackageManager.PERMISSION_GRANTED -> start(result)
            // Android won't show its question again; only its settings can change the answer.
            !activity.shouldShowRequestPermissionRationale(Manifest.permission.RECORD_AUDIO) -> result.success("blocked")
            else -> result.success("denied")
        }
    }

    fun close() {
        stopListening()
        channel.setMethodCallHandler(null)
    }

    private fun voiceAvailable() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && SpeechRecognizer.isOnDeviceRecognitionAvailable(activity)

    private fun listen(result: MethodChannel.Result) {
        if (!voiceAvailable()) return result.success("unavailable")
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) return start(result)
        if (asking != null) return result.success("denied")
        asking = result
        activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), MIC_REQUEST)
    }

    private fun start(result: MethodChannel.Result) {
        stopListening()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return result.success("unavailable")
        val r = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
        recognizer = r
        r.setRecognitionListener(Listener(r))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pickLanguage(r, result)
        } else {
            begin(r)
            result.success("listening")
        }
    }

    /** The two words are English, so it needs an English voice pack on the phone. */
    @RequiresApi(Build.VERSION_CODES.TIRAMISU)
    private fun pickLanguage(r: SpeechRecognizer, result: MethodChannel.Result) {
        var answered = false
        fun answer(tag: String?) {
            if (answered) return
            answered = true
            if (recognizer !== r) return result.success("stopped")
            if (tag == null) {
                stopListening()
                return result.success("unavailable")
            }
            language = tag
            begin(r)
            result.success("listening")
        }
        fun english(tags: List<String>): String? {
            val own = Locale.getDefault().toLanguageTag()
            return tags.firstOrNull { it == own && it.startsWith("en") } ?: tags.firstOrNull { it == "en-US" } ?: tags.firstOrNull { it.startsWith("en") }
        }
        r.checkRecognitionSupport(intent(), activity.mainExecutor, object : RecognitionSupportCallback {
            override fun onSupportResult(support: RecognitionSupport) {
                val here = english(support.installedOnDeviceLanguages)
                val later = english(support.pendingOnDeviceLanguages) ?: english(support.supportedOnDeviceLanguages)
                if (here != null || later == null || answered) return answer(here)
                answered = true
                if (recognizer !== r) return result.success("stopped")
                language = later
                r.triggerModelDownload(intent())
                result.success("downloading")
                // The download carries on by itself; trying again finds out how it went.
                main.postDelayed({ if (recognizer === r) stopListening() }, 1000)
            }

            // Not every phone can say; then listening itself shows whether it works.
            override fun onError(error: Int) = answer("en-US")
        })
        main.postDelayed({ answer("en-US") }, 3000)
    }

    private fun intent() = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
        // The step should change as the word is said, not after a pause.
        putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            putStringArrayListExtra(RecognizerIntent.EXTRA_BIASING_STRINGS, arrayListOf("next", "back"))
            // One long session where the phone can do it, instead of a new one after every pause.
            putExtra(RecognizerIntent.EXTRA_SEGMENTED_SESSION, RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 60_000)
        }
    }

    private fun begin(r: SpeechRecognizer) {
        if (recognizer === r) r.startListening(intent())
    }

    private fun stopListening() {
        val r = recognizer ?: return
        recognizer = null
        r.cancel()
        r.destroy()
    }

    /** Listens on until it is stopped: Android ends a session after every pause. */
    private inner class Listener(private val r: SpeechRecognizer) : RecognitionListener {
        private fun heard(results: Bundle?, done: Boolean) {
            if (recognizer !== r) return
            failures = 0
            val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull().orEmpty()
            channel.invokeMethod("heard", mapOf("text" to text, "done" to done))
        }

        private fun again(delayMs: Long) {
            main.postDelayed({ begin(r) }, delayMs)
        }

        override fun onPartialResults(partialResults: Bundle?) = heard(partialResults, false)

        override fun onSegmentResults(segmentResults: Bundle) = heard(segmentResults, true)

        override fun onResults(results: Bundle?) {
            heard(results, true)
            again(50)
        }

        override fun onEndOfSegmentedSession() {
            heard(null, true)
            again(50)
        }

        override fun onError(error: Int) {
            if (recognizer !== r) return
            when (error) {
                SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> {
                    heard(null, true) // the utterance is over
                    again(50)
                }
                else -> {
                    if (error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS || ++failures > MAX_FAILURES) {
                        failures = 0
                        stopListening()
                        channel.invokeMethod("stopped", null)
                    } else {
                        again(400L * failures)
                    }
                }
            }
        }

        override fun onReadyForSpeech(params: Bundle?) = Unit
        override fun onBeginningOfSpeech() = Unit
        override fun onRmsChanged(rmsdB: Float) = Unit
        override fun onBufferReceived(buffer: ByteArray?) = Unit
        override fun onEndOfSpeech() = Unit
        override fun onEvent(eventType: Int, params: Bundle?) = Unit
    }

    private companion object {
        const val MIC_REQUEST = 4702
        const val MAX_FAILURES = 5
    }
}
