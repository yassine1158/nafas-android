/* Saving: this device first, the claude.ai account when signed in. */
/* ---------- storage: device first, claude.ai account when signed in ---------- */
const store = {
  get() { try { return JSON.parse(window.localStorage.getItem(KEY)); } catch (e) { return null; } },
  set(v) { try { window.localStorage.setItem(KEY, JSON.stringify(v)); } catch (e) { /* storage blocked: keep in memory */ } },
  clear() { try { window.localStorage.removeItem(KEY); } catch (e) { /* ignore */ } },
};
function loadState() {
  const raw = store.get();
  if (!raw || typeof raw !== 'object') return { profile: null, events: [] };
  const profile = raw.profile && !C.validateProfile(raw.profile).length ? C.cleanProfile(raw.profile) : null;
  const events = Array.isArray(raw.events) ? raw.events.map(C.cleanEvent).filter(Boolean) : [];
  return { profile, events };
}
let state = loadState();
let lang = (state.profile && state.profile.lang) || C.detectLang(navLangs);
const t = (k, v) => I.t(lang, k, v);
const loc = () => I.locale(lang);
const save = () => store.set(state);

let sync = null;
const plain = o => JSON.parse(JSON.stringify(o));
const pushProfile = () => { if (sync && state.profile) sync.prof.set({ p: plain(state.profile) }).catch(() => {}); };
const pushEvent = e => { if (sync) sync.evs.doc(e.id).set(plain(e)).catch(() => {}); };
const dropEvent = id => { if (sync) sync.evs.doc(id).delete().catch(() => {}); };

async function startSync() {
  if (!window.claude || !window.claude.use) return;
  try {
    const [db, user] = await Promise.all([window.claude.use('db'), window.claude.use('user')]);
    if (!db || !user) return;
    const id = await user.id();
    if (!id) return;
    const prof = db.collection('data/users/' + id).doc('profile');
    const evs = db.collection('data/users/' + id + '/lists/events');
    let timer;
    const timeout = new Promise((_, rej) => { timer = setTimeout(() => rej(new Error('timeout')), 10000); });
    const [ps, es] = await Promise.race([Promise.all([prof.get(), evs.get()]), timeout]);
    clearTimeout(timer);
    const cached = (ps.metadata && ps.metadata.fromCache) || (es.metadata && es.metadata.fromCache);
    const rp = ps.exists && ps.data() && ps.data().p;
    const remote = {
      profile: rp && !C.validateProfile(rp).length ? C.cleanProfile(rp) : null,
      events: es.docs.map(d => C.cleanEvent(d.data())).filter(Boolean),
    };
    const wasOnboarding = !state.profile;
    state = C.mergeState(state, remote); save();
    sync = { prof, evs };
    if (!cached) {
      if (state.profile && (!remote.profile || remote.profile.updatedAt < state.profile.updatedAt)) await prof.set({ p: plain(state.profile) });
      const have = new Set(remote.events.map(e => e.id));
      for (const e of state.events) if (!have.has(e.id)) await evs.doc(e.id).set(plain(e));
    }
    if (state.profile && state.profile.lang) lang = state.profile.lang;
    $('#syncNote').dataset.t = 'pf.sync';
    if (wasOnboarding && state.profile) enterApp(); else applyLang();
  } catch (e) { /* account store unavailable: device storage only */ }
}
