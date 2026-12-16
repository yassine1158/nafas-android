/* Stories: a row of rings on the feed, and a full-screen viewer.
   A story is a photo or a short text on a colour, up for 24 hours. Tap the sides to move,
   hold to pause; a reply goes to the person as a private message. */
function storyList() {
  const list = Object.values(com.people).filter(p => p.stories.length).map(p => ({ ...p, unseen: p.stories.some(s => !seenK.has(s.key)), lastS: p.stories[p.stories.length - 1].at }));
  list.sort((a, b) => (!!b.doctor - !!a.doctor) || (b.unseen - a.unseen) || (b.lastS - a.lastS));
  const mine = list.find(s => s.uid === com.me);
  return mine ? [mine, ...list.filter(s => s.uid !== com.me)] : list;
}
function renderStories() {
  const canW = com.st === 'ready' && !com.ro, list = storyList(), mine = list.find(s => s.uid === com.me);
  const box = $('#cmStories'), sl = box.scrollLeft;
  let h = canW ? `<button class="sty me" type="button" ${mine ? `data-story="${esc(com.me)}"` : 'data-compose="story"'}><span class="rg${mine ? (mine.unseen ? '' : ' seen') : ' none'}">${avatar(com.me, joined() ? com.mine.nick : '')}<b class="plus" aria-hidden="true">+</b></span><span class="nm fit">${esc(t('c.you'))}</span></button>` : '';
  h += list.filter(s => s.uid !== com.me).slice(0, 40).map(s => `<button class="sty${s.doctor ? ' dr' : ''}" type="button" data-story="${esc(s.uid)}"><span class="rg${s.unseen ? '' : ' seen'}">${avatar(s.uid, s.name)}</span><span class="nm" dir="auto">${esc(s.name)}</span></button>`).join('');
  box.innerHTML = h; box.hidden = !h; box.scrollLeft = sl;
}

const sv = { on: false, list: [], ai: 0, pi: 0, el: 0, dur: 1, last: 0, paused: false, raf: 0, bar: null, down: 0 };
const svCur = () => { const s = sv.list[sv.ai]; return s && s.stories[sv.pi]; };
const firstNew = s => Math.max(0, s.stories.findIndex(x => !seenK.has(x.key)));
function openStory(uid) {
  const list = storyList(), ai = list.findIndex(s => s.uid === uid);
  if (ai < 0) { openView('user', uid); return; }
  Object.assign(sv, { on: true, list, ai, pi: firstNew(list[ai]), paused: false, down: 0 });
  $('#story').hidden = false; lockScroll(true);
  storySeg();
  cancelAnimationFrame(sv.raf); sv.raf = requestAnimationFrame(storyFrame);
}
function storySeg() {
  const x = svCur();
  if (!x) { closeStory(); return; }
  sv.el = 0; sv.last = performance.now(); sv.dur = x.img ? 6000 : Math.min(12000, 4500 + Array.from(x.text).length * 35);
  seenK.add(x.key); lsPut('nafas.seen', seenK);
  renderStory();
}
function renderStory() {
  const s = sv.list[sv.ai], x = svCur();
  if (!x) return;
  const mine = s.uid === com.me, canW = !com.ro && joined() && !mine;
  const liked = !!(com.mine && com.mine.hearts.includes(x.key));
  $('#stIn').innerHTML = `<div class="stBg" style="background:${PG[x.bg] || PG[0]}">${x.img ? `<img alt="" src="${esc(imgUrl(x.img))}">` : ''}</div>`
    + `<div class="stBars" aria-hidden="true">${s.stories.map((_, k) => `<span><i style="width:${k < sv.pi ? 100 : 0}%"></i></span>`).join('')}</div>`
    + `<div class="stHd"><button class="stOpen" type="button" data-st="user">${avatar(s.uid, s.name)}</button><b dir="auto">${esc(s.name)}</b>${s.doctor ? VF : ''}<time>${esc(ago(x.at))}</time>${mine ? `<button class="close" type="button" data-st="del" aria-label="${esc(t('prog.delete'))}" style="margin-inline-start:auto">${BIN}</button>` : ''}<button class="close" type="button" data-st="close" aria-label="${esc(t('sos.close'))}"${mine ? ' style="margin:0"' : ''}>${X_I}</button></div>`
    + `<div class="stBody${x.img ? ' pic' : ''}" data-st="tap" style="--fs:${fsOf(x.text)}">${x.text ? `<p dir="auto">${esc(x.text)}</p>` : ''}</div>`
    + (canW ? `<form class="stFt" novalidate><input maxlength="300" dir="auto" enterkeyhint="send" placeholder="${esc(t('c.replyStory', { name: s.name }))}" aria-label="${esc(t('com.reply'))}"><button class="lk" type="button" data-st="like" aria-pressed="${liked}" aria-label="${esc(t('com.support'))}">${liked ? HEART_F : HEART_O}</button><button type="submit" aria-label="${esc(t('c.send'))}">${SHARE_I}</button></form>` : '');
  sv.bar = $$('#stIn .stBars i')[sv.pi];
}
function storyFrame(now) {
  if (!sv.on) return;
  if (!sv.paused && !document.hidden) sv.el += now - sv.last;
  sv.last = now;
  if (sv.bar) sv.bar.style.width = Math.min(100, 100 * sv.el / sv.dur).toFixed(2) + '%';
  if (sv.el >= sv.dur) storyStep(1);
  sv.raf = requestAnimationFrame(storyFrame);
}
function storyStep(d) {
  const s = sv.list[sv.ai];
  if (!s) { closeStory(); return; }
  if (d > 0) {
    if (sv.pi < s.stories.length - 1) sv.pi++;
    else if (sv.ai < sv.list.length - 1) { sv.ai++; sv.pi = firstNew(sv.list[sv.ai]); }
    else { closeStory(); return; }
  } else if (sv.pi > 0) sv.pi--;
  else if (sv.ai > 0) { sv.ai--; sv.pi = 0; }
  storySeg();
}
function closeStory() {
  if (!sv.on) return;
  sv.on = false; cancelAnimationFrame(sv.raf);
  $('#story').hidden = true; $('#stIn').innerHTML = '';
  lockScroll(false);
  renderCom();
}

