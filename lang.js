// The website's language: the one picked on the page, else the first of the browser's languages that the app
// speaks (Arabic from Tunisia is Tunisian), else English. Its article shows; the others stay on the page,
// hidden. The page comes with English showing; without JavaScript every language shows, English first, one
// after another (a <noscript> style), and the picker stays hidden.
(function () {
  'use strict';

  /** The language to show: [chosen] if the app speaks it, else the first of [wanted] it speaks, else English. */
  function pick(wanted, langs, chosen) {
    if (chosen && langs.includes(chosen)) return chosen;
    for (const w of wanted || []) {
      const tag = String(w).toLowerCase();
      if (langs.includes(tag)) return tag;
      if (tag.startsWith('ar-tn') && langs.includes('aeb')) return 'aeb';
      const base = tag.split('-')[0];
      if (langs.includes(base)) return base;
    }
    return 'en';
  }

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = { pick };
    return;
  }

  const articles = Array.from(document.querySelectorAll('article.l'));
  const select = document.getElementById('lang');
  if (!articles.length || !select) return;
  const langs = articles.map((a) => a.dataset.l);
  let saved = null;
  try {
    saved = localStorage.getItem('nafas.site.lang');
  } catch (e) {
    // Storage may be off: the browser's languages decide.
  }

  function show(l) {
    let shown = articles[0];
    for (const a of articles) {
      a.hidden = a.dataset.l !== l;
      if (a.dataset.l === l) shown = a;
    }
    document.documentElement.lang = shown.lang;
    document.documentElement.dir = shown.dir;
    if (shown.dataset.title) document.title = shown.dataset.title;
    select.value = l;
    select.setAttribute('aria-label', shown.dataset.langLabel || 'Language');
  }

  const query = new URLSearchParams(location.search).get('lang');
  show(pick(navigator.languages || [navigator.language], langs, query || saved));
  select.hidden = false;
  select.addEventListener('change', () => {
    const l = select.value;
    show(l);
    try {
      localStorage.setItem('nafas.site.lang', l);
    } catch (e) {
      // Not kept: the page still shows it.
    }
    const url = new URL(location.href);
    url.searchParams.set('lang', l);
    history.replaceState(null, '', url);
  });
})();
