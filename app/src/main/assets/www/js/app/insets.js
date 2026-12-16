/* The Android app (MainActivity) shows the page edge to edge, under the status bar and the navigation
   bar, and tells it their sizes: NafasAndroid.insets() at start, then nafasInsets({t, r, b, l, k}) on every
   change (rotation, keyboard; k is the keyboard's height). They become the CSS variables --sat/--sar/--sab/--sal that the
   stylesheets pad with. In a browser there is no NafasAndroid and they stay env(safe-area-inset-*).
   The page also tells the app which colour the navigation buttons need (navIcons, below).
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

  // The navigation buttons are drawn over the page: NafasAndroid.navIcons('dark') on a light page,
  // 'light' on the dark screens (intro, craving, celebration, story, workout, game, an open window)
  // and in dark mode. Told again whenever one of those opens or closes.
  const A = window.NafasAndroid;
  if (!A || typeof A.navIcons !== 'function') return;
  const night = matchMedia('(prefers-color-scheme: dark)');
  let tone = '';
  const icons = () => {
    const th = document.documentElement.dataset.theme;
    const dark = th === 'dark' || (th !== 'light' && night.matches) || !!document.querySelector('dialog[open]') ||
      ['intro', 'sos', 'party', 'story', 'work', 'game'].some(id => { const e = document.getElementById(id); return !!e && !e.hidden; });
    const t = dark ? 'light' : 'dark';
    if (t === tone) return;
    tone = t;
    try { A.navIcons(t); } catch (e) { /* the app could not take it: the bar keeps its colour */ }
  };
  new MutationObserver(icons).observe(document.documentElement, { subtree: true, attributes: true, attributeFilter: ['hidden', 'open', 'data-theme'] });
  night.addEventListener('change', icons);
  document.addEventListener('DOMContentLoaded', icons);
})();
