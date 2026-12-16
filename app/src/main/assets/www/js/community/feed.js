/* Feed and single post: stories row on top, then posts with a picture or a coloured text square,
   double-tap to cheer, comment, share, save. */
page('community', { group: 'com', bar: true, render: () => renderFeed() });
page('post', { tab: 'community', group: 'com', parent: 'community', title: 'c.postT', ok: () => !!com.view.post, render: () => renderPostPage() });

function renderFeed() {
  const st = com.st, ready = st === 'ready', canW = ready && !com.ro, me = joined();
  $('#cmOff').hidden = st !== 'off';
  $('#cmOff').dataset.t = comOffKey(); $('#cmOff').textContent = t(comOffKey());
  renderAccount();
  $('#cmLoad').textContent = st === 'off' || st === 'signin' || (ready && !com.slow) ? '' : t(com.slow || st === 'error' ? 'com.slow' : 'com.loading');
  $('#cmJoin').hidden = !canW || me;
  $('#cmNickCancel').hidden = true;
  $('#cmRO').hidden = !(ready && com.ro);
  $('#cmFilter').hidden = !ready;
  if (!ready) { $('#cmFeed').innerHTML = ''; $('#cmStories').hidden = true; $('#cmEmpty').hidden = true; return; }
  renderStories();
  $$('#cmFilter [data-f]').forEach(b => b.setAttribute('aria-pressed', b.dataset.f === com.filter));
  const f = com.filter, fol = new Set(myFollow());
  const posts = f === 'dr' ? com.feed.filter(p => p.doctor)
    : f === 'saved' ? com.feed.filter(p => savedK.has(p.key))
      : f === 'follow' ? com.feed.filter(p => fol.has(p.uid) || p.uid === com.me) : com.feed;
  $('#cmDrNote').hidden = f !== 'dr';
  $('#cmEmpty').hidden = posts.length > 0;
  $('#cmEmpty').textContent = t(f === 'follow' ? 'c.noFollowPosts' : 'com.empty');
  renderPosts($('#cmFeed'), posts.slice(0, 60), false);
}
function renderPostPage() {
  const box = $('#poBox');
  if (com.st !== 'ready') { box.innerHTML = `<p class="muted">${esc(comWait())}</p>`; return; }
  const p = com.items[com.view.post];
  if (!p) { box.innerHTML = `<p class="muted">${esc(t('c.gone'))}</p>`; return; }
  renderPosts(box, [p], true);
}
// Redraw a list of posts, keeping the cursor in a comment box that is being typed in.
function renderPosts(box, posts, full) {
  const act = document.activeElement, keep = act && act.matches && act.matches('.rpF input') && box.contains(act) ? act.selectionStart : null;
  box.innerHTML = posts.map(p => postHtml(p, full)).join('');
  if (keep != null) {
    const inp = box.querySelector('.rpF input');
    if (inp) { inp.focus({ preventScroll: true }); try { inp.setSelectionRange(keep, keep); } catch (e) { /* ignore */ } }
  }
}

