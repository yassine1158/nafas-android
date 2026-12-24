package com.nafas.app

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // An old intent given again counts as a plain start, for the notifications plugin as for the app: the
        // page of a notification tapped days ago does not open again.
        if (!Launch.fresh(intent.flags, restored = savedInstanceState != null)) {
            intent = Intent(this, MainActivity::class.java).setAction(Intent.ACTION_MAIN)
        }
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        val start = this.intent
        // The plugins see the tap: the notifications plugin tells the app at once.
        super.onNewIntent(intent)
        // The activity keeps the intent it started with, so that asking later what started the app does not
        // give this tap again.
        setIntent(start)
    }
}
