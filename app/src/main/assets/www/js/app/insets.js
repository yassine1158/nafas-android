/* The Android app (MainActivity) shows the page edge to edge, under the status bar and the navigation
   bar, and tells it their sizes: NafasAndroid.insets() at start, then nafasInsets({t, r, b, l, k}) on every
   change (rotation, keyboard; k is the keyboard's height). They become the CSS variables --sat/--sar/--sab/--sal that the
   stylesheets pad with. In a browser there is no NafasAndroid and they stay env(safe-area-inset-*).
   Loaded in <head>, so the sizes are there before the first paint. */
(() => {
  const px = n => (typeof n === 'number' && isFinite(n) && n >= 0 ? Math.min(n, 400) : 0) + 'px';
  const put = v => {
    if (!v || typeof v !== 'object') return;
    const s = document.documentElement.style;
    s.setProperty('--sat', px(v.t));
    s.setProperty('--sar', px(v.r));
    s.setProperty('--sab', px(v.b));
    s.setProperty('--sal', px(v.l));
    // k: the keyboard's height; while it is open the tab bar steps aside (css/base.css)
    document.documentElement.classList.toggle('kb', typeof v.k === 'number' && v.k > 0);
  };
  window.nafasInsets = put;
  try {
    if (window.NafasAndroid) put(JSON.parse(window.NafasAndroid.insets()));
  } catch (e) { /* not in the app, or the sizes are not known yet: MainActivity sends them later */ }
})();
