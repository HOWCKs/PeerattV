package com.howcks.peerattv

import android.os.Bundle
import com.howcks.peerattv.kodi.KodiHostChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var kodiHostChannel: KodiHostChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Install diagnostics before Flutter/NDK startup. Initialization is
        // deliberately non-fatal if this is a build without the Kodi payload.
        PeerattNativeDiagnostics.initialize(this)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        kodiHostChannel = KodiHostChannel.register(this, flutterEngine)
    }

    override fun onDestroy() {
        kodiHostChannel?.dispose()
        kodiHostChannel = null
        super.onDestroy()
    }
}
