/* Saving: everything stays on this device, in localStorage 'nafas.v1' (the photos in IndexedDB). */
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
