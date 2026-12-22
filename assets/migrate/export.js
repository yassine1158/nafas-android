/* Nafas data move, first half. Runs in a hidden WebView at the old app's address
   (https://appassets.androidplatform.net), where the old app kept everything, and sends it to the new
   app through the NafasExport channel, one message at a time:
     {t:'photo', id, at, type, b64}        each face photo (IndexedDB 'nafas-photos', store 'photos')
     {t:'done', local:{key: text}, photos}  every localStorage key starting with 'nafas.', last
     {t:'error', msg}                       something could not be read (the app tries again later)
   It only reads: nothing is changed or deleted, and a photo database that is not there is not made. */
(function () {
  'use strict';
  const send = m => NafasExport.postMessage(JSON.stringify(m));

  function readLocal() {
    const out = {};
    for (let i = 0; i < localStorage.length; i++) {
      const k = localStorage.key(i);
      if (k !== null && k.startsWith('nafas.')) out[k] = localStorage.getItem(k);
    }
    return out;
  }

  // The photo database, or null when the old app never made it (the upgrade that would make it is undone).
  function openPhotos() {
    return new Promise((res, rej) => {
      const r = indexedDB.open('nafas-photos');
      let missing = false;
      r.onupgradeneeded = () => { missing = true; r.transaction.abort(); };
      r.onsuccess = () => res(r.result);
      r.onerror = e => { if (missing) { e.preventDefault(); res(null); } else rej(r.error || new Error('cannot open photos')); };
      r.onblocked = () => rej(new Error('photos blocked'));
    });
  }

  function allPhotos(db) {
    return new Promise((res, rej) => {
      if (!db || !db.objectStoreNames.contains('photos')) { res([]); return; }
      const q = db.transaction('photos', 'readonly').objectStore('photos').getAll();
      q.onsuccess = () => res(q.result || []);
      q.onerror = () => rej(q.error);
    });
  }

  const base64 = blob => new Promise((res, rej) => {
    const f = new FileReader();
    f.onload = () => { const s = String(f.result); res(s.slice(s.indexOf(',') + 1)); };
    f.onerror = () => rej(f.error);
    f.readAsDataURL(blob);
  });

  async function run() {
    const local = readLocal();
    const db = await openPhotos();
    let n = 0;
    try {
      // The ones the old app showed: a picture and a time.
      for (const x of await allPhotos(db)) {
        if (!x || typeof x.id !== 'string' || !Number.isFinite(x.at) || !(x.blob instanceof Blob) || !x.blob.size) continue;
        let b64;
        try {
          b64 = await base64(x.blob);
        } catch (e) {
          continue; // its file is gone (the old app was stopped while saving it): the rest still moves
        }
        send({ t: 'photo', id: x.id, at: x.at, type: x.blob.type || '', b64 });
        n++;
      }
    } finally {
      if (db) db.close();
    }
    send({ t: 'done', local, photos: n });
  }

  run().catch(e => send({ t: 'error', msg: String((e && e.message) || e) }));
})();
