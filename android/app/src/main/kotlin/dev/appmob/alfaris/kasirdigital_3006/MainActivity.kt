package dev.appmob.alfaris.kasirdigital_3006

import android.media.AudioManager
import android.media.ToneGenerator
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var toneGenerator: ToneGenerator? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BEEP_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "playBeep") {
                playScannerBeep()
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    private fun playScannerBeep() {
        try {
            val generator = toneGenerator
                ?: ToneGenerator(AudioManager.STREAM_MUSIC, 95).also {
                    toneGenerator = it
                }
            generator.startTone(ToneGenerator.TONE_PROP_BEEP, 120)
        } catch (_: Throwable) {
            // Ignore devices without an accessible audio sink.
        }
    }

    override fun onDestroy() {
        try {
            toneGenerator?.release()
        } catch (_: Throwable) {
            // Ignore cleanup exceptions during teardown.
        }
        toneGenerator = null
        super.onDestroy()
    }

    companion object {
        private const val BEEP_CHANNEL = "kasirdigital_3006/scanner_beep"
    }
}
