/* Community data: one public doc per person (feed/<id>), one message doc per person (dm/<id>),
   shared moderation (mod/state). Everything read from other people is cleaned by core.js first
   and shown as text, never as markup. The pages (feed, stories, create, explore, profile,
   activity, messages, doctors) read from here. */
const AV_COL = ['#1846d1', '#e8433a', '#6a5acd', '#d9822b', '#0f9b8e', '#c2417f', '#3b74f0'];
const com = {
  st: 'idle', db: null, assets: null, me: null, owner: false, ro: false, slow: false,
  docs: {}, mine: null, mineReady: false, mod: C.cleanMod({}), modRaw: null, modReady: false,
  dms: {}, myDm: null, myDmReady: false, myApp: null, apps: {}, reps: {},
  feed: [], people: {}, items: {},
  filter: 'all', reply: null, replyText: '', menu: null, actPrev: 0,
  lastPost: 0, lastReply: 0, q: Promise.resolve(), mq: Promise.resolve(), dq: Promise.resolve(),
  view: { user: '', post: '', chat: '' },
};

/* ---------- small helpers ---------- */
const hashN = s => { let h = 0; for (const ch of String(s)) h = (h * 31 + ch.codePointAt(0)) >>> 0; return h; };
const initial = s => Array.from(String(s || '').trim())[0] || '?';
const imgUrl = id => backend.blobUrl(id);
const refused = e => !!e && (e.code === 'invalid_argument' || e.code === 'not_granted');
const fresh = snap => !snap.metadata || !snap.metadata.fromCache;
// What a community page says while it can't show anything yet.
const comOffKey = () => (window.claude ? 'com.off' : 'com.offApp');
const comWait = () => t(com.st === 'off' ? comOffKey() : com.st === 'signin' ? 'acc.first' : 'com.loading');
const cleanText = (v, n) => String(v || '').replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f‪-‮⁦-⁩]/g, '').trim().slice(0, n);
// A value saved on this phone, or d when it is missing, unreadable or not of d's kind (list, object,
// number), so a damaged entry can never stop the app from starting.
const lsGet = (k, d) => {
  try {
    const v = JSON.parse(window.localStorage.getItem(k));
    return v != null && typeof v === typeof d && Array.isArray(v) === Array.isArray(d) ? v : d;
  } catch (e) { return d; }
};
const lsSetv = (k, v) => { try { window.localStorage.setItem(k, JSON.stringify(v)); } catch (e) { /* storage blocked */ } };
const lsSet = k => new Set(lsGet(k, []).filter(x => typeof x === 'string'));
const lsPut = (k, s) => lsSetv(k, [...s].slice(-600));
const seenK = lsSet('nafas.seen'), savedK = lsSet('nafas.saved');
// Text posts and stories sit on one of these backgrounds; a hard day gets the warm one.
const PG = ['linear-gradient(140deg,#1846d1,#5fb8ff)', 'linear-gradient(140deg,#ff6a5c,#ffb347)', 'linear-gradient(140deg,#0f9b8e,#5fd3a6)', 'linear-gradient(140deg,#e8325f,#ff9a6b)', 'linear-gradient(140deg,#0b1d55,#3b74f0)', 'linear-gradient(140deg,#2b2d42,#5c6b8a)'];
const bgOf = p => p.mood === 'hard' ? 'linear-gradient(140deg,#c2185b,#ff7262)' : PG[hashN(p.key) % PG.length];
const fsOf = s => { const n = Array.from(String(s)).length; return n < 50 ? 'clamp(24px,7vw,34px)' : n < 120 ? 'clamp(20px,5.4vw,26px)' : n < 260 ? 'clamp(17px,4.4vw,21px)' : '15px'; };

