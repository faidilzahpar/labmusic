package com.ulbi.labmusic

import android.media.audiofx.BassBoost
import android.media.audiofx.Virtualizer
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val CHANNEL = "com.labmusic.app/audio_effects"
    }

    private var bassBoost: BassBoost? = null
    private var virtualizer: Virtualizer? = null
    private var attachedSessionId: Int = -1
    private var currentSessionId: Int = -1

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "initEffects" -> {
                        val sessionId = call.argument<Int>("sessionId")
                        if (sessionId == null || sessionId <= 0) {
                            result.success(
                                mapOf(
                                    "bassBoostSupported" to false,
                                    "virtualizerSupported" to false
                                )
                            )
                            return@setMethodCallHandler
                        }
                        result.success(initEffects(sessionId))
                    }

                    "setBassBoost" -> {
                        val strength = (call.argument<Int>("strength") ?: 0).coerceIn(0, 1000)
                        result.success(setBassBoost(strength))
                    }

                    "setVirtualizer" -> {
                        val strength = (call.argument<Int>("strength") ?: 0).coerceIn(0, 1000)
                        result.success(setVirtualizer(strength))
                    }

                    "releaseEffects" -> {
                        releaseEffects()
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun initEffects(sessionId: Int): Map<String, Boolean> {
        currentSessionId = sessionId
        // Jangan release & re-create jika sessionId tidak berubah (mencegah audio pop/click)
        if (attachedSessionId == sessionId && (bassBoost != null || virtualizer != null)) {
            return mapOf(
                "bassBoostSupported" to (bassBoost?.strengthSupported == true),
                "virtualizerSupported" to (@Suppress("DEPRECATION") virtualizer?.strengthSupported == true)
            )
        }

        releaseEffects()
        attachedSessionId = sessionId

        var bassBoostSupported = false
        var virtualizerSupported = false

        try {
            val bb = BassBoost(0, sessionId)
            bassBoostSupported = bb.strengthSupported
            bb.enabled = false
            bassBoost = bb
        } catch (_: Throwable) {
            bassBoost = null
            bassBoostSupported = false
        }

        try {
            @Suppress("DEPRECATION")
            val virt = Virtualizer(0, sessionId)
            @Suppress("DEPRECATION")
            virtualizerSupported = virt.strengthSupported
            virt.enabled = false
            virtualizer = virt
        } catch (_: Throwable) {
            virtualizer = null
            virtualizerSupported = false
        }

        return mapOf(
            "bassBoostSupported" to bassBoostSupported,
            "virtualizerSupported" to virtualizerSupported
        )
    }

    private fun setBassBoost(strength: Int): Boolean {
        if (bassBoost == null && currentSessionId > 0 && strength > 0) {
            initEffects(currentSessionId)
        }
        val bb = bassBoost ?: return false
        return try {
            val shouldEnable = strength > 0
            if (bb.enabled != shouldEnable) {
                bb.enabled = shouldEnable
            }
            if (shouldEnable) {
                bb.setStrength(strength.toShort())
            }
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun setVirtualizer(strength: Int): Boolean {
        if (virtualizer == null && currentSessionId > 0 && strength > 0) {
            initEffects(currentSessionId)
        }
        val virt = virtualizer ?: return false
        return try {
            val shouldEnable = strength > 0
            if (virt.enabled != shouldEnable) {
                virt.enabled = shouldEnable
            }
            if (shouldEnable) {
                @Suppress("DEPRECATION")
                virt.setStrength(strength.toShort())
            }
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun releaseEffects() {
        try {
            bassBoost?.release()
        } catch (_: Throwable) {
        }
        bassBoost = null

        try {
            virtualizer?.release()
        } catch (_: Throwable) {
        }
        virtualizer = null
        attachedSessionId = -1
    }

    override fun onDestroy() {
        releaseEffects()
        super.onDestroy()
    }
}
