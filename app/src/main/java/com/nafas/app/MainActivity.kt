package com.nafas.app

import android.annotation.SuppressLint
import android.annotation.TargetApi
import android.app.Activity
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.View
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

    // The system bars' sizes in CSS pixels, as JSON {t, r, b, l, k} (k: the keyboard), for js/app/insets.js.
    // Read from the page's JavaBridge thread, written on the main thread.
    @Volatile private var bars = "null"

    // The navigation buttons: dark ones over a light page, light ones over a dark screen. The page says
    // which (js/app/insets.js); until it does, they follow the phone's dark mode.
    private var navDark = false

    /** What the page can ask the app: window.NafasAndroid in JavaScript. */
    inner class Bridge {
        @JavascriptInterface
        fun insets(): String = bars

        @JavascriptInterface
        fun navIcons(tone: String) {
            runOnUiThread { navDark = tone == "dark"; paintBars() }
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val loader = WebViewAssetLoader.Builder()
            .addPathHandler("/assets/", WebViewAssetLoader.AssetsPathHandler(this))
            .build()

        web = WebView(this).apply {
            setBackgroundColor(getColor(R.color.nafas_band)) // until the page paints: the band's colour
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
        // What shows of the frame is the strip the keyboard slides over: the tab bar's colour.
        val root = FrameLayout(this).apply {
            setBackgroundColor(getColor(R.color.nafas_bar))
            addView(web, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        }
        setContentView(root)
        // Android 11+: edge to edge, like Android 15 forces. Below that the system keeps the page
        // between the bars (status bar in the band colour of themes.xml) and the keyboard resizes the window.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) edgeToEdge(root)
        navDark = (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) != Configuration.UI_MODE_NIGHT_YES
        paintBars()

        // back where the person was (after Android closed the app in the background), else the start page
        if (savedInstanceState == null || web.restoreState(savedInstanceState) == null) web.loadUrl(START)
    }

    /**
     * The bars' icons. The clock and status icons are always white: the page's top is the band (cobalt,
     * or deep blue in dark mode). The navigation buttons follow navDark. Android 8.0 can only draw white
     * buttons, so its navigation bar stays black (themes.xml); 8.1 to 10 colour the bar itself.
     */
    private fun paintBars() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.insetsController?.setSystemBarsAppearance(
                if (navDark) WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS else 0,
                WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS or WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
            )
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            @Suppress("DEPRECATION")
            window.navigationBarColor = getColor(if (navDark) R.color.nafas_bar else R.color.nafas_bar_dark)
            val v = window.decorView
            @Suppress("DEPRECATION")
            v.systemUiVisibility = if (navDark) v.systemUiVisibility or View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR
            else v.systemUiVisibility and View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR.inv()
        }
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
                .put("k", ime / d) // the keyboard's height: while it is open the tab bar steps aside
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

    /**
     * The phone's Back button: the page decides (window.nafasBack in js/app/nav.js). It closes what is
     * open (a window, the craving screen, a workout…) or goes back a page and answers "done"; on Today
     * with nothing open it answers "exit". If the page cannot answer, the browser history is used.
     */
    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        web.evaluateJavascript("window.nafasBack?nafasBack():'web'") { answer ->
            when (answer) {
                "\"done\"" -> Unit
                "\"exit\"" -> leave()
                else -> if (web.canGoBack()) web.goBack() else leave()
            }
        }
    }

    private fun leave() {
        @Suppress("DEPRECATION")
        super.onBackPressed()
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