/* icons */
const HEART_O = ic('<path d="M10 17C5 13.4 2.5 10.8 2.5 7.6c0-2.2 1.7-4 3.8-4 1.5 0 2.9.8 3.7 2.2.8-1.4 2.2-2.2 3.7-2.2 2.1 0 3.8 1.8 3.8 4 0 3.2-2.5 5.8-7.5 9.4z"/>');
const HEART_F = '<svg viewBox="0 0 20 20" aria-hidden="true"><path fill="currentColor" d="M10 17C5 13.4 2.5 10.8 2.5 7.6c0-2.2 1.7-4 3.8-4 1.5 0 2.9.8 3.7 2.2.8-1.4 2.2-2.2 3.7-2.2 2.1 0 3.8 1.8 3.8 4 0 3.2-2.5 5.8-7.5 9.4z"/></svg>';
const FLAG_I = ic('<path d="M4.5 17.5V3.5M4.5 4h10l-2 3.5 2 3.5h-10"/>');
const BADGE_I = '<svg viewBox="0 0 20 20" aria-hidden="true"><path fill="currentColor" d="M10 1.5l2.2 1.6 2.7-.2.9 2.6 2.3 1.5-.8 2.6.8 2.6-2.3 1.5-.9 2.6-2.7-.2L10 18.5l-2.2-1.6-2.7.2-.9-2.6-2.3-1.5.8-2.6-.8-2.6 2.3-1.5.9-2.6 2.7.2z"/><path d="M6.5 10.2l2.3 2.3 4.7-4.9" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>';
const VF = `<span class="vf">${BADGE_I}</span>`;
const CMT_I = ic('<path d="M17 9.6c0 3.6-3.1 6.4-7 6.4-1 0-1.9-.2-2.8-.5L3 17l1.2-3.4C3.4 12.5 3 11.1 3 9.6 3 6 6.1 3.2 10 3.2s7 2.8 7 6.4z"/>');
const SHARE_I = ic('<path d="M17.5 2.5 8.7 11.3M17.5 2.5l-5.4 15-3.4-6.2-6.2-3.4z"/>');
const SAVE_O = ic('<path d="M5 2.8h10v14.4l-5-4-5 4z"/>');
const SAVE_F = '<svg viewBox="0 0 20 20" aria-hidden="true"><path d="M5 2.8h10v14.4l-5-4-5 4z" fill="currentColor" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round"/></svg>';
const MORE_I = '<svg viewBox="0 0 20 20" width="22" height="22" aria-hidden="true"><circle cx="4" cy="10" r="1.7" fill="currentColor"/><circle cx="10" cy="10" r="1.7" fill="currentColor"/><circle cx="16" cy="10" r="1.7" fill="currentColor"/></svg>';
const X_I = '<svg width="22" height="22" viewBox="0 0 18 18" aria-hidden="true"><path d="M3 3l12 12M15 3L3 15" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>';
const LEAF_I = ic('<path d="M4 16c0-7 5-11 12-12-1 7-5 12-12 12z"/><path d="M4 16l6-6"/>');
const CM_ME = $('#cmMe').innerHTML;

/* ---------- people ---------- */
const nameOf = uid => { const p = com.people[uid]; return p ? (p.name || p.nick || '…') : uid === com.me && com.mine ? com.mine.nick : '…'; };
function who(x) {
  const name = x.doctor ? x.doctor.name : (x.nick || '…');
  return { name, badge: x.doctor ? VF : '' };
}
function avatar(uid, name, cls) {
  const p = com.people[uid] || (uid === com.me ? com.mine : null);
  const av = p && p.av;
  return `<span class="av${cls ? ' ' + cls : ''}" style="background:${AV_COL[hashN(uid) % AV_COL.length]}" aria-hidden="true">${av ? `<img alt="" src="${esc(imgUrl(av))}" loading="lazy">` : esc(initial(name))}</span>`;
}
const comMe = () => (com.me && com.mine && com.mine.nick ? { uid: com.me, nick: com.mine.nick } : null);
const joined = () => !!(com.mine && com.mine.nick);
const myFollow = () => (com.mine && com.mine.follow ? com.mine.follow.map(f => f.u) : []);
const isFollowing = uid => myFollow().includes(uid);
const daysSince = at => Math.max(0, Math.floor((Date.now() - at) / C.DAY));
function ago(at) {
  const s = Math.max(0, (Date.now() - at) / 1000);
  try {
    const rtf = new Intl.RelativeTimeFormat(loc(), { numeric: 'auto', style: 'short' });
    if (s < 60) return rtf.format(0, 'second');
    if (s < 3600) return rtf.format(-Math.floor(s / 60), 'minute');
    if (s < 86400) return rtf.format(-Math.floor(s / 3600), 'hour');
    if (s < 7 * 86400) return rtf.format(-Math.floor(s / 86400), 'day');
  } catch (e) { /* no relative format here */ }
  return new Date(at).toLocaleDateString(loc(), { day: 'numeric', month: 'short' });
}
// One row for a person: picture, name, a short line, and a follow button.
function personRow(uid, line) {
  const p = com.people[uid];
  if (!p) return '';
  const sub = line != null ? line : p.bio || t('c.nFollowers', { n: fmtInt((p.followers || []).length) });
  const btn = uid === com.me || com.ro ? '' : followBtn(uid);
  return `<div class="pRow">${avatar(uid, p.name)}<button class="pw" type="button" data-ouser="${esc(uid)}"><b dir="auto">${esc(p.name || '…')}${p.doctor ? VF : ''}</b>${sub ? `<small dir="auto">${esc(sub)}</small>` : ''}</button>${btn}</div>`;
}
const followBtn = uid => isFollowing(uid)
  ? `<button class="btn ghost" type="button" data-follow="${esc(uid)}">${esc(t('c.followingBtn'))}</button>`
  : `<button class="btn" type="button" data-follow="${esc(uid)}">${esc(t('c.follow'))}</button>`;

