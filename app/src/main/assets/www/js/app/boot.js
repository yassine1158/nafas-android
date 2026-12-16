/* Start: wire every page, then open the app or the intro. Loaded last. */
INITS.forEach(f => f());
window.addEventListener('hashchange', () => { if (state.profile) showView(); });
// Escape closes what is open on top (a window closes itself)
document.addEventListener('keydown', e => { if (e.key === 'Escape' && !document.querySelector('dialog[open]')) closeLayer(); });
// the app puts each page back where it was itself (js/app/nav.js)
if ('scrollRestoration' in history) history.scrollRestoration = 'manual';
let ticks60 = 0;
setInterval(() => {
  if (!state.profile || $('#app').hidden || document.hidden) return;
  ticks60 = (ticks60 + 1) % 60;
  const pg = PAGES[currentView()];
  if (pg.tick) { pg.tick(ticks60); fitText(); }
  if (ticks60 % 5 === 0) checkUnlocks();
}, 1000);
window.addEventListener('resize', () => fitText());
// a font that arrives after the text was fitted changes its width: fit it again
if (document.fonts) document.fonts.addEventListener('loadingdone', () => fitText());
document.addEventListener('visibilitychange', () => { if (!document.hidden && state.profile && !$('#app').hidden) renderAll(); });

if (state.profile) { enterApp(); setTimeout(checkUnlocks, 900); }
else openIntro();
loadShots();
startSync();
startCommunity();
