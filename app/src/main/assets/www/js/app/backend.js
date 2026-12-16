/* Online services behind one small door, so the community code doesn't care how they work:
   Firebase Auth + Firestore + Storage, set up in js/app/firebase-config.js. The SDK (vendor/firebase.js)
   is only loaded when that config is filled. The page tests (tools/mock.js) put a stand-in with the same
   surface in window.NAFAS_TEST_BACKEND. The surface:
     db.collection(path).orderBy(field, dir).limit(n).onSnapshot(cb, err) / .get() / .doc(id)
     db.doc(path).get() / .set(value) / .delete() / .onSnapshot(cb, err)
     snapshot { id, exists, data(), metadata.fromCache }, list snapshot { docs, metadata }
     user.id() / isOwner() / can(), assets.upload(blob) → { id }, assets.delete(id), blobUrl(id)
   Refused writes reject with code 'not_granted' (Firebase 'permission-denied').

   With Firebase, everything under data/users/<id>/ is private and locked on the phone: it is
   encrypted with a random "vault" key, and the vault key is stored (vault/<id>) encrypted with a
   key made from the person's password. Nobody else, the Firebase project's owner included, can
   open it. The private key of the end-to-end encrypted messages lives there. After a password
   reset the old vault can't be opened, so a new one is made (older messages become unreadable). */