/* ---------- loading and keeping up to date ---------- */
// Rebuild the feed and the people list after any change, then redraw what is open.
function rebuild() {
  const all = { ...com.docs };
  if (com.mine) all[com.me] = com.mine;
  com.feed = C.buildFeed(all, com.mod);
  com.people = C.buildPeople(all, com.mod);
  com.items = {};
  com.feed.forEach(p => { com.items[p.key] = p; });
  for (const p of Object.values(com.people)) p.followers = [];
  for (const p of Object.values(com.people)) for (const f of p.follow) if (com.people[f.u]) com.people[f.u].followers.push({ u: p.uid, at: f.at });
}
function renderCom() {
  rebuild();
  updateBadges();
  if ($('#app').hidden) return;
  const v = currentView();
  if (PAGES[v].group === 'com' || v === 'me' || v === 'doctors' || v === 'mod') renderAll();
}
function updateBadges() {
  const a = typeof actUnseen === 'function' ? actUnseen() : 0;
  const m = typeof dmUnread === 'function' ? dmUnread() : 0;
  $('#actDot').hidden = !a;
  $('#dmCnt').hidden = !m;
  $('#dmCnt').textContent = m > 9 ? '9+' : String(m);
  $('#navDot').hidden = !(a || m);
  $('#cmMe').innerHTML = joined() ? avatar(com.me, com.mine.nick) : CM_ME;
}

