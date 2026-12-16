/* Face photo journal: kept in this browser only, never uploaded. */
page('photos', { tab: 'me', parent: 'me', title: 'photo.section', render: () => renderPhotos() });

/* ---------- face photos: kept in this browser only (IndexedDB), never uploaded ---------- */
const photoDB = {
  db: null,
  open() {
    if (this.db) return Promise.resolve(this.db);
    return new Promise((res, rej) => {
      try {
        const r = window.indexedDB.open('nafas-photos', 1);
        r.onupgradeneeded = () => { if (!r.result.objectStoreNames.contains('photos')) r.result.createObjectStore('photos', { keyPath: 'id' }); };
        r.onsuccess = () => { this.db = r.result; res(this.db); };
        r.onerror = () => rej(r.error);
        r.onblocked = () => rej(new Error('blocked'));
      } catch (e) { rej(e); }
    });
  },
  async run(mode, fn) {
    const db = await this.open();
    return new Promise((res, rej) => {
      const tx = db.transaction('photos', mode), q = fn(tx.objectStore('photos'));
      tx.oncomplete = () => res(q && q.result);
      tx.onerror = () => rej(tx.error);
      tx.onabort = () => rej(tx.error);
    });
  },
  all() { return this.run('readonly', st => st.getAll()); },
  put(rec) { return this.run('readwrite', st => st.put(rec)); },
  del(id) { return this.run('readwrite', st => st.delete(id)); },
  clear() { return this.run('readwrite', st => st.clear()); },
};
let shots = [], shotsOk = true;
async function loadShots() {
  try {
    const list = (await photoDB.all()) || [];
    shots.forEach(x => URL.revokeObjectURL(x.url));
    shots = list.filter(x => x && x.blob && Number.isFinite(x.at)).sort((a, b) => a.at - b.at).map(x => ({ ...x, url: URL.createObjectURL(x.blob) }));
    shotsOk = true;
  } catch (e) { shots = []; shotsOk = false; }
  renderPhotos();
}
// Shrink to about 720 px so a year of weekly photos stays small.
async function shrink(file) {
  const url = URL.createObjectURL(file);
  try {
    const img = await new Promise((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = rej; i.src = url; });
    const k = Math.min(1, 720 / Math.max(img.naturalWidth, img.naturalHeight));
    const cv = document.createElement('canvas');
    cv.width = Math.max(1, Math.round(img.naturalWidth * k)); cv.height = Math.max(1, Math.round(img.naturalHeight * k));
    cv.getContext('2d').drawImage(img, 0, 0, cv.width, cv.height);
    return await new Promise(res => cv.toBlob(b => res(b || file), 'image/jpeg', 0.82));
  } finally { URL.revokeObjectURL(url); }
}
async function addPhoto(file) {
  if (!file) return;
  try {
    const blob = await shrink(file);
    await photoDB.put({ id: C.uid(), at: Date.now(), blob });
    await loadShots();
    if (shotsOk) toast(t('toast.saved'));
  } catch (e) { shotsOk = false; renderPhotos(); toast(t('photo.unavailable')); }
}
const dayOf = at => Math.max(1, Math.floor((at - state.profile.quitAt) / C.DAY) + 1);
const shotLabel = x => state.profile ? t('photo.day', { n: dayOf(x.at) }) : new Date(x.at).toLocaleDateString(loc());
function renderPhotos() {
  const last = shots[shots.length - 1];
  $$('[data-photo]').forEach(b => { b.hidden = !shotsOk; });
  $('#selfiePrev').innerHTML = last ? `<img alt="" src="${esc(last.url)}">` : FACE;
  $('#selfieL').textContent = t(last ? 'photo.retake' : 'photo.take');
  if (!state.profile) return;
  const due = shotsOk && (!last || Date.now() - last.at >= 7 * C.DAY);
  $('#photoRem').hidden = !due;
  if (due) {
    $('#remText').textContent = t(last ? 'photo.remind' : 'photo.empty');
    $('#remPh').innerHTML = last ? `<img alt="" src="${esc(last.url)}">` : FACE;
  }
  if ($('#photoPanel').offsetParent === null) return;
  $('#photoNote').textContent = t(shotsOk ? 'photo.hint' : 'photo.unavailable');
  $('#photoEmpty').hidden = !shotsOk || shots.length > 0;
  const two = shots.length >= 2;
  $('#cmp').hidden = !two;
  if (two) {
    const a = shots[0];
    if ($('#cmpA').getAttribute('src') !== a.url) $('#cmpA').src = a.url;
    if ($('#cmpB').getAttribute('src') !== last.url) $('#cmpB').src = last.url;
    $('#cmpAL').textContent = shotLabel(a);
    $('#cmpBL').textContent = shotLabel(last);
  }
  $('#strip').innerHTML = shots.slice().reverse().map(x => `<figure class="shot"><img alt="${esc(shotLabel(x))}" src="${esc(x.url)}"><figcaption>${esc(shotLabel(x))}</figcaption><button class="ib" type="button" data-delphoto="${esc(x.id)}" aria-label="${esc(t('prog.delete'))}">${BIN}</button></figure>`).join('');
}

onInit(() => {
  document.addEventListener('click', e => { if (e.target.closest('[data-photo]')) $('#photoIn').click(); });
  $('#photoIn').addEventListener('change', e => { const f = e.target.files && e.target.files[0]; addPhoto(f); e.target.value = ''; });
  $('#cmpRange').addEventListener('input', e => $('#cmp').style.setProperty('--x', e.target.value + '%'));
  $('#strip').addEventListener('click', async e => {
    const b = e.target.closest('[data-delphoto]');
    if (!b) return;
    const x = shots.find(y => y.id === b.dataset.delphoto);
    if (!x) return;
    const rec = { id: x.id, at: x.at, blob: x.blob };
    try { await photoDB.del(x.id); } catch (err) { return; }
    await loadShots();
    toast(t('toast.deleted'), () => { photoDB.put(rec).then(loadShots).catch(() => {}); });
  });
});
