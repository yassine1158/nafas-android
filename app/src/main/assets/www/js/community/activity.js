/* Activity: who cheered your posts and stories, who commented, who started following you.
   Worked out from everyone's public doc; "new" means since you last opened this page. */
page('activity', {
  group: 'com', bar: true,
  enter: () => { com.actPrev = lsGet('nafas.actSeen', 0); lsSetv('nafas.actSeen', Date.now()); updateBadges(); },
  render: () => renderActivity(),
});

function activityItems() {
  if (!com.me || com.st !== 'ready') return [];
  const out = [], pre = com.me + ':';
  for (const [uid, raw] of Object.entries(com.docs)) {
    if (uid === com.me || !com.people[uid]) continue;
    const d = C.cleanFeed(raw);
    for (const h of d.hearts) if (h.startsWith(pre)) out.push({ k: 'like', uid, key: h, at: d.last });
    for (const r of d.replies) if (r.to.startsWith(pre)) out.push({ k: 'reply', uid, key: r.to, at: r.at, text: r.text });
    for (const f of d.follow) if (f.u === com.me) out.push({ k: 'follow', uid, at: f.at });
  }
  return out.sort((a, b) => b.at - a.at).slice(0, 100);
}
const actUnseen = () => { const s = lsGet('nafas.actSeen', 0); return activityItems().filter(x => x.at > s).length; };

function actRow(x) {
  const name = nameOf(x.uid), p = com.items[x.key];
  const what = x.k === 'follow' ? t('c.followedYou') : x.k === 'reply' ? t('c.commented') + ' ' + x.text : p ? t('c.likedPost') : t('c.likedStory');
  const thumb = x.k === 'follow' ? (isFollowing(x.uid) || com.ro ? '' : followBtn(x.uid))
    : p ? `<span class="th" style="${p.img ? '' : 'background:' + bgOf(p)}">${p.img ? `<img alt="" src="${esc(imgUrl(p.img))}" loading="lazy">` : esc(p.text.slice(0, 30))}</span>` : '';
  const open = x.k === 'follow' || !p ? `data-ouser="${esc(x.uid)}"` : `data-opost="${esc(x.key)}"`;
  return `<div class="act">${avatar(x.uid, name)}<button class="pw" type="button" ${open} style="flex:1;border:0;background:none;padding:0;text-align:start;color:inherit"><p dir="auto"><b>${esc(name)}</b> ${esc(what)}<time>${esc(ago(x.at))}</time></p></button>${x.k === 'follow' ? thumb : p ? `<button type="button" data-opost="${esc(x.key)}" style="border:0;background:none;padding:0">${thumb}</button>` : ''}</div>`;
}
function renderActivity() {
  const box = $('#actList');
  if (com.st !== 'ready') { box.innerHTML = `<p class="muted">${esc(t(com.st === 'off' ? 'com.off' : 'com.loading'))}</p>`; $('#actEmpty').hidden = true; return; }
  const items = activityItems(), seen = com.actPrev || 0;
  const nw = items.filter(x => x.at > seen), old = items.filter(x => x.at <= seen);
  box.innerHTML = (nw.length ? `<h2 class="actH">${esc(t('c.new'))}</h2>` + nw.map(actRow).join('') : '')
    + (old.length ? `<h2 class="actH">${esc(t('c.earlier'))}</h2>` + old.map(actRow).join('') : '');
  $('#actEmpty').hidden = items.length > 0;
}