const backend = (() => {
  'use strict';
  const stand = () => (window.NAFAS_TEST_BACKEND && window.NAFAS_TEST_BACKEND.use ? window.NAFAS_TEST_BACKEND : null);
  const conf = () => { const c = window.NAFAS_FIREBASE; return c && c.apiKey && c.projectId && c.appId ? c : null; };
  const kind = () => (stand() ? 'test' : conf() ? 'firebase' : null);

  /* bytes and device storage */
  const te = new TextEncoder(), td = new TextDecoder();
  const toB64 = buf => { const a = new Uint8Array(buf); let s = ''; for (let i = 0; i < a.length; i++) s += String.fromCharCode(a[i]); return btoa(s); };
  const fromB64 = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
  const rand = n => crypto.getRandomValues(new Uint8Array(n));
  const plain = o => JSON.parse(JSON.stringify(o));
  const lsGet = k => { try { return window.localStorage.getItem(k); } catch (e) { return null; } };
  const lsPut = (k, v) => { try { window.localStorage.setItem(k, v); } catch (e) { /* storage blocked */ } };
  const lsDel = k => { try { window.localStorage.removeItem(k); } catch (e) { /* storage blocked */ } };

  /* errors: Firebase codes → the codes the app already knows */
  const CODES = { 'permission-denied': 'not_granted', unauthenticated: 'not_granted', 'invalid-argument': 'invalid_argument', 'storage/unauthorized': 'not_granted', 'storage/unauthenticated': 'not_granted' };
  const wrapErr = e => { const x = new Error((e && e.message) || 'error'); x.code = CODES[e && e.code] || (e && e.code) || 'error'; return x; };
  const fail = e => { throw wrapErr(e); };

  let F = null;     // window.NafasFirebase once loaded
  let fb = null;    // { auth, fs, st, db, user, assets } once started
  let vault = null; // AES-GCM key for data/users/<me>/...

  /* ---------- the vault ---------- */
  const VAULT_IT = 600000; // PBKDF2-SHA256 rounds: slow on purpose, done only when signing in
  const vaultLs = uid => 'nafas.vault.' + uid;
  const aes = raw => crypto.subtle.importKey('raw', raw, 'AES-GCM', false, ['encrypt', 'decrypt']);
  async function passKey(pass, salt, it) {
    const base = await crypto.subtle.importKey('raw', te.encode(pass), 'PBKDF2', false, ['deriveKey']);
    return crypto.subtle.deriveKey({ name: 'PBKDF2', salt, iterations: it, hash: 'SHA-256' }, base, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
  }
  async function keepVault(uid, raw) { vault = await aes(raw); lsPut(vaultLs(uid), toB64(raw)); }
  async function vaultFromPhone(uid) {
    const s = lsGet(vaultLs(uid));
    if (!s) return false;
    try { vault = await aes(fromB64(s)); return true; } catch (e) { return false; }
  }
  async function newVault(uid, pass) {
    const raw = rand(32), salt = rand(16), iv = rand(12);
    const k = await passKey(pass, salt, VAULT_IT);
    const ct = await crypto.subtle.encrypt({ name: 'AES-GCM', iv, additionalData: te.encode('vault:' + uid) }, k, raw);
    await F.setDoc(F.doc(fb.fs, 'vault', uid), { salt: toB64(salt), it: VAULT_IT, iv: toB64(iv), ct: toB64(ct) });
    await keepVault(uid, raw);
  }
  async function openVault(uid, pass) {
    const s = await F.getDoc(F.doc(fb.fs, 'vault', uid));
    const v = s.exists() ? s.data() : null;
    if (v) {
      try {
        const k = await passKey(pass, fromB64(v.salt), v.it);
        const raw = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: fromB64(v.iv), additionalData: te.encode('vault:' + uid) }, k, fromB64(v.ct));
        return keepVault(uid, new Uint8Array(raw));
      } catch (e) { /* made with an older password (reset): start a new vault */ }
    }
    return newVault(uid, pass);
  }
  // Private docs are stored as { v: 1, iv, ct }, bound to their path.
  const isPriv = path => /^data\/users\//.test(path);
  async function seal(path, value) {
    if (!vault) throw wrapErr({ code: 'permission-denied', message: 'locked' });
    const iv = rand(12);
    const ct = await crypto.subtle.encrypt({ name: 'AES-GCM', iv, additionalData: te.encode(path) }, vault, te.encode(JSON.stringify(value)));
    return { v: 1, iv: toB64(iv), ct: toB64(ct) };
  }
  async function unseal(path, d) {
    if (!vault || !d || d.v !== 1 || typeof d.iv !== 'string' || typeof d.ct !== 'string') return null;
    try {
      const pt = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: fromB64(d.iv), additionalData: te.encode(path) }, vault, fromB64(d.ct));
      return JSON.parse(td.decode(pt));
    } catch (e) { return null; } // locked with an older vault: as if it were not there
  }

  /* ---------- Firestore, shaped like the runtime's db ---------- */
  function makeDb() {
    const fs = fb.fs;
    const docSnap = async (s, path) => {
      let v = s.exists() ? s.data() : null;
      if (v && isPriv(path)) v = await unseal(path, v);
      return { id: s.id, exists: v != null, data: () => v, metadata: { fromCache: s.metadata.fromCache } };
    };
    const listSnap = async (s, path) => {
      const docs = await Promise.all(s.docs.map(d => docSnap(d, path + '/' + d.id)));
      return { docs, size: docs.length, empty: !docs.length, metadata: { fromCache: s.metadata.fromCache } };
    };
    // The app waits for a copy "confirmed by the server" (metadata.fromCache false) before it writes.
    // A doc that an open list already holds first comes from the cache, and Firestore only says when
    // the server confirms it if metadata changes are asked for. So ask for them, and pass on only
    // a change of data or of fromCache. Updates reach the app in the order they came, even when a
    // private one takes a moment to open.
    const listen = (target, shape, path, cb, onErr, isList) => {
      let q = Promise.resolve(), last = null;
      return F.onSnapshot(target, { includeMetadataChanges: true },
        s => {
          const now = isList ? s.metadata.fromCache : s.metadata.fromCache + '|' + (s.exists() ? JSON.stringify(s.data()) : '-');
          if (last !== null && (isList ? !s.docChanges().length && now === last : now === last)) return;
          last = now;
          q = q.then(() => shape(s, path)).then(cb).catch(e => setTimeout(() => { throw e; }));
        },
        e => { if (onErr) onErr(wrapErr(e)); });
    };
    const plain = v => JSON.parse(JSON.stringify(v)); // Firestore refuses undefined
    function docRef(path) {
      const r = F.doc(fs, path);
      return {
        id: r.id, path,
        get: () => F.getDoc(r).then(s => docSnap(s, path), fail),
        async set(value) {
          try { const v = plain(value); await F.setDoc(r, isPriv(path) ? await seal(path, v) : v); } catch (e) { fail(e); }
        },
        delete: () => F.deleteDoc(r).catch(fail),
        onSnapshot: (cb, onErr) => listen(r, docSnap, path, cb, onErr, false),
      };
    }
    function queryRef(q, path) {
      const more = c => queryRef(F.query(q, c), path);
      return {
        orderBy: (field, dir) => more(F.orderBy(field, dir || 'asc')),
        limit: n => more(F.limit(n)),
        where: (field, op, value) => more(F.where(field, op, value)),
        get: () => F.getDocs(q).then(s => listSnap(s, path), fail),
        onSnapshot: (cb, onErr) => listen(q, listSnap, path, cb, onErr, true),
      };
    }
    function colRef(path) {
      const c = F.collection(fs, path);
      return Object.assign(queryRef(c, path), { id: c.id, path, doc: id => docRef(path + '/' + id) });
    }
    return { doc: docRef, collection: colRef };
  }

  function makeUser() {
    const auth = fb.auth;
    return {
      id: async () => (auth.currentUser ? auth.currentUser.uid : null),
      // The app's owner (moderator) has a doc owners/<uid>, made by hand in the Firebase console.
      async isOwner() {
        const u = auth.currentUser;
        if (!u) return false;
        try { return (await F.getDoc(F.doc(fb.fs, 'owners', u.uid))).exists(); } catch (e) { return false; }
      },
      can: () => !!auth.currentUser,
    };
  }

  /* ---------- Storage: a picture's id is "<uid>_<name>", stored at u/<uid>/<name> ---------- */
  const blobPath = id => { const s = String(id), i = s.lastIndexOf('_'); return i > 0 && i < s.length - 1 ? 'u/' + s.slice(0, i) + '/' + s.slice(i + 1) : null; };
  function blobUrl(id) {
    if (kind() !== 'firebase') return '';
    const c = conf(), p = blobPath(id);
    if (!p || !c.storageBucket) return '';
    const host = c.emulators && c.emulators.storage ? 'http://' + c.emulators.storage : 'https://firebasestorage.googleapis.com';
    return host + '/v0/b/' + encodeURIComponent(c.storageBucket) + '/o/' + encodeURIComponent(p) + '?alt=media';
  }
  function makeAssets() {
    return {
      async upload(blob) {
        const u = fb.auth.currentUser;
        if (!u) throw wrapErr({ code: 'unauthenticated' });
        const id = u.uid + '_' + Date.now().toString(36) + Array.from(rand(8), b => (b % 36).toString(36)).join('');
        try {
          await F.uploadBytes(F.ref(fb.st, blobPath(id)), blob, { contentType: 'image/jpeg', cacheControl: 'public, max-age=31536000, immutable' });
        } catch (e) { fail(e); }
        return { id, url: blobUrl(id) };
      },
      delete(id) { const p = blobPath(id); return p ? F.deleteObject(F.ref(fb.st, p)).catch(fail) : Promise.resolve(); },
    };
  }

  /* ---------- start Firebase once ---------- */
  let starting = null;
  const loadScript = src => new Promise((res, rej) => {
    const s = document.createElement('script');
    s.src = src; s.async = true;
    s.onload = res; s.onerror = () => rej(new Error('load ' + src));
    document.head.appendChild(s);
  });
  function start() {
    if (!starting) {
      starting = (async () => {
        if (!window.NafasFirebase) await loadScript('vendor/firebase.js');
        F = window.NafasFirebase;
        const c = conf(), emu = c.emulators || null;
        const app = F.initializeApp({ apiKey: c.apiKey, authDomain: c.authDomain || undefined, projectId: c.projectId, storageBucket: c.storageBucket || undefined, messagingSenderId: c.messagingSenderId || undefined, appId: c.appId });
        // Email + password only: no popup/redirect helper, so nothing loads from apis.google.com.
        const auth = F.initializeAuth(app, { persistence: [F.indexedDBLocalPersistence, F.browserLocalPersistence] });
        const fs = F.initializeFirestore(app, {});
        const st = c.storageBucket ? F.getStorage(app) : null;
        if (emu) { // local test servers (tools/firebase-test)
          F.connectAuthEmulator(auth, 'http://' + emu.auth, { disableWarnings: true });
          const [fh, fp] = emu.firestore.split(':');
          F.connectFirestoreEmulator(fs, fh, +fp);
          if (st && emu.storage) { const [sh, sp] = emu.storage.split(':'); F.connectStorageEmulator(st, sh, +sp); }
        }
        await auth.authStateReady();
        fb = { auth, fs, st };
        // Signed in on an earlier visit: the vault key is on this phone. Without it, sign in again.
        if (auth.currentUser && !(await vaultFromPhone(auth.currentUser.uid))) await F.signOut(auth);
        fb.db = makeDb(); fb.user = makeUser(); fb.assets = st ? makeAssets() : null;
        return fb;
      })();
      starting.catch(() => { starting = null; });
    }
    return starting;
  }

  async function use(name) {
    const s = stand();
    if (s) return s.use(name);
    if (!conf()) return null;
    const f = await start();
    return name === 'db' ? f.db : name === 'user' ? f.user : name === 'assets' ? f.assets : null;
  }

  /* ---------- Firebase accounts (email + password) ---------- */
  const account = {
    email: () => (fb && fb.auth.currentUser ? fb.auth.currentUser.email || '' : ''),
    async signUp(email, pass) {
      await start();
      const cred = await F.createUserWithEmailAndPassword(fb.auth, email, pass);
      try { await newVault(cred.user.uid, pass); } catch (e) { await F.signOut(fb.auth).catch(() => {}); throw e; }
    },
    async signIn(email, pass) {
      await start();
      const cred = await F.signInWithEmailAndPassword(fb.auth, email, pass);
      try { await openVault(cred.user.uid, pass); } catch (e) { vault = null; await F.signOut(fb.auth).catch(() => {}); throw e; }
    },
    async reset(email, langCode) {
      await start();
      fb.auth.languageCode = langCode || null;
      await F.sendPasswordResetEmail(fb.auth, email);
    },
    async signOut() {
      if (!fb) return;
      const u = fb.auth.currentUser;
      if (u) lsDel(vaultLs(u.uid));
      vault = null;
      await F.signOut(fb.auth);
    },
  };

  return { kind, use, blobUrl, account };
})();
