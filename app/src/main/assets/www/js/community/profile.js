/* Profiles: picture with story ring, posts / followers / following, bio, smoke-free days,
   follow and message buttons, and a grid of posts. Your own has "Edit profile". */
const viewingMe = () => !!com.me && com.view.user === com.me;
page('user', {
  tab: 'community', group: 'com',
  bar: () => viewingMe(), parent: () => (viewingMe() ? '' : 'community'),
  title: () => (viewingMe() ? '' : nameOf(com.view.user)),
  ok: () => !!com.view.user && com.st !== 'off',
  render: () => renderUser(),
});

function renderUser() {
  const box = $('#uBox'), uid = com.view.user, mine = uid === com.me;
  if (com.st !== 'ready') { box.innerHTML = `<p class="muted">${esc(comWait())}</p>`; return; }
  if (mine && !joined()) { box.innerHTML = `<p class="cmNote">${esc(t('c.joinFirst'))} <a href="#community">${esc(t('com.join'))}</a></p>`; return; }
  const p = com.people[uid];
  if (!p) { box.innerHTML = `<p class="muted">${esc(t('c.gone'))}</p>`; return; }
  const posts = com.feed.filter(x => x.uid === uid);
  const ring = p.stories.length ? `<button class="uAv" type="button" data-story="${esc(uid)}"><span class="rg${p.stories.some(s => !seenK.has(s.key)) ? '' : ' seen'}">${avatar(uid, p.name)}</span></button>` : `<span class="uAv"><span class="rg none" style="width:94px;height:94px">${avatar(uid, p.name)}</span></span>`;
  const num = (n, k, what) => `<button type="button"${what ? ` data-ppl="${what}"` : ''}><b class="fit">${esc(fmtInt(n))}</b><span class="fit">${esc(t(k))}</span></button>`;
  const d = p.since ? daysSince(p.since) : -1;
  const btns = mine
    ? `<button class="btn ghost" type="button" id="uEdit">${esc(t('c.editProfile'))}</button><button class="btn ghost" type="button" data-share-me="1">${esc(t('c.share'))}</button>`
    : com.ro ? '' : `${followBtn(uid)}<button class="btn ghost" type="button" data-ochat="${esc(uid)}">${esc(t('c.message'))}</button>`;
  box.innerHTML = `<div class="uTop">${ring}<div class="uNums">${num(posts.length, 'c.posts', '')}${num(p.followers.length, 'c.followers', 'followers')}${num(p.follow.length, 'c.following', 'following')}</div></div>`
    + `<div class="uInfo"><b class="uName" dir="auto">${esc(p.name || '…')}${p.doctor ? VF : ''}</b>${p.doctor && p.doctor.spec ? `<span class="uSub" dir="auto">${esc(t('com.dr'))} · ${esc(p.doctor.spec)}</span>` : ''}${p.bio ? `<p class="uBio" dir="auto">${esc(p.bio)}</p>` : ''}${d >= 0 ? `<span class="uDays">${LEAF_I}${esc(t('c.daysFree', { n: fmtInt(d) + ' ' + I.dayWord(lang, d) }))}</span>` : ''}</div>`
    + (btns ? `<div class="uBtns">${btns}</div>` : '<div style="height:14px"></div>')
    + `<div class="uTabs">${posts.length ? `<div class="grid">${posts.map(tileHtml).join('')}</div>` : `<p class="muted" style="padding:24px var(--g);text-align:center">${esc(t(mine ? 'c.noPostsMe' : 'c.noPosts'))}</p>`}</div>`;
}

/* followers and following, in a pop-up list */
function openPeople(kind) {
  const p = com.people[com.view.user];
  if (!p) return;
  const ids = (kind === 'followers' ? p.followers : p.follow).slice().sort((a, b) => b.at - a.at).map(f => f.u).filter(u => com.people[u]);
  $('#pplT').textContent = t(kind === 'followers' ? 'c.followers' : 'c.following');
  $('#pplList').innerHTML = ids.length ? ids.map(u => personRow(u)).join('') : `<p class="muted">${esc(t('c.nobody'))}</p>`;
  $('#pplDlg').showModal();
}

/* edit profile: picture, nickname, bio, and whether to show smoke-free days */
const ed = { file: null, url: '', drop: false };
function openEdit() {
  const m = com.mine || {};
  Object.assign(ed, { file: null, url: '', drop: false });
  $('#edNick').value = m.nick || '';
  $('#edBio').value = m.bio || '';
  $('#edDays').checked = !!m.since;
  $('#edFile').value = '';
  $('#edFile').closest('label').hidden = !com.assets;
  $('#edPhotoOff').hidden = !!com.assets;
  edAv();
  $('#editDlg').showModal();
}
function edAv() {
  const m = com.mine || {}, has = ed.url || (!ed.drop && m.av);
  $('#edAv').style.background = AV_COL[hashN(com.me) % AV_COL.length];
  $('#edAv').innerHTML = ed.url ? `<img alt="" src="${esc(ed.url)}">` : !ed.drop && m.av ? `<img alt="" src="${esc(imgUrl(m.av))}">` : esc(initial($('#edNick').value || m.nick));
  $('#edNoPic').hidden = !has;
}
async function saveEdit(e) {
  e.preventDefault();
  const nick = cleanText($('#edNick').value, C.LIM.nick);
  if (!nick) { $('#edNick').focus(); return; }
  const old = com.mine && com.mine.av;
  let av = ed.drop ? '' : old || '';
  if (ed.file) {
    try { av = await uploadPic(ed.file, 400); } catch (err) { toast(t('c.photoErr')); return; }
  }
  const since = $('#edDays').checked && state.profile ? state.profile.quitAt : 0;
  const ok = await writeMine(d => { d.nick = nick; d.bio = cleanText($('#edBio').value, C.LIM.bio); d.av = av; d.since = since; d.last = Date.now(); return d; });
  if (!ok) { if (ed.file && av) dropPic(av); return; }
  if (old && old !== av) dropPic(old);
  if (ed.url) URL.revokeObjectURL(ed.url);
  $('#editDlg').close();
  toast(t('toast.saved'));
  renderCom();
}

onInit(() => {
  $('#uBox').addEventListener('click', e => {
    const b = e.target.closest('#uEdit,[data-ppl],[data-story],[data-share-me]');
    if (!b) return;
    if (b.id === 'uEdit') openEdit();
    else if (b.dataset.ppl) openPeople(b.dataset.ppl);
    else if (b.dataset.story) openStory(b.dataset.story);
    else if (b.dataset.shareMe) {
      const p = com.people[com.me];
      try { navigator.clipboard.writeText((p ? p.name : '') + ' · Nafas').then(() => toast(t('toast.copied')), () => toast(t('toast.copyFail'))); } catch (err) { toast(t('toast.copyFail')); }
    }
  });
  $('#pplClose').addEventListener('click', () => $('#pplDlg').close());
  $('#edCancel').addEventListener('click', () => $('#editDlg').close());
  $('#edNick').addEventListener('input', edAv);
  $('#edFile').addEventListener('change', e => {
    const f = e.target.files && e.target.files[0];
    if (!f || !/^image\//.test(f.type)) return;
    if (ed.url) URL.revokeObjectURL(ed.url);
    ed.file = f; ed.url = URL.createObjectURL(f); ed.drop = false;
    edAv();
  });
  $('#edNoPic').addEventListener('click', () => { if (ed.url) URL.revokeObjectURL(ed.url); ed.file = null; ed.url = ''; ed.drop = true; $('#edFile').value = ''; edAv(); });
  $('#editForm').addEventListener('submit', saveEdit);
});
