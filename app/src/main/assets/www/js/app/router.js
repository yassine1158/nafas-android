/* Router: one page per feature, chosen by the address (#money, #health, #explore…).
   Each feature file declares its pages with page(id, {...}):
     tab     which bottom-bar tab lights up (defaults to the page itself)
     parent  the page the back arrow returns to; a page with a parent is a sub-page (a function may decide)
     title   translation key, or a function, for the sub-page bar
     bar     true to show the community bar
     group   'com' for community pages
     ok      returns false when the page can't open (then the parent opens)
     render  draws the page; tick(n) runs every second while it is open
   Features also put their event wiring in onInit(fn); boot.js runs them all once. */
const PAGES = {};
const INITS = [];
const onInit = f => INITS.push(f);
function page(id, def) { PAGES[id] = Object.assign({ tab: id }, def); }
const val = v => (typeof v === 'function' ? v() : v);

let lastView = '';
function currentView() { const h = location.hash.slice(1); return PAGES[h] ? h : 'home'; }
function go(id) { if (location.hash === '#' + id) showView(); else location.hash = id; }

function enterApp() {
  $('#intro').hidden = true;
  $('#ob').hidden = true;
  $('#app').hidden = false;
  $('#top').hidden = false;
  navReset();
  showView();
  applyLang();
}

function showView() {
  const v = currentView(), pg = PAGES[v];
  if (pg.ok && !pg.ok()) { location.replace('#' + (val(pg.parent) || 'home')); return; }
  if (lastView && lastView !== v && PAGES[lastView].leave) PAGES[lastView].leave();
  const y = navArrive(v); // js/app/nav.js: where this page should be scrolled (null: stay)
  const parent = val(pg.parent), bar = val(pg.bar);
  $$('[data-view]').forEach(s => { s.hidden = s.dataset.view !== v; });
  $$('.top nav a').forEach(a => { if (a.dataset.tab === pg.tab) a.setAttribute('aria-current', 'page'); else a.removeAttribute('aria-current'); });
  $$('#cmBar [data-cm]').forEach(a => { if (a.dataset.cm === v && bar) a.setAttribute('aria-current', 'page'); else a.removeAttribute('aria-current'); });
  const b = document.body.dataset;
  b.page = v; b.tab = pg.tab;
  if (parent) b.sub = '1'; else delete b.sub;
  if (pg.group) b.group = pg.group; else delete b.group;
  $('#subBar').hidden = !parent;
  $('#cmBar').hidden = !bar;
  $('#subBack').setAttribute('href', '#' + (parent || 'home'));
  lastView = v;
  if (pg.enter) pg.enter();
  renderAll();
  if (y !== null) navScrollTo(y);
}
function setTitle() {
  const pg = PAGES[currentView()], ti = val(pg.title);
  $('#subT').textContent = !ti ? '' : typeof pg.title === 'function' ? ti : t(ti);
  $('#subX').innerHTML = pg.extra ? pg.extra() : '';
}
function renderAll() {
  if (!state.profile || $('#app').hidden) return;
  const pg = PAGES[currentView()];
  setTitle();
  if (pg.render) pg.render();
  fitText();
}
