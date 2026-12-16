/* Me hub, preferences (language, habits, data) and reasons. */
page('me', { render: () => renderMe() });
page('prefs', { tab: 'me', parent: 'me', title: 'me.settings', render: () => renderPrefs() });
page('reasons', { tab: 'me', parent: 'me', title: 'pf.reasons', render: () => renderChips($('#pfReasons'), state.profile.reasons, true) });

// The hub: who you are, three headline numbers, and a menu to every page.
function renderMe() {
  const s = stats(), mine = typeof comMe === 'function' ? comMe() : null;
  $('#meAv').innerHTML = mine ? avatar(mine.uid, mine.nick) : `<span class="av" style="background:var(--teal2)">${FACE}</span>`;
  $('#meName').textContent = mine && mine.nick ? mine.nick : t('nav.me');
  $('#meSub').textContent = t('c.daysFree', { n: fmtSpan(s.cleanMs) });
  const st = [[fmtInt(s.d), I.dayWord(lang, s.d)], [money(s.money), t('home.saved')], [fmtInt(s.resisted), t('home.resisted')]];
  $('#meStats').innerHTML = st.map(([v, l]) => `<div><b class="fit">${esc(v)}</b><span>${esc(l)}</span></div>`).join('');
  const bs = C.badges(s);
  $('#meBadges').textContent = iso(fmtInt(bs.filter(b => b.earned).length) + ' / ' + fmtInt(bs.length));
  $('#meMod').hidden = !(typeof com !== 'undefined' && com.owner);
}

function renderPrefs() {
  const p = state.profile;
  $('#langSeg').innerHTML = langButtons('setlang');
  if (!$('#pfForm').contains(document.activeElement)) {
    $('#pfQuitAt').value = toLocalInput(p.quitAt);
    $('#pfPerDay').value = p.perDay; $('#pfPerPack').value = p.perPack; $('#pfPackPrice').value = p.packPrice;
    setCur($('#pfCurrency'), p.currency);
  }
  if (typeof renderAccPanel === 'function') renderAccPanel();
}

onInit(() => {
  $('#langSeg').addEventListener('click', e => {
    const b = e.target.closest('[data-setlang]');
    if (!b) return;
    lang = b.dataset.setlang;
    touchProfile({ lang });
    applyLang();
  });
  $('#pfForm').addEventListener('submit', e => {
    e.preventDefault();
    const h = readHabits('pf');
    const q = fromLocalInput($('#pfQuitAt').value);
    const okQ = validQuit(q);
    setErr('pfQuitAt', okQ ? null : 'quitAt');
    if (!checkHabits(h, 'pf') || !okQ) return;
    document.activeElement.blur();
    touchProfile({ ...h, quitAt: q });
    toast(t('toast.saved'));
  });
  $('#restartBtn').addEventListener('click', restart);
  const pfReasonsChanged = () => touchProfile({ reasons: state.profile.reasons.slice() });
  $('#pfReasons').addEventListener('click', e => chipClick(e, state.profile.reasons, pfReasonsChanged));
  $('#pfOwnAdd').addEventListener('click', () => addOwn($('#pfOwn'), state.profile.reasons, pfReasonsChanged));
  $('#pfOwn').addEventListener('keydown', e => { if (e.key === 'Enter') { e.preventDefault(); addOwn($('#pfOwn'), state.profile.reasons, pfReasonsChanged); } });

  $('#exportBtn').addEventListener('click', () => {
    const text = JSON.stringify({ app: 'nafas', version: 1, profile: state.profile, events: state.events });
    const box = $('#exportText');
    const fallback = () => { box.hidden = false; box.value = text; box.select(); toast(t('toast.copyFail')); };
    try { navigator.clipboard.writeText(text).then(() => toast(t('toast.copied')), fallback); } catch (err) { fallback(); }
  });
  $('#importFile').addEventListener('change', e => {
    const f = e.target.files && e.target.files[0];
    if (!f) return;
    f.text().then(txt => { $('#importText').value = txt; }).catch(() => {});
  });
  $('#importBtn').addEventListener('click', () => {
    const r = C.parseImport($('#importText').value);
    if (!r.ok) { $('#importErr').textContent = t('err.import'); return; }
    $('#importErr').textContent = '';
    const old = new Set(state.events.map(e => e.id));
    state = { profile: { ...r.data.profile, lang: r.data.profile.lang || lang, updatedAt: Date.now() }, events: r.data.events };
    lang = state.profile.lang;
    save(); pushProfile();
    const keep = new Set(state.events.map(e => e.id));
    state.events.forEach(pushEvent);
    old.forEach(id => { if (!keep.has(id)) dropEvent(id); });
    $('#importText').value = '';
    applyLang();
    toast(t('toast.imported'));
  });
  $('#resetBtn').addEventListener('click', () => $('#confirmDlg').showModal());
  $('#confirmNo').addEventListener('click', () => $('#confirmDlg').close());
  $('#confirmYes').addEventListener('click', () => {
    $('#confirmDlg').close();
    if (sync) { sync.prof.delete().catch(() => {}); state.events.forEach(e => dropEvent(e.id)); }
    state = { profile: null, events: [] };
    store.clear();
    photoDB.clear().catch(() => {}).then(loadShots);
    Object.assign(ob, { step: 0, mode: 'now', reasons: [] });
    resetPromise();
    location.hash = '';
    openIntro();
    toast(t('toast.reset'));
  });
});
