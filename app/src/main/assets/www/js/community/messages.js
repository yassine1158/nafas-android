/* Private messages, end-to-end encrypted.
   Each person keeps a key pair: the private half in their own private storage (data/users/<id>),
   the public half in dm/<id>. Two people derive the same secret (ECDH P-256) and encrypt every
   message with AES-GCM. dm/<id> holds only the messages that person sent, unreadable to anyone
   but the two of them, the app's owner included. */
page('inbox', { tab: 'community', group: 'com', bar: true, render: () => renderInbox() });
page('chat', {
  tab: 'community', group: 'com', parent: 'inbox', ok: () => !!com.view.chat,
  title: () => nameOf(com.view.chat), extra: () => avatar(com.view.chat, nameOf(com.view.chat)),
  render: () => renderChat(),
});

const dmk = { priv: null, pubJ: null, ready: false, setting: false, keys: new Map(), plain: new Map(), busy: false, again: false };
const b64e = buf => btoa(String.fromCharCode(...new Uint8Array(buf)));
const b64d = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
const enc = s => new TextEncoder().encode(s);
const EC = { name: 'ECDH', namedCurve: 'P-256' };

async function dmSetup() {
  if (!window.crypto || !crypto.subtle || !com.db || !com.me || dmk.ready || dmk.setting) return;
  dmk.setting = true; // one at a time: two runs could each make a different key
  try {
    const ref = com.db.collection('data/users/' + com.me).doc('dmkey');
    const snap = await ref.get();
    let v = snap.exists ? snap.data() : null;
    if (!v || !v.priv || !v.pub) {
      if (snap.metadata && snap.metadata.fromCache) return; // not sure yet; never replace a key we might have
      const kp = await crypto.subtle.generateKey(EC, true, ['deriveKey']);
      v = { priv: await crypto.subtle.exportKey('jwk', kp.privateKey), pub: await crypto.subtle.exportKey('jwk', kp.publicKey) };
      await ref.set(v);
    }
    dmk.priv = await crypto.subtle.importKey('jwk', { ...v.priv }, EC, false, ['deriveKey']);
    dmk.pubJ = { kty: 'EC', crv: 'P-256', x: v.pub.x, y: v.pub.y };
    dmk.ready = true;
    publishKey();
    dmChanged();
  } catch (e) { dmk.ready = false; } finally { dmk.setting = false; }
}
// Put my public key in dm/<me> so others can write to me.
function publishKey() {
  if (!dmk.ready || !com.myDmReady || com.ro) return;
  if (com.myDm && com.myDm.pub && com.myDm.pub.x === dmk.pubJ.x && com.myDm.pub.y === dmk.pubJ.y) return;
  writeDm(d => { d.pub = dmk.pubJ; return d; });
}
async function sharedKey(uid) {
  const peer = uid === com.me ? null : com.dms[uid], pub = peer && peer.pub;
  if (!pub || !dmk.priv) return null;
  const id = uid + '|' + pub.x;
  if (dmk.keys.has(id)) return dmk.keys.get(id);
  const pk = await crypto.subtle.importKey('jwk', { kty: 'EC', crv: 'P-256', x: pub.x, y: pub.y, ext: true }, EC, false, []);
  const k = await crypto.subtle.deriveKey({ name: 'ECDH', public: pk }, dmk.priv, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
  dmk.keys.set(id, k);
  return k;
}

/* conversations: my sent messages plus everyone's messages to me, by person */
function convos() {
  const me = com.me, map = {}, banned = new Set(com.mod.banned);
  if (!me) return [];
  const add = (peer, m, from) => { if (!banned.has(peer)) (map[peer] = map[peer] || []).push({ ...m, from }); };
  for (const m of (com.myDm ? com.myDm.out : [])) if (m.to !== me) add(m.to, m, me);
  for (const [uid, d] of Object.entries(com.dms)) { if (uid === me) continue; for (const m of d.out) if (m.to === me) add(uid, m, uid); }
  return Object.entries(map).map(([uid, msgs]) => { msgs.sort((a, b) => a.at - b.at); return { uid, msgs, last: msgs[msgs.length - 1] }; }).sort((a, b) => b.last.at - a.last.at);
}
const readAt = () => lsGet('nafas.dmRead', {});
function dmUnread() {
  const r = readAt();
  return convos().reduce((n, c) => n + c.msgs.filter(m => m.from !== com.me && m.at > (r[c.uid] || 0)).length, 0);
}
const textOf = m => dmk.plain.get(m.from + ':' + m.id);

// Decrypt whatever is new, then redraw.
async function decryptAll() {
  if (!dmk.ready) return;
  if (dmk.busy) { dmk.again = true; return; }
  dmk.busy = true;
  let changed = false;
  try {
    for (const c of convos()) {
      const k = await sharedKey(c.uid).catch(() => null);
      for (const m of c.msgs) {
        const id = m.from + ':' + m.id;
        if (dmk.plain.has(id)) continue;
        if (!k) continue;
        try {
          const pt = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: b64d(m.iv), additionalData: enc(m.from + '>' + m.to) }, k, b64d(m.ct));
          dmk.plain.set(id, new TextDecoder().decode(pt));
        } catch (e) { dmk.plain.set(id, null); }
        changed = true;
      }
    }
  } finally { dmk.busy = false; }
  if (dmk.again) { dmk.again = false; decryptAll(); return; }
  if (changed) renderCom();
}
function dmChanged() { publishKey(); decryptAll(); renderCom(); }

