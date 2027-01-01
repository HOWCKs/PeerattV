package com.howcks.peerattv

import com.howcks.peerattv.kodi.KodiHostChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var kodiHostChannel: KodiHostChannel? = null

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