// The db, user and assets come from claude.ai's runtime or from Firebase (js/app/backend.js).
async function startCommunity() {
  const kind = backend.kind();
  if (!kind) { com.st = 'off'; renderCom(); return; }
  com.st = 'loading'; renderCom();
  try {
    const [db, user] = await Promise.all([backend.use('db'), backend.use('user')]);
    const me = db && user ? await user.id() : null;
    if (db && user && !me && kind === 'firebase') { com.st = 'signin'; renderCom(); return; } // account card on the feed
    if (!db || !me) { com.st = 'off'; renderCom(); return; }
    com.db = db; com.me = me;
    const [owner, can] = await Promise.all([Promise.resolve(user.isOwner()).catch(() => false), Promise.resolve(user.can('data.write')).catch(() => null)]);
    com.owner = owner === true; com.ro = can === false;
    backend.use('assets').then(a => { com.assets = a || null; renderCom(); }).catch(() => { com.assets = null; });
    const timer = setTimeout(() => { com.slow = true; renderCom(); }, 10000);
    db.collection('feed').orderBy('last', 'desc').limit(120).onSnapshot(snap => {
      const docs = {};
      snap.docs.forEach(d => { if (d.exists) docs[d.id] = d.data(); });
      com.docs = docs;
      if (fresh(snap)) { clearTimeout(timer); com.slow = false; if (!dmk.ready) dmSetup(); } // messages key: try again once online
      com.st = 'ready';
      renderCom();
    }, () => { clearTimeout(timer); com.slow = true; if (com.st === 'loading') com.st = 'error'; renderCom(); });
    db.doc('feed/' + me).onSnapshot(snap => {
      com.mine = snap.exists ? C.cleanFeed(snap.data()) : null;
      if (fresh(snap)) com.mineReady = true;
      renderCom();
    }, () => {});
    db.doc('mod/state').onSnapshot(snap => {
      com.modRaw = snap.exists ? snap.data() : null;
      com.mod = C.cleanMod(com.modRaw);
      if (fresh(snap)) com.modReady = true;
      renderCom();
    }, () => {});
    db.collection('dm').onSnapshot(snap => {
      const d = {};
      snap.docs.forEach(x => { if (x.exists && C.idOk(x.id)) d[x.id] = C.cleanDm(x.data()); });
      com.dms = d;
      dmChanged();
    }, () => {});
    db.doc('dm/' + me).onSnapshot(snap => {
      com.myDm = snap.exists ? C.cleanDm(snap.data()) : null;
      if (fresh(snap)) com.myDmReady = true;
      dmChanged();
    }, () => {});
    db.doc('apply/' + me).onSnapshot(snap => { com.myApp = snap.exists ? C.cleanApply(snap.data()) : null; renderCom(); }, () => {});
    if (com.owner) {
      db.collection('apply').onSnapshot(snap => {
        const a = {};
        snap.docs.forEach(d => { const v = d.exists && C.idOk(d.id) ? C.cleanApply(d.data()) : null; if (v) a[d.id] = v; });
        com.apps = a; renderCom();
      }, () => {});
      db.collection('reports').onSnapshot(snap => {
        const r = {};
        snap.docs.forEach(d => { if (d.exists) r[d.id] = C.cleanReport(d.data()); });
        com.reps = r; renderCom();
      }, () => {});
    }
    dmSetup();
  } catch (e) { com.st = kind === 'firebase' ? 'error' : 'off'; renderCom(); }
}

/* ---------- writing: one write at a time per doc, built from the latest confirmed copy ---------- */
const emptyFeed = () => ({ nick: '', last: 0, bio: '', av: '', since: 0, posts: [], replies: [], hearts: [], stories: [], follow: [] });
function writeMine(change) {
  if (!com.mineReady) { toast(t('com.loading')); return Promise.resolve(false); }
  const run = async () => {
    const next = C.trimFeed(change(com.mine ? JSON.parse(JSON.stringify(com.mine)) : emptyFeed()));
    await com.db.doc('feed/' + com.me).set(next);
    com.mine = C.cleanFeed(next);
    rebuild();
    return true;
  };
  const p = com.q.then(run).catch(e => {
    if (refused(e)) { com.ro = true; toast(t('com.readOnly')); } else toast(t('com.err'));
    renderCom();
    return false;
  });
  com.q = p;
  return p;
}
function writeMod(change) {
  if (!com.modReady) { toast(t('com.loading')); return Promise.resolve(false); }
  const run = async () => {
    const next = change(C.cleanMod(com.modRaw));
    await com.db.doc('mod/state').set(next);
    com.modRaw = next; com.mod = C.cleanMod(next);
    renderCom();
    return true;
  };
  const p = com.mq.then(run).catch(() => { toast(t('com.err')); return false; });
  com.mq = p;
  return p;
}
function writeDm(change) {
  if (!com.myDmReady) { toast(t('com.loading')); return Promise.resolve(false); }
  const run = async () => {
    const next = C.trimDm(change(com.myDm ? JSON.parse(JSON.stringify(com.myDm)) : { pub: null, out: [] }));
    await com.db.doc('dm/' + com.me).set(next);
    com.myDm = C.cleanDm(next);
    return true;
  };
  const p = com.dq.then(run).catch(e => {
    if (refused(e)) { com.ro = true; toast(t('com.readOnly')); } else toast(t('com.err'));
    return false;
  });
  com.dq = p;
  return p;
}
// Writing needs a nickname first: send the person to the join box.
function needJoin() {
  if (joined()) return false;
  toast(t('c.joinFirst'));
  go('community');
  setTimeout(() => { const n = $('#cmNick'); if (n) { n.focus(); n.scrollIntoView({ block: 'center' }); } }, 80);
  return true;
}
async function joinCom() {
  const nick = cleanText($('#cmNick').value, C.LIM.nick);
  if (!nick) { $('#cmNick').focus(); return; }
  const ok = await writeMine(d => { d.nick = nick; d.last = d.last || Date.now(); return d; });
  if (ok) { renderCom(); toast(t('toast.saved')); }
}
function toggleFollow(uid) {
  if (com.ro || uid === com.me || needJoin()) return;
  writeMine(d => {
    const i = d.follow.findIndex(f => f.u === uid);
    if (i >= 0) d.follow.splice(i, 1); else d.follow.push({ u: uid, at: Date.now() });
    d.last = Date.now();
    return d;
  }).then(ok => { if (ok) renderCom(); });
}
async function report(key) {
  try {
    const ref = com.db.doc('reports/' + com.me), snap = await ref.get();
    const keys = C.cleanReport(snap.exists ? snap.data() : null);
    if (!keys.includes(key)) keys.push(key);
    await ref.set({ keys: keys.slice(-50), at: Date.now() });
    toast(t('com.reported'));
  } catch (e) { toast(t(refused(e) ? 'com.readOnly' : 'com.err')); }
}