async function sendDm(uid, text) {
  if (com.ro || needJoin()) return false;
  if (!dmk.ready) { toast(t('com.loading')); return false; }
  const k = await sharedKey(uid).catch(() => null);
  if (!k) { toast(t('c.noKey', { name: nameOf(uid) })); return false; }
  const id = C.uid(), iv = crypto.getRandomValues(new Uint8Array(12));
  const ct = await crypto.subtle.encrypt({ name: 'AES-GCM', iv, additionalData: enc(com.me + '>' + uid) }, k, enc(text));
  dmk.plain.set(com.me + ':' + id, text);
  const ok = await writeDm(d => { d.out.push({ id, to: uid, at: Date.now(), iv: b64e(iv), ct: b64e(ct) }); return d; });
  if (ok) renderCom();
  return ok;
}

function renderInbox() {
  const box = $('#inList');
  if (com.st !== 'ready') { box.innerHTML = `<p class="muted">${esc(comWait())}</p>`; $('#inEmpty').hidden = true; return; }
  const r = readAt(), cs = convos();
  box.innerHTML = cs.map(c => {
    const unread = c.msgs.filter(m => m.from !== com.me && m.at > (r[c.uid] || 0)).length, tx = textOf(c.last);
    const line = (c.last.from === com.me ? t('c.youSaid') + ' ' : '') + (tx == null ? '🔒' : tx);
    return `<button class="inRow${unread ? ' unread' : ''}" type="button" data-ochat="${esc(c.uid)}">${avatar(c.uid, nameOf(c.uid))}<span class="tx"><b dir="auto">${esc(nameOf(c.uid))}</b><small dir="auto">${esc(line)} · ${esc(ago(c.last.at))}</small></span>${unread ? '<i class="u"></i>' : ''}</button>`;
  }).join('');
  $('#inEmpty').hidden = cs.length > 0;
}

let chatSeen = '';
function renderChat() {
  const uid = com.view.chat, box = $('#chMsgs');
  if (com.st !== 'ready') { box.innerHTML = `<p class="muted">${esc(comWait())}</p>`; return; }
  const c = convos().find(x => x.uid === uid), msgs = c ? c.msgs : [];
  let h = '', prev = 0;
  for (const m of msgs) {
    if (m.at - prev > 3600e3) h += `<p class="msgT">${esc(new Intl.DateTimeFormat(loc(), { dateStyle: 'medium', timeStyle: 'short' }).format(m.at))}</p>`;
    prev = m.at;
    const tx = textOf(m);
    h += tx == null ? `<p class="msg bad${m.from === com.me ? ' me' : ''}">${esc(t(dmk.plain.has(m.from + ':' + m.id) ? 'c.cantRead' : 'com.loading'))}</p>` : `<p class="msg${m.from === com.me ? ' me' : ''}" dir="auto">${esc(tx)}</p>`;
  }
  box.innerHTML = h || `<p class="muted" style="text-align:center;margin:auto 0">${esc(t('c.sayHi', { name: nameOf(uid) }))}</p>`;
  const peer = com.dms[uid], noKey = !peer || !peer.pub;
  const note = com.ro ? t('com.readOnly') : !joined() ? t('c.joinFirst') : noKey ? t('c.noKey', { name: nameOf(uid) }) : '';
  $('#chNote').hidden = !note; $('#chNote').textContent = note;
  $('#chIn').disabled = !!note; $('#chForm').querySelector('button').disabled = !!note;
  const r = readAt(); r[uid] = Date.now(); lsSetv('nafas.dmRead', r);
  updateBadges();
  const key = uid + ':' + msgs.length;
  if (key !== chatSeen) { chatSeen = key; requestAnimationFrame(() => window.scrollTo(0, document.body.scrollHeight)); }
}

onInit(() => {
  $('#chForm').addEventListener('submit', async e => {
    e.preventDefault();
    const inp = $('#chIn'), text = cleanText(inp.value, C.LIM.msg);
    if (!text) { inp.focus(); return; }
    inp.value = '';
    const ok = await sendDm(com.view.chat, text);
    if (!ok) inp.value = text;
    inp.focus();
  });
});
