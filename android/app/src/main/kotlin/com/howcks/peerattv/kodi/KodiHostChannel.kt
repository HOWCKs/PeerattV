package com.howcks.peerattv.kodi

import android.app.Activity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler

/** Canal nativo usado somente para iniciar o host Kodi Isolado. */
class KodiHostChannel private constructor(
    private val activity: Activity,
    private val channel: MethodChannel,
) : MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.howcks.peerattv/kodi"

        fun register(
            activity: Activity,
            flutterEngine: FlutterEngine,
        ): KodiHostChannel {
            val channel = MethodChannel(
                flutterEngine.dartExecutor.binaryMessenger,
                CHANNEL_NAME,
            )
            return KodiHostChannel(activity, channel).also {
                channel.setMethodCallHandler(it)
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "startKodiHost") {
            result.notImplemented()
            return
        }

        try {
            KodiHostLauncher(activity).start()
            result.success(true)
        } catch (error: KodiRuntimeUnavailableException) {
            result.error(error.code, error.message, null)
        } catch (error: Exception) {
            result.error(
                "kodi_start_failed",
                error.message ?: "Falha inesperada ao iniciar o Kodi.",
                null,
            )
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }
}
