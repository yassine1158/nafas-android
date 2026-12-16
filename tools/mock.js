// A stand-in for the community's db, user and assets (js/app/backend.js reads it from
// window.NAFAS_TEST_BACKEND), with sample people and posts, so the pages can be tried locally.
(() => {
  const store = {}, subs = [];
  const now = Date.now(), H = 36e5;
  const seed = {
    'feed/u2': { nick: 'Sami', last: now - H, bio: 'Day by day. Running again!', since: now - 40 * 864e5, posts: [{ id: 'p1', at: now - 2 * H, text: 'Day 12 without smoking. The mornings are the hardest, but coffee tastes better now.', mood: 'proud', day: 12 }, { id: 'p2', at: now - 30 * H, text: 'Any tips for the evening cravings?', mood: 'question' }], replies: [{ id: 'r1', to: 'me1:m1', at: now - H, text: 'Bravo, keep going!' }], hearts: ['me1:m1', 'u3:d1'], stories: [{ id: 's1', at: now - 3 * H, text: 'First run in 5 years 🏃', bg: 2 }], follow: [{ u: 'me1', at: now - 5 * H }] },
    'feed/u3': { nick: 'drleila', last: now - 3 * H, bio: 'Pulmonologist', posts: [{ id: 'd1', at: now - 5 * H, text: 'Nicotine cravings peak in the first 3 days and fade after 2 to 4 weeks. Drink water and move.', mood: 'tip' }], replies: [{ id: 'r2', to: 'u2:p2', at: now - 20 * H, text: 'Try a short walk after dinner.' }, { id: 'r3', to: 'u2:p2', at: now - 19 * H, text: 'And brush your teeth early.' }, { id: 'r4', to: 'u2:p2', at: now - 18 * H, text: 'Chewing gum helps too.' }], hearts: ['u2:p1'], stories: [], follow: [] },
    'feed/me1': { nick: 'Yassine', last: now - 4 * H, bio: '', posts: [{ id: 'm1', at: now - 4 * H, text: 'Starting today. Wish me luck!' }], replies: [], hearts: ['u2:p1'], stories: [], follow: [{ u: 'u2', at: now - 6 * H }] },
    'mod/state': { hidden: [], banned: [], doctors: { u3: { name: 'Dr Leila', spec: 'Pulmonology' } } },
  };
  Object.assign(store, JSON.parse(JSON.stringify(seed)));
  const snapDoc = (path) => ({ id: path.split('/').pop(), exists: path in store, data: () => store[path], metadata: { fromCache: false } });
  const colDocs = (col) => Object.keys(store).filter(p => p.startsWith(col + '/') && p.slice(col.length + 1).indexOf('/') < 0).map(snapDoc);
  const fire = () => subs.forEach(s => setTimeout(() => s.cb(s.col ? { docs: colDocs(s.col), metadata: { fromCache: false } } : snapDoc(s.path)), 5));
  const docRef = path => ({
    get: async () => snapDoc(path),
    set: async v => { store[path] = JSON.parse(JSON.stringify(v)); fire(); },
    delete: async () => { delete store[path]; fire(); },
    onSnapshot: (cb) => { subs.push({ path, cb }); setTimeout(() => cb(snapDoc(path)), 20); return () => {}; },
  });
  const colRef = col => {
    const r = { doc: id => docRef(col + '/' + id), orderBy: () => r, limit: () => r, where: () => r, get: async () => ({ docs: colDocs(col), metadata: { fromCache: false } }), onSnapshot: (cb) => { subs.push({ col, cb }); setTimeout(() => cb({ docs: colDocs(col), metadata: { fromCache: false } }), 20); return () => {}; } };
    return r;
  };
  const db = { doc: docRef, collection: colRef };
  const user = { id: async () => 'me1', isOwner: () => true, can: () => true };
  const assets = { upload: async b => ({ id: 'a' + Math.random().toString(36).slice(2), url: '' }), delete: async () => {}, list: async () => ({ assets: [] }) };
  window.__store = store;
  window.NAFAS_TEST_BACKEND = { use: async n => (n === 'db' ? db : n === 'user' ? user : n === 'assets' ? assets : null) };
  localStorage.setItem('nafas.v1', JSON.stringify({ profile: { quitAt: now - 3 * 864e5 - 5 * H, perDay: 15, perPack: 20, packPrice: 9.5, currency: 'TND', lang: window.__lang || 'aeb', reasons: ['@health', '@family'], goal: { name: 'Bicycle', price: 600 }, updatedAt: now, seen: [] }, events: [{ id: 'e1', type: 'craving', at: now - 20 * H, trigger: 'coffee' }, { id: 'e2', type: 'pledge', at: now - 1000 }] }));
})();