onInit(() => {
  $('#cmStories').addEventListener('click', e => {
    const b = e.target.closest('[data-story],[data-compose]');
    if (!b) return;
    if (b.dataset.story) { openStory(b.dataset.story); return; }
    if (needJoin()) return;
    newPost.kind = 'story';
    go('create');
  });
  const el = $('#story');
  el.addEventListener('pointerdown', e => { if (!e.target.closest('[data-st=tap]')) return; sv.paused = true; sv.down = performance.now(); });
  el.addEventListener('pointerup', e => {
    if (!sv.down) return;
    const quick = performance.now() - sv.down < 260, z = e.target.closest('[data-st=tap]');
    sv.down = 0; sv.paused = false;
    if (!z || !quick) return;
    const r = z.getBoundingClientRect(), rtl = document.documentElement.dir === 'rtl';
    const back = rtl ? e.clientX > r.right - r.width / 3 : e.clientX < r.left + r.width / 3;
    storyStep(back ? -1 : 1);
  });
  el.addEventListener('pointercancel', () => { sv.down = 0; sv.paused = false; });
  el.addEventListener('click', e => {
    const b = e.target.closest('[data-st]');
    if (!b) return;
    const x = svCur(), s = sv.list[sv.ai];
    if (b.dataset.st === 'close') closeStory();
    else if (b.dataset.st === 'user' && s) { const uid = s.uid; closeStory(); openView('user', uid); }
    else if (b.dataset.st === 'like' && x) {
      writeMine(m => { const i = m.hearts.indexOf(x.key); if (i >= 0) m.hearts.splice(i, 1); else m.hearts.push(x.key); return m; }).then(ok => { if (ok && sv.on) renderStory(); });
    } else if (b.dataset.st === 'del' && x) {
      const sid = x.key.slice(x.key.lastIndexOf(':') + 1);
      writeMine(m => { m.stories = m.stories.filter(y => y.id !== sid); return m; }).then(ok => {
        if (!ok) return;
        if (x.img) dropPic(x.img);
        closeStory(); toast(t('toast.deleted'));
      });
    }
  });
  el.addEventListener('focusin', e => { if (e.target.matches('input')) sv.paused = true; });
  el.addEventListener('focusout', e => { if (e.target.matches('input')) sv.paused = false; });
  el.addEventListener('submit', async e => {
    e.preventDefault();
    const inp = e.target.querySelector('input'), x = svCur(), s = sv.list[sv.ai], text = cleanText(inp.value, C.LIM.msg - 40);
    if (!text || !x) { inp.focus(); return; }
    const ok = await sendDm(s.uid, '↩ ' + t('c.storyReply') + ': ' + text);
    if (!ok) return;
    inp.value = ''; inp.blur();
    toast(t('c.sent'));
  });
  document.addEventListener('keydown', e => {
    if (!sv.on) return;
    if (e.key === 'Escape') closeStory();
    else if ((e.key === 'ArrowRight' || e.key === 'ArrowLeft') && !e.target.matches('input')) storyStep(((e.key === 'ArrowRight') !== (document.documentElement.dir === 'rtl')) ? 1 : -1);
  });
});