function postHtml(p, full) {
  const w = who(p), mine = p.uid === com.me, canW = !com.ro && com.st === 'ready';
  const person = com.people[p.uid], story = person && person.stories.length ? person : null;
  const liked = !!(com.mine && com.mine.hearts.includes(p.key)), open = full || com.reply === p.key, isSaved = savedK.has(p.key);
  const sub = [p.doctor && p.doctor.spec, p.day ? t('photo.day', { n: fmtInt(p.day) }) : ''].filter(Boolean).join(' · ');
  const ring = story ? `<button class="stOpen" type="button" data-story="${esc(p.uid)}" aria-label="${esc(w.name)}"><span class="rg${story.stories.some(s => !seenK.has(s.key)) ? '' : ' seen'}">${avatar(p.uid, w.name)}</span></button>` : `<span class="rg none">${avatar(p.uid, w.name)}</span>`;
  const fBtn = !mine && canW && !isFollowing(p.uid) ? `<button class="vall" type="button" data-follow="${esc(p.uid)}" style="color:var(--teal2);font-weight:700">${esc(t('c.follow'))}</button>` : '';
  const menu = com.menu === p.key ? `<div class="pMenu">${mine ? `<button type="button" class="bad" data-delpost="${esc(p.id)}">${BIN}<span>${esc(t('prog.delete'))}</span></button>` : canW ? `<button type="button" class="bad" data-report="${esc(p.key)}">${FLAG_I}<span>${esc(t('com.report'))}</span></button>` : ''}<button type="button" data-share="${esc(p.key)}">${SHARE_I}<span>${esc(t('c.share'))}</span></button>${!mine ? `<button type="button" data-ouser="${esc(p.uid)}">${ic('<circle cx="10" cy="7" r="3.2"/><path d="M4 17c.7-3.2 3.2-4.8 6-4.8s5.3 1.6 6 4.8"/>')}<span>${esc(t('c.viewProfile'))}</span></button>` : ''}</div>` : '';
  const many = !full && p.replies.length > 2;
  const cmts = (many ? p.replies.slice(-2) : p.replies).map(r => {
    const act = r.uid === com.me ? `<button class="ib" type="button" data-delrep="${esc(r.id)}" aria-label="${esc(t('prog.delete'))}">${BIN}</button>` : canW ? `<button class="ib" type="button" data-report="${esc(r.key)}" aria-label="${esc(t('com.report'))}">${FLAG_I}</button>` : '';
    return `<div class="cmt"><span class="tx" dir="auto"><b>${esc(who(r).name)}</b>${r.doctor ? VF : ''} ${esc(r.text)}<time>${esc(ago(r.at))}</time></span>${act}</div>`;
  }).join('');
  const form = `<form class="rpF" data-to="${esc(p.key)}" novalidate>${avatar(com.me, com.mine ? com.mine.nick : '')}<input maxlength="300" dir="auto" enterkeyhint="send" placeholder="${esc(t('com.replyPh'))}" aria-label="${esc(t('com.reply'))}" value="${esc(full ? '' : com.replyText)}"><button class="btn" type="submit">${esc(t('com.post'))}</button></form>`;
  const media = p.img
    ? `<div class="pM" data-dbl="${esc(p.key)}"><img alt="" src="${esc(imgUrl(p.img))}" loading="lazy">${p.mood ? `<span class="mt">${esc(t('mood.' + p.mood))}</span>` : ''}</div>`
    : `<div class="pM${p.doctor ? ' drM' : ''}" data-dbl="${esc(p.key)}" style="${p.doctor ? '' : 'background:' + bgOf(p) + ';'}--fs:${fsOf(p.text)}">${p.doctor ? `<span class="drT">${BADGE_I}<span>${esc(t('com.dr'))}</span></span>` : ''}<p dir="auto">${esc(p.text)}</p>${p.mood ? `<span class="mt">${esc(t('mood.' + p.mood))}</span>` : ''}</div>`;
  return `<article class="post"><div class="pH">${ring}<button class="who" type="button" data-ouser="${esc(p.uid)}"><b dir="auto">${esc(w.name)}${w.badge}</b>${sub ? `<small dir="auto">${esc(sub)}</small>` : ''}</button>${fBtn}<button class="ib" type="button" data-menu="${esc(p.key)}" aria-expanded="${com.menu === p.key}" aria-label="${esc(t('c.more'))}">${MORE_I}</button>${menu}</div>`
    + media
    + `<div class="pA"><button class="lk" type="button" data-heart="${esc(p.key)}" aria-pressed="${liked}" aria-label="${esc(t('com.support'))}"${canW ? '' : ' disabled'}>${liked ? HEART_F : HEART_O}</button>${canW ? `<button type="button" data-reply="${esc(p.key)}" aria-label="${esc(t('com.reply'))}">${CMT_I}</button>` : ''}${p.uid !== com.me && canW ? `<button type="button" data-ochat="${esc(p.uid)}" aria-label="${esc(t('c.message'))}">${SHARE_I}</button>` : `<button type="button" data-share="${esc(p.key)}" aria-label="${esc(t('c.share'))}">${SHARE_I}</button>`}<button class="sv" type="button" data-save="${esc(p.key)}" aria-pressed="${isSaved}" aria-label="${esc(t('c.save'))}">${isSaved ? SAVE_F : SAVE_O}</button></div>`
    + (p.hearts ? `<p class="lkN">${esc(t('c.likes', { n: fmtInt(p.hearts) }))}</p>` : '')
    + (p.img && p.text ? `<p class="cap" dir="auto"><b>${esc(w.name)}</b>${esc(p.text)}</p>` : '')
    + (many ? `<button class="vall" type="button" data-opost="${esc(p.key)}">${esc(t('c.comments', { n: fmtInt(p.replies.length) }))}</button>` : '')
    + cmts + `<p class="pT">${esc(ago(p.at))}</p>`
    + (canW ? (open ? form : `<button class="addC" type="button" data-reply="${esc(p.key)}">${esc(t('com.replyPh'))}</button>`) : '')
    + '</article>';
}