/* ---------- pictures: shrunk in the browser, then uploaded ---------- */
async function shrinkTo(file, max, q) {
  const url = URL.createObjectURL(file);
  try {
    const img = await new Promise((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = rej; i.src = url; });
    const k = Math.min(1, max / Math.max(img.naturalWidth, img.naturalHeight));
    const cv = document.createElement('canvas');
    cv.width = Math.max(1, Math.round(img.naturalWidth * k)); cv.height = Math.max(1, Math.round(img.naturalHeight * k));
    cv.getContext('2d').drawImage(img, 0, 0, cv.width, cv.height);
    return await new Promise((res, rej) => cv.toBlob(b => (b ? res(b) : rej(new Error('blob'))), 'image/jpeg', q || 0.84));
  } finally { URL.revokeObjectURL(url); }
}
async function uploadPic(file, max) {
  if (!com.assets) throw new Error('off');
  const blob = await shrinkTo(file, max || 1080);
  const r = await com.assets.upload(blob);
  if (!r || !C.assetOk(r.id)) throw new Error('upload');
  return r.id;
}
const dropPic = id => { if (id && com.assets) Promise.resolve(com.assets.delete(id)).catch(() => {}); };

/* ---------- opening a person, a post or a chat ---------- */
const VKEY = 'nafas.view';
try {
  const v = JSON.parse(window.sessionStorage.getItem(VKEY)) || {};
  for (const k of Object.keys(com.view)) if (typeof v[k] === 'string') com.view[k] = v[k];
} catch (e) { /* no session storage */ }
function openView(kind, id) {
  com.view[kind] = id;
  try { window.sessionStorage.setItem(VKEY, JSON.stringify(com.view)); } catch (e) { /* no session storage */ }
  go(kind);
}

onInit(() => {
  $('#cmJoinBtn').addEventListener('click', joinCom);
  $('#cmNick').addEventListener('keydown', e => { if (e.key === 'Enter') { e.preventDefault(); joinCom(); } });
  // anywhere in the app: a name opens a profile, a thumbnail opens a post, follow buttons follow
  document.addEventListener('click', e => {
    const f = e.target.closest('[data-follow]');
    if (f) { toggleFollow(f.dataset.follow); return; }
    const a = e.target.closest('[data-ouser],[data-opost],[data-ochat],[data-me]');
    if (!a) return;
    if (a.dataset.me) { if (com.me) { e.preventDefault(); openView('user', com.me); } return; }
    e.preventDefault();
    if ($('#pplDlg').open) $('#pplDlg').close();
    if (a.dataset.ouser) openView('user', a.dataset.ouser);
    else if (a.dataset.opost) openView('post', a.dataset.opost);
    else openView('chat', a.dataset.ochat);
  });
});
