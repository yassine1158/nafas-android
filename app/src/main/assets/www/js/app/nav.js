/* Going back, as in an Android app.
   The phone's Back button (MainActivity calls window.nafasBack()) first closes what is open on top
   (a window, the celebration, a story, the craving screen, a workout, a game, a post's menu), then
   goes back through the pages you visited: a sub-page or a profile returns to where you came from,
   at the same place on the page; a tab returns to Today; Today leaves the app. In the intro and the
   onboarding it goes to the previous slide or step.
   The app keeps its own list of visited pages (navS.stack) instead of the browser history, so tabs
   don't pile up. Each entry is {k, v, p}: a key, the page, and for a profile, post or chat the one it
   showed (com.view). navS.y remembers how far each page was scrolled. */
const navS = { stack: [], y: {}, touched: false };
const NAV_P = { user: 1, post: 1, chat: 1 }; // pages that show one person, post or chat
const navKey = v => (NAV_P[v] ? v + ':' + (com.view[v] || '') : v);
const navEntry = v => ({ k: navKey(v), v, p: NAV_P[v] ? com.view[v] || '' : null });
const navTop = () => navS.stack[navS.stack.length - 1];

// A page without a parent (Today, a tab, a community bar page): Today, its tab, then the page.
function navRoot(v) {
  const home = navEntry('home');
  if (v === 'home') return [home];
  const tab = PAGES[v].tab;
  return tab && tab !== v && tab !== 'home' && PAGES[tab] && !val(PAGES[tab].parent) ? [home, navEntry(tab), navEntry(v)] : [home, navEntry(v)];
}
// The pages above v, then v (the app opened straight on a sub-page).
function navChain(v, depth = 0) {
  const parent = val(PAGES[v].parent);
  return parent && depth < 8 ? [...navChain(parent, depth + 1), navEntry(v)] : navRoot(v);
}

/* showView() calls this for the page it is about to show, before the switch. It remembers where the
   page you leave was scrolled and returns where the new one should be: null to stay (the same page
   again), 0 for a page opened anew, or the remembered place for a tab and for a page you go back to. */
function navArrive(v) {
  const k = navKey(v), top = navTop();
  if (top && top.k === k) return null;
  if (top) navS.y[top.k] = window.scrollY;
  if (!val(PAGES[v].parent)) { navS.stack = navRoot(v); return navS.y[k] || 0; }
  const i = navS.stack.findIndex(e => e.k === k);
  if (i >= 0) { navS.stack.length = i + 1; return navS.y[k] || 0; }
  if (!navS.stack.length) navS.stack = navChain(val(PAGES[v].parent));
  navS.stack.push(navEntry(v));
  delete navS.y[k];
  return 0;
}
function navReset() { navS.stack = []; navS.y = {}; }

// Scroll to y once the page is drawn; try again for a few frames while the page is still too short,
// unless the person touches the screen.
function navScrollTo(y) {
  window.scrollTo(0, y);
  if (!y) return;
  let n = 0;
  navS.touched = false;
  const again = () => {
    if (navS.touched || n++ > 20 || Math.abs(window.scrollY - y) <= 1) return;
    window.scrollTo(0, y);
    requestAnimationFrame(again);
  };
  requestAnimationFrame(again);
}

// The page before this one, or Today. False on Today.
function navBack() {
  const s = navS.stack;
  if (s.length > 1) {
    const e = s[s.length - 2];
    if (NAV_P[e.v] && e.p) openView(e.v, e.p); else go(e.v);
    return true;
  }
  if (currentView() !== 'home') { go('home'); return true; }
  return false;
}

// Close what is open on top of the page. False when nothing was open.
function closeLayer() {
  const dlg = [...document.querySelectorAll('dialog[open]')].pop();
  if (dlg) { dlg.close(); return true; }
  for (const [id, close] of [['party', closeParty], ['story', closeStory], ['sos', closeSos], ['work', closeWork], ['game', closeGame]]) {
    const el = document.getElementById(id);
    if (el.hidden) continue;
    close();
    if (!el.hidden) { el.hidden = true; document.body.style.overflow = ''; } // never leave it stuck open
    return true;
  }
  if (com.menu) { com.menu = null; renderAll(); return true; }
  return false;
}

// For MainActivity: 'done' when the app handled Back, 'exit' to leave the app, 'web' if something broke
// (then the phone falls back to the browser history).
window.nafasBack = () => {
  try {
    if (closeLayer()) return 'done';
    if (!$('#intro').hidden) { if (slideI > 0) { goSlide(slideI - 1); return 'done'; } return 'exit'; }
    if (!$('#ob').hidden) { obBack(); return 'done'; }
    if ($('#app').hidden) return 'exit';
    return navBack() ? 'done' : 'exit';
  } catch (e) {
    return 'web';
  }
};

onInit(() => {
  // Tapping the tab you are on brings its page back to the top.
  const toTop = e => {
    const a = e.target.closest('a[href^="#"]');
    if (!a || a.getAttribute('href').slice(1) !== currentView()) return;
    e.preventDefault();
    window.scrollTo({ top: 0, behavior: reduced() ? 'auto' : 'smooth' });
  };
  $('.top nav').addEventListener('click', toTop);
  $('#cmBar').addEventListener('click', toTop);
  // The arrow of a sub-page goes back to where you came from.
  $('#subBack').addEventListener('click', e => { e.preventDefault(); navBack(); });
  ['touchstart', 'wheel', 'keydown'].forEach(n => window.addEventListener(n, () => { navS.touched = true; }, { passive: true }));
});