/* actions on a post, the same in the feed and on a post's own page */
let lastTap = { k: '', t: 0 };
function popHeart(x, y) {
  if (reduced()) return;
  const h = document.createElement('div');
  h.className = 'bigHeart'; h.innerHTML = HEART_F; h.style.left = x + 'px'; h.style.top = y + 'px';
  document.body.appendChild(h);
  setTimeout(() => h.remove(), 950);
}
function toggleHeart(key, onlyOn) {
  if (com.ro || needJoin()) return;
  if (onlyOn && com.mine && com.mine.hearts.includes(key)) return;
  writeMine(x => { const i = x.hearts.indexOf(key); if (i >= 0) { if (!onlyOn) x.hearts.splice(i, 1); } else x.hearts.push(key); return x; }).then(ok => { if (ok) renderCom(); });
}
function sharePost(key) {
  const p = com.items[key];
  if (!p) return;
  const text = (p.text || '') + '\n— ' + who(p).name + ' · Nafas';
  try { navigator.clipboard.writeText(text).then(() => toast(t('toast.copied')), () => toast(t('toast.copyFail'))); } catch (e) { toast(t('toast.copyFail')); }
}
function postClick(e) {
  const m = e.target.closest('[data-dbl]');
  if (m) {
    const now = performance.now(), k = m.dataset.dbl;
    if (lastTap.k === k && now - lastTap.t < 340) { lastTap = { k: '', t: 0 }; popHeart(e.clientX, e.clientY); toggleHeart(k, true); } else lastTap = { k, t: now };
    return;
  }
  const inMenu = !!e.target.closest('.pMenu');
  if (inMenu) com.menu = null;
  const b = e.target.closest('[data-heart],[data-reply],[data-report],[data-delpost],[data-delrep],[data-menu],[data-share],[data-save],[data-story]');
  if (!b) { if (inMenu) renderAll(); return; }
  const d = b.dataset;
  if (d.heart) toggleHeart(d.heart);
  else if (d.reply) {
    if (needJoin()) return;
    com.reply = com.reply === d.reply ? null : d.reply; com.replyText = '';
    renderAll();
    const inp = $(`[data-view="${currentView()}"] .rpF input`);
    if (inp) inp.focus();
  } else if (d.report) report(d.report);
  else if (d.delpost) {
    const p = com.items[com.me + ':' + d.delpost];
    writeMine(x => { x.posts = x.posts.filter(q => q.id !== d.delpost); return x; }).then(ok => {
      if (!ok) return;
      if (p && p.img) dropPic(p.img);
      toast(t('toast.deleted'));
      if (currentView() === 'post') go('community'); else renderCom();
    });
  } else if (d.delrep) writeMine(x => { x.replies = x.replies.filter(r => r.id !== d.delrep); return x; }).then(ok => { if (ok) renderCom(); });
  else if (d.menu) { com.menu = com.menu === d.menu ? null : d.menu; renderAll(); }
  else if (d.share) sharePost(d.share);
  else if (d.save) { if (savedK.has(d.save)) savedK.delete(d.save); else savedK.add(d.save); lsPut('nafas.saved', savedK); renderAll(); }
  else if (d.story) openStory(d.story);
}
async function replySubmit(e) {
  e.preventDefault();
  const f = e.target.closest('.rpF');
  if (!f) return;
  const inp = f.querySelector('input'), text = cleanText(inp.value, C.LIM.reply), to = f.dataset.to;
  if (!text) { inp.focus(); return; }
  if (!C.keyOk(to) || needJoin()) return;
  if (Date.now() - com.lastReply < 5000) { toast(t('com.wait')); return; }
  const ok = await writeMine(d => { d.replies.unshift({ id: C.uid(), to, at: Date.now(), text }); d.last = Date.now(); return d; });
  if (!ok) return;
  com.lastReply = Date.now(); com.reply = null; com.replyText = '';
  inp.value = '';
  renderCom();
}

onInit(() => {
  ['#cmFeed', '#poBox'].forEach(id => {
    $(id).addEventListener('click', postClick);
    $(id).addEventListener('submit', replySubmit);
  });
  $('#cmFeed').addEventListener('input', e => { if (e.target.matches('.rpF input')) com.replyText = e.target.value; });
  $('#cmFilter').addEventListener('click', e => { const b = e.target.closest('[data-f]'); if (b) { com.filter = b.dataset.f; renderFeed(); } });
  document.addEventListener('click', e => { if (com.menu && !e.target.closest('.pMenu,[data-menu]')) { com.menu = null; renderAll(); } });
});
