package com.nafas.app

import android.annotation.SuppressLint
import android.annotation.TargetApi
import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.webkit.JavascriptInterface
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import androidx.webkit.WebViewAssetLoader
import org.json.JSONObject

/**
 * Nafas inside a WebView. The web app's files live in assets/www and are served from
 * https://appassets.androidplatform.net, a secure address, so saving on the phone,
 * the face-photo journal and encryption all work as in a browser.
 */
class MainActivity : Activity() {

    private lateinit var web: WebView
    private var fileCallback: ValueCallback<Array<Uri>>? = null

    // The system bars' sizes in CSS pixels, as JSON {t, r, b, l}, for js/app/insets.js.
    // Read from the page's JavaBridge thread, written on the main thread.
    @Volatile private var bars = "null"

    /** What the page can ask the app: window.NafasAndroid in JavaScript. */
    inner class Bridge {
        @JavascriptInterface
        fun insets(): String = bars
    }

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val loader = WebViewAssetLoader.Builder()
            .addPathHandler("/assets/", WebViewAssetLoader.AssetsPathHandler(this))
            .build()

        web = WebView(this).apply {
            setBackgroundColor(Color.parseColor("#1846D1"))
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true      // the app saves your progress in localStorage
            settings.databaseEnabled = true
            settings.mediaPlaybackRequiresUserGesture = false
            settings.allowFileAccess = false
            settings.allowContentAccess = false
            webViewClient = object : WebViewClient() {
                override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? =
                    loader.shouldInterceptRequest(request.url)

                // links to other sites open in the phone's browser
                override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                    val url = request.url
                    if (url.host == "appassets.androidplatform.net") return false
                    startActivity(Intent(Intent.ACTION_VIEW, url))
                    return true
                }
            }
            webChromeClient = object : WebChromeClient() {
                // "Take a photo" and "Add a photo" buttons
                override fun onShowFileChooser(view: WebView, callback: ValueCallback<Array<Uri>>, params: FileChooserParams): Boolean {
                    fileCallback?.onReceiveValue(null)
                    fileCallback = callback
                    return try {
                        startActivityForResult(params.createIntent(), PICK_FILE)
                        true
                    } catch (e: Exception) {
                        fileCallback = null
                        false
                    }
                }
            }
        }

        web.addJavascriptInterface(Bridge(), "NafasAndroid")

        // The WebView ignores padding, so it sits in a frame: the frame's padding is what moves it.
        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.parseColor("#1846D1"))
            addView(web, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        }
        setContentView(root)
        // Android 11+: edge to edge, like Android 15 forces. Below that the system keeps the page
        // between the bars (status bar in the theme's cobalt) and the keyboard resizes the window.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) edgeToEdge(root)

        if (savedInstanceState != null) web.restoreState(savedInstanceState)
        else web.loadUrl(START)
    }

    /**
     * The page draws under the status bar and the navigation bar, like on a phone browser in full
     * screen, and pads itself by their sizes (CSS --sat/--sab… set by js/app/insets.js), so the cobalt
     * band runs up behind the clock and the tab bar down behind the buttons. The keyboard is the
     * frame's bottom padding: the page shrinks above it.
     */
    @TargetApi(Build.VERSION_CODES.R)
    private fun edgeToEdge(root: FrameLayout) {
        window.setDecorFitsSystemWindows(false)
        @Suppress("DEPRECATION")
        window.statusBarColor = Color.TRANSPARENT
        @Suppress("DEPRECATION")
        window.navigationBarColor = Color.TRANSPARENT
        // white clock and icons on the cobalt band
        window.insetsController?.setSystemBarsAppearance(0, WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS)
        root.setOnApplyWindowInsetsListener { v, insets ->
            val sys = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
            val ime = insets.getInsets(WindowInsets.Type.ime()).bottom
            v.setPadding(0, 0, 0, ime)
            val d = resources.displayMetrics.density.toDouble()
            bars = JSONObject()
                .put("t", sys.top / d)
                .put("r", sys.right / d)
                .put("b", if (ime > 0) 0.0 else sys.bottom / d) // the keyboard covers the navigation bar
                .put("l", sys.left / d)
                .toString()
            web.evaluateJavascript("window.nafasInsets&&nafasInsets($bars)", null)
            WindowInsets.CONSUMED
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        web.saveState(outState)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == PICK_FILE) {
            fileCallback?.onReceiveValue(WebChromeClient.FileChooserParams.parseResult(resultCode, data))
            fileCallback = null
            return
        }
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    // the phone's back button goes back through the app's pages
    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        if (web.canGoBack()) web.goBack()
        else {
            @Suppress("DEPRECATION")
            super.onBackPressed()
        }
    }

    override fun onDestroy() {
        web.destroy()
        super.onDestroy()
    }

    companion object {
        private const val PICK_FILE = 41
        private const val START = "https://appassets.androidplatform.net/assets/www/index.html"
    }
}
